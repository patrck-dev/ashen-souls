extends CanvasLayer

var _combat: ArenaCombat
var _journey: CombatJourney
var _rows: Dictionary[int, Dictionary] = {}
var _joined_at: Dictionary[int, float] = {}
var _last_pause_at := -1.0
var _panel: PanelContainer
var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func attach(combat: ArenaCombat) -> void:
	_combat = combat
	_journey = combat.journey
	_start_depth()
	combat.enemy_died.connect(_on_enemy_died)
	combat.unit_added.connect(_on_unit_added)
	combat.soul_choices.ashes_credited.connect(_on_ashes)
	combat.soul_choices.offer_opened.connect(_on_offer)
	combat.soul_choices.choice_confirmed.connect(_on_choice)
	_journey.depth_changed.connect(_on_depth_changed)
	combat.run_finished.connect(_on_run_finished)


func _start_depth() -> void:
	_rows[_journey.depth_index] = {
		"depth": _journey.depth_index + 1, "start_s": _journey.combat_seconds,
		"commons_killed": 0, "bosses_killed": 0, "other_kills": 0, "ashes": 0,
		"offers": 0, "choices": 0, "choice_pauses": 0, "choices_by_category": {},
		"starting_party": 0, "recruited": 0, "hero_deaths": 0, "fallen_heroes": [],
	}


func _row() -> Dictionary:
	return _rows[_journey.depth_index]


func _on_enemy_died(_id: int, _species: StringName, kind: EnemySpecies.Kind, _context: ArenaCombat.Context) -> void:
	match kind:
		EnemySpecies.Kind.COMMON: _row().commons_killed += 1
		EnemySpecies.Kind.BOSS: _row().bosses_killed += 1
		_: _row().other_kills += 1


func _on_unit_added(unit: CombatUnit) -> void:
	if unit is not CombatHero or unit.summoner_id != 0:
		return
	_joined_at[unit.spawn_id] = _journey.combat_seconds
	unit.died.connect(_on_recruit_died)
	if _journey.state == CombatJourney.State.PREPARATION:
		_row().starting_party += 1
	else:
		_row().recruited += 1


func _on_recruit_died(unit: CombatUnit) -> void:
	var hero := unit as CombatHero
	var row := _row()
	row.fallen_heroes.append(_hero_snapshot(hero))
	row.hero_deaths += 1
	_joined_at.erase(hero.spawn_id)


func _on_ashes(amount: int) -> void:
	_row().ashes += amount


func _on_offer() -> void:
	var row := _row()
	row.offers += 1
	# Ofertas consecutivas no mesmo instante de combate formam uma única interrupção.
	if _last_pause_at != _journey.combat_seconds:
		row.choice_pauses += 1
		_last_pause_at = _journey.combat_seconds


func _on_choice(card: int) -> void:
	var row := _row()
	row.choices += 1
	var category: String = SoulChoices.Category.keys()[SoulChoices.category_of(card)]
	row.choices_by_category[category] = int(row.choices_by_category.get(category, 0)) + 1


func _on_depth_changed(previous_index: int) -> void:
	_complete(_rows[previous_index])
	_start_depth()


func _on_run_finished(_result: RunResult) -> void:
	_complete(_row())


func _complete(row: Dictionary) -> void:
	var duration := _journey.combat_seconds - float(row.start_s)
	row.active_s = snappedf(duration, 0.01)
	row.choice_pauses_per_active_min = snappedf(float(row.choice_pauses) * 60.0 / duration, 0.01) if duration > 0.0 else 0.0
	var roster: Array[Dictionary] = []
	for hero in _combat.living_heroes():
		roster.append(_hero_snapshot(hero))
	row.heroes = roster
	row.living = roster.size()


func _hero_snapshot(hero: CombatHero) -> Dictionary:
	var joined: float = _joined_at[hero.spawn_id]
	return {"id": hero.spawn_id, "class": hero.loadout.hero_class.id, "level": hero.run_level,
		"xp": hero.run_xp, "age_active_s": snappedf(_journey.combat_seconds - joined, 0.01)}


func snapshot() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row in _rows.values():
		var copy: Dictionary = row.duplicate(true)
		if not copy.has("active_s"):
			_complete(copy)
		rows.append(copy)
	return rows


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or (key.keycode != KEY_F7 and key.physical_keycode != KEY_F7):
		return
	if _panel != null and _panel.visible:
		_panel.hide()
	else:
		_show_snapshot()
	get_viewport().set_input_as_handled()


func _show_snapshot() -> void:
	if _panel == null:
		layer = 9
		_panel = PanelContainer.new()
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.position = Vector2(24, 126)
		_panel.theme = preload("res://data/ui/sanctuary_theme.tres")
		add_child(_panel)
		_label = Label.new()
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_size_override(&"font_size", 14)
		_panel.add_child(_label)
	var rows := snapshot()
	var lines := PackedStringArray(["Progressão por Depth · F7 fecha; reabra para atualizar"])
	var choices := _combat.soul_choices
	var next_threshold := choices.threshold
	var effective_increment := choices.increment * choices._threshold_factor
	var xp_thresholds := PackedFloat64Array([0.0])
	xp_thresholds.append_array(_combat.hero_progression.thresholds)
	lines.append("Soul Bar · próximo limiar %.2f · incremento efetivo +%.2f" % [next_threshold, effective_increment])
	for row in rows:
		var kills := int(row.commons_killed) + int(row.bosses_killed) + int(row.other_kills)
		lines.append("Depth %d · %d baixas · %d Ashes · %d/%d escolhas/ofertas · %.1f pausas/min ativo" %
			[row.depth, kills, row.ashes, row.choices, row.offers, row.choice_pauses_per_active_min])
		lines.append("    %d iniciais · %d recrutados · %d mortos · %d vivos" %
			[row.starting_party, row.recruited, row.hero_deaths, row.living])
	var current: Dictionary = rows.back()
	var heroes := PackedStringArray()
	for hero in current.heroes:
		heroes.append("#%d %s Nv.%d (%.0fs)" % [hero.id, hero["class"], hero.level, hero.age_active_s])
	_label.custom_minimum_size.x = 620.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.text = "\n".join(lines) + "\nEquipe atual · nível e idade em tempo ativo\n" + "  ·  ".join(heroes)
	_panel.show()
	print("HAR05_DEPTH ", JSON.stringify({"depths": rows, "next_soul_threshold": next_threshold,
		"effective_soul_increment": effective_increment, "xp_thresholds": xp_thresholds}))
