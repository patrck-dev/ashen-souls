class_name HeroLab
extends Node2D

signal closed

const ARENA := preload("res://scenes/arena.tscn")
const THEME := preload("res://data/ui/b01_iron.tres")
const STEP := 1.0 / 60.0
const AI_LABELS := ["Reposicionando", "Patrulhando", "Buscando", "Perseguindo", "Atacando", "Eliminado",
	"Recuperando movimento", "Reagindo ao dano"]
const SPEEDS := [0.25, 0.5, 1.0, 2.0, 4.0]
const FLAGS := {
	&"reach": "Alcance básico", &"skill_reach": "Alcance especial", &"detection": "Detecção", &"hitboxes": "Colisões",
	&"areas": "Áreas especiais", &"basic_areas": "Áreas básicas", &"trajectories": "Projéteis", &"targets": "Alvos",
	&"hp": "Barras de HP", &"charge": "Barras de carga", &"cooldowns": "Recargas", &"numbers": "Dano flutuante",
	&"healing": "Cura flutuante", &"statuses": "Status", &"vfx": "VFX",
	&"sprites": "Sprites", &"fps": "FPS e entidades",
}
const DEMOS := {
	&"knight": [1, 0, 32], &"archer": [1, 0, 140], &"mage": [1, 0, 125],
	&"assassin": [1, 0, 32], &"guardian": [5, 3, 36], &"barbarian": [6, 4, 42],
	&"cleric": [1, 0, 122], &"firemage": [6, 3, 110], &"bard": [3, 3, 104],
	&"paladin": [8, 4, 67], &"lancer": [6, 0, 23], &"druid": [8, 3, 132],
	&"necromancer": [3, 3, 110], &"alchemist": [8, 2, 116],
}

var classes: Array[HeroConfig]
var mastery: MasteryProgress
var arena: AshenArena
var combat: ArenaCombat
var metrics: LabMetrics
var selected: CombatHero
var paused := false
var _step_pending := false
var _accumulator := 0.0
var _refresh_delay := 0.0
var _moving := false
var _flags: Dictionary[StringName, bool] = {&"vfx": true, &"sprites": true, &"fps": true, &"hp": true, &"charge": true}
var _hero_type: OptionButton
var _rarity: OptionButton
var _hero_count: SpinBox
var _enemy_type: OptionButton
var _formation: OptionButton
var _enemy_count: SpinBox
var _enemy_still: CheckBox
var _enemy_safe: CheckBox
var _dummy_hp: SpinBox
var _basic_enabled: CheckBox
var _skill_enabled: CheckBox
var _cdr: SpinBox
var _cdr_by_class: Dictionary[StringName, float] = {}
var _stagger_reduction := 0.0
var _dummy_regen: SpinBox
var _seed: SpinBox
var _speed: OptionButton
var _mode: OptionButton
var _mastery: CheckBox
var _fixture_ids: Array[StringName] = []
var _fixture_list: VBoxContainer
var _comparison: Label
var _tower_safe: CheckBox
var _tower_attack: CheckBox
var _enemies_ai: CheckBox
var _heroes_ai: CheckBox
var _continuous: CheckBox
var _unit_picker: OptionButton
var _inspect: Label
var _stats: Label
var _notice: Label
var _tabs: TabContainer
var _pause: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	reset()


func reset(team: Array[HeroLoadout] = []) -> void:
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	selected = null
	_moving = false
	_accumulator = 0.0
	_step_pending = false
	arena = ARENA.instantiate()
	arena.auto_start = false
	add_child(arena)
	for node_name: String in ["CombatFeedback", "Inspection", "HeroDrag"]:
		var node := arena.get_node(node_name)
		arena.remove_child(node)
		node.queue_free()
	arena.get_node("EnemyAIOverlay").process_mode = Node.PROCESS_MODE_DISABLED
	combat = arena.combat
	combat.lab_mode = true
	combat.stagger_protection_damage_reduction = _stagger_reduction
	combat.skill_cdr_by_class = _cdr_by_class
	combat.lab_survival = _mode.selected == 2
	combat.starting_team = team
	combat.spawn_seed = int(_seed.value)
	metrics = LabMetrics.new(combat)
	combat.unit_added.connect(_on_unit_added)
	combat.hero_defeated.connect(func(_id: int) -> void: _refresh_picker())
	combat.start()
	combat.set_physics_process(false)
	combat.visuals.flags = _flags
	_set_flag(_flags[&"sprites"], &"sprites")
	_apply_controls()
	_apply_tower_mastery()
	_refresh_picker()
	_notice.text = ""
	_render_inspection()


func _physics_process(delta: float) -> void:
	if paused and not _step_pending:
		return
	if _step_pending:
		_step_pending = false
		combat.advance(STEP)
		return
	_accumulator += delta * float(SPEEDS[_speed.selected])
	while _accumulator + 0.000001 >= STEP:
		_accumulator -= STEP
		combat.advance(STEP)


func _process(delta: float) -> void:
	_refresh_delay -= delta
	if _refresh_delay <= 0.0:
		_refresh_delay = 0.15
		_render_inspection()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := arena.viewport_to_world(event.position)
		if _moving and _has_selection():
			var result := combat.try_reposition(selected, point)
			_notice.text = "Herói reposicionado." if result == ArenaCombat.Drop.READY else "Destino bloqueado."
			_moving = result != ArenaCombat.Drop.READY
		else:
			selected = combat.pick_hero(point)
			_refresh_picker()
			_render_inspection()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = THEME

	var sidebar := PanelContainer.new()
	root.add_child(sidebar)
	sidebar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	sidebar.offset_left = -306
	sidebar.offset_top = 12
	sidebar.offset_right = -12
	sidebar.offset_bottom = -12
	sidebar.theme_type_variation = &"FramedPanel"
	var layout := VBoxContainer.new()
	sidebar.add_child(layout)
	layout.add_theme_constant_override("separation", 7)
	_label(layout, "Hero Lab", 27, &"Heading")
	var bar := HBoxContainer.new()
	layout.add_child(bar)
	_pause = _button(bar, "Pausar", _toggle_pause)
	_button(bar, "1 frame", _frame)
	_button(bar, "Sair", func() -> void: closed.emit())
	_notice = _label(layout, "", 14)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_tabs)

	var setup := _tab(_tabs, "Arena")
	_mode = _option(setup, ["Skill Test", "Combat Sandbox", "Survival Test"])
	_mode.item_selected.connect(_mode_changed)
	_seed = _spin(setup, "Seed", 0, 4294967295, 704)
	_speed = _option(setup, ["0,25×", "0,5×", "1×", "2×", "4×"])
	_speed.select(2)
	_button(setup, "Reiniciar arena", func() -> void: reset())
	_button(setup, "Iniciar Survival com a equipe", _survival)
	_button(setup, "Zerar recargas", _reset_cooldowns)
	_mastery = _check(setup, "Usar melhorias de maestria", false)
	_mastery.toggled.connect(_toggle_mastery)
	_tower_safe = _check(setup, "Torre invulnerável", true)
	_tower_attack = _check(setup, "Ataque da torre", false)
	_enemies_ai = _check(setup, "IA dos inimigos", true)
	_heroes_ai = _check(setup, "IA dos heróis", true)
	_continuous = _check(setup, "Ondas contínuas", false)
	for control: CheckBox in [_tower_safe, _tower_attack, _enemies_ai, _heroes_ai, _continuous]:
		control.toggled.connect(func(_pressed: bool) -> void: _apply_controls())

	var actors := _tab(_tabs, "Unidades")
	var names: PackedStringArray = []
	for config: HeroConfig in classes:
		names.append("%s · T%d" % [String(config.id).capitalize(), config.tier])
	_hero_type = _option(actors, names)
	_rarity = _option(actors, HeroLoadout.RARITY_NAMES)
	_hero_count = _spin(actors, "Quantidade de heróis", 1, 20, 1)
	_button(actors, "Adicionar heróis", _add_heroes)
	_button(actors, "Demonstrar habilidade", demo)
	_label(actors, "Inimigos", 20, &"Heading")
	_enemy_type = _option(actors, ["Goblin", "Skeleton", "Zombie", "Boss", "Dummy"])
	_enemy_type.select(4)
	_formation = _option(actors, ["Horizontal", "Vertical", "Diagonal", "Grupo", "Círculo", "Bordas"])
	_enemy_count = _spin(actors, "Quantidade de inimigos", 1, 100, 3)
	_enemy_still = _check(actors, "Estacionários", true)
	_enemy_safe = _check(actors, "Invulneráveis", false)
	_dummy_hp = _spin(actors, "HP do Dummy", 1, 999, 60)
	_dummy_regen = _spin(actors, "Regeneração do Dummy por s", 0, 100, 0)
	_button(actors, "Gerar inimigos", _add_enemies)
	_button(actors, "Remover inimigos", func() -> void: combat.clear_enemies())

	var masteries := _tab(_tabs, "Maestrias")
	_label(masteries, "Classe selecionada em Unidades", 16)
	_fixture_list = VBoxContainer.new()
	masteries.add_child(_fixture_list)
	_button(masteries, "Ativar as quatro da classe", _select_class_masteries)
	_button(masteries, "Limpar seleção de teste", _clear_fixture)
	_button(masteries, "Aplicar e demonstrar", demo)
	_comparison = _label(masteries, "", 15)
	_comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_type.item_selected.connect(func(_index: int) -> void: _refresh_masteries())
	_refresh_masteries()

	var debug := _tab(_tabs, "Debug")
	_basic_enabled = _check(debug, "Ataques básicos", true)
	_skill_enabled = _check(debug, "Habilidades especiais", true)
	_basic_enabled.toggled.connect(func(_checked: bool) -> void: _apply_controls())
	_skill_enabled.toggled.connect(func(_checked: bool) -> void: _apply_controls())
	_cdr = _spin(debug, "CDR da classe em Unidades (%)", 0, 25, 0)
	_cdr.step = 5
	_cdr.value_changed.connect(_set_cdr)
	_hero_type.item_selected.connect(func(index: int) -> void:
		_cdr.set_value_no_signal(_cdr_by_class.get(classes[index].id, 0.0) * 100.0))
	_button(debug, "Forçar básico", _force_basic)
	var mitigation := _check(debug, "Proteção pós-hit · redução de 25%", false)
	mitigation.toggled.connect(_set_stagger_reduction)
	_button(debug, "Aplicar dano fatal", _fatal_damage)
	_button(debug, "Zerar carga da skill", _set_charge.bind(false))
	_button(debug, "Preencher carga da skill", _set_charge.bind(true))
	for key: StringName in FLAGS:
		var toggle := _check(debug, FLAGS[key], _flags.get(key, false))
		toggle.toggled.connect(_set_flag.bind(key))
	_button(debug, "Exportar relatório JSON", _export)
	_tabs.current_tab = 1

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"FramedPanel"
	root.add_child(panel)
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size.x = 252
	var selection := VBoxContainer.new()
	panel.add_child(selection)
	_unit_picker = _option(selection, ["Selecionar herói"])
	_unit_picker.item_selected.connect(_select_unit)
	_inspect = _label(selection, "", 15)
	_inspect.custom_minimum_size.x = 226
	_inspect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats = _label(selection, "", 14)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var operations := GridContainer.new()
	operations.columns = 2
	selection.add_child(operations)
	_button(operations, "Forçar skill", _force)
	_button(operations, "Reposicionar", _move)
	_button(operations, "Restaurar HP", _heal)
	_button(operations, "Reduzir HP", _wound)
	_button(operations, "Invulnerável", _toggle_invulnerability)
	_button(operations, "Remover", _remove)


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	scroll.add_child(column)
	return column


func _label(parent: Control, caption: String, font_size: int, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override(&"font_size", 14)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _option(parent: Control, options: PackedStringArray) -> OptionButton:
	var option := OptionButton.new()
	option.add_theme_font_size_override(&"font_size", 15)
	for caption: String in options:
		option.add_item(caption)
	parent.add_child(option)
	return option


func _check(parent: Control, caption: String, checked: bool) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.text = caption
	toggle.add_theme_font_size_override(&"font_size", 14)
	toggle.button_pressed = checked
	parent.add_child(toggle)
	return toggle


func _spin(parent: Control, caption: String, minimum: int, maximum: int, value: int) -> SpinBox:
	_label(parent, caption, 14, &"Muted")
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.value = value
	parent.add_child(spin)
	return spin


func _mode_changed(index: int) -> void:
	if index == 2:
		_notice.text = "Monte sua equipe e pressione Iniciar Survival."
		return
	reset()


func _survival() -> void:
	var team: Array[HeroLoadout] = []
	for hero: CombatHero in combat._heroes:
		if hero.summoner_id == 0:
			team.append(hero.loadout)
	if team.is_empty():
		team.append(_loadout(classes[_hero_type.selected]))
	_mode.select(2)
	_continuous.set_pressed_no_signal(true)
	_tower_safe.set_pressed_no_signal(false)
	_tower_attack.set_pressed_no_signal(true)
	_enemies_ai.set_pressed_no_signal(true)
	_heroes_ai.set_pressed_no_signal(true)
	reset(team)
	set_paused(false)


func _apply_controls() -> void:
	if not is_instance_valid(combat):
		return
	combat.enemy_ai = _enemies_ai.button_pressed
	combat.hero_ai = _heroes_ai.button_pressed
	combat.basic_enabled = _basic_enabled.button_pressed
	combat.skill_enabled = _skill_enabled.button_pressed
	combat.spawn_enabled = _continuous.button_pressed
	combat.tower_attack = _tower_attack.button_pressed
	if combat.running and is_instance_valid(arena.tower):
		arena.tower.health.damage_enabled = not _tower_safe.button_pressed


func _loadout(config: HeroConfig) -> HeroLoadout:
	var setup := HeroLoadout.new()
	setup.hero_class = config
	setup.rarity = _rarity.selected as HeroLoadout.Rarity
	return _resolve_loadout(setup)


func _apply_tower_mastery() -> void:
	if _mastery.button_pressed:
		mastery.apply_tower(arena.tower)


func _resolve_loadout(base: HeroLoadout) -> HeroLoadout:
	if _mastery.button_pressed:
		return mastery.effective_hero(base)
	return mastery.apply_individual(base, _fixture_ids)


func _toggle_mastery(_enabled: bool) -> void:
	var team: Array[HeroLoadout] = []
	for hero in combat._heroes:
		if hero.summoner_id == 0:
			var base := HeroLoadout.new()
			base.hero_class = hero.loadout.hero_class
			base.rarity = hero.loadout.rarity
			team.append(_resolve_loadout(base))
	reset(team)


func _refresh_masteries() -> void:
	for child in _fixture_list.get_children():
		_fixture_list.remove_child(child)
		child.queue_free()
	for node in mastery.catalog.upgrades:
		if node.hero_id == classes[_hero_type.selected].id:
			var button := _check(_fixture_list, node.title, _fixture_ids.has(node.id))
			button.tooltip_text = node.description
			button.toggled.connect(_select_fixture.bind(node.id))


func _select_fixture(enabled: bool, id: StringName) -> void:
	_mastery.set_pressed_no_signal(false)
	if enabled:
		if not _fixture_ids.has(id):
			_fixture_ids.append(id)
	else:
		_fixture_ids.erase(id)
	_notice.text = "Use Aplicar e demonstrar para recriar o cenário."


func _select_class_masteries() -> void:
	for node in mastery.catalog.upgrades:
		if node.hero_id == classes[_hero_type.selected].id:
			_select_fixture(true, node.id)
	_refresh_masteries()


func _clear_fixture() -> void:
	_fixture_ids.clear()
	_mastery.set_pressed_no_signal(false)
	_refresh_masteries()
	_notice.text = "Use Aplicar e demonstrar para recriar o cenário sem maestrias."


func _show_comparison(hero: CombatHero) -> void:
	var setup := HeroLoadout.new()
	setup.hero_class = hero.loadout.hero_class
	setup.rarity = hero.loadout.rarity
	var rows := PackedStringArray()
	var labels := ["HP máximo", "ATK", "Intervalo básico (s)", "Alcance básico", "Movimento", "Projétil", "CDR permanente"]
	for index in MasteryUpgrade.ATTRIBUTES.size():
		var field: StringName = MasteryUpgrade.ATTRIBUTES[index]
		rows.append("%s · %.2f → %.2f" % [labels[index], setup.get(field), hero.loadout.get(field)])
	rows.append("Skill CD · %.2f → %.2f s" % [HeroSkill.for_class(setup.hero_class.id).cooldown, hero.skill_cooldown()])
	var ids := mastery.acquired() if _mastery.button_pressed else _fixture_ids
	for node in mastery.catalog.upgrades:
		if node.hero_id != setup.hero_class.id or not ids.has(node.id):
			continue
		var previous: Object = setup
		var effective: Object = hero.loadout
		match node.target:
			MasteryUpgrade.Target.BASIC:
				previous = HeroSkill.basic_for_class(setup.hero_class.id)
				effective = hero.basic
			MasteryUpgrade.Target.SKILL:
				previous = HeroSkill.for_class(setup.hero_class.id)
				effective = hero.skill
		rows.append("%s · %.3f → %.3f" % [node.title, previous.get(node.parameter), effective.get(node.parameter)])
	_comparison.text = "\n".join(rows)


func _add_heroes() -> void:
	var setup := _loadout(classes[_hero_type.selected])
	var origin := _staging_point()
	for index in int(_hero_count.value):
		selected = combat.add_hero(setup, origin)
		origin = _staging_point()
	_refresh_picker()


func _staging_point() -> Vector2:
	var origin := arena.combat_bounds.get_center() + Vector2(-176, 76)
	for index in 120:
		var point := origin + Vector2((index % 8) * 40, floori(index / 8.0) * 26)
		if not arena.combat_bounds.grow(-30).has_point(point):
			continue
		var occupied := false
		for unit: CombatHero in combat._heroes:
			if unit.global_position.distance_squared_to(point) < 23.0 ** 2:
				occupied = true
				break
		if not occupied:
			return point
	return origin


func _add_enemies() -> void:
	var center := selected.global_position if _has_selection() else _staging_point()
	_spawn_group(center, int(_enemy_count.value), _formation.selected, 100.0, _enemy_type.selected,
		_enemy_still.button_pressed, _enemy_safe.button_pressed)


func _spawn_group(origin: Vector2, count: int, formation: int, distance: float, type: int,
		still: bool, safe: bool) -> void:
	var config := combat.enemy_configs[clampi(type, 0, combat.enemy_configs.size() - 1)]
	var stats: EnemyStats
	if type == 3:
		config = combat.boss_config
	elif type == 4:
		config = combat.enemy_configs[1]
		stats = EnemyStats.new()
		stats.max_hp = int(_dummy_hp.value)
	for index in count:
		var point := _formation_point(origin, formation, distance, count, index)
		var enemy := combat.add_enemy(config, point, stats)
		enemy.stationary = still
		enemy.passive = type == 4 and still
		enemy.no_attack = type == 4
		enemy.regeneration = _dummy_regen.value if type == 4 else 0.0
		enemy.health.damage_enabled = not safe
		if type == 4:
			enemy.profile_label = "Dummy"
			metrics.units[-enemy.spawn_id]["class"] = "Dummy"
			enemy.sprite.self_modulate = Color("#bcd9d8")


func _formation_point(origin: Vector2, formation: int, distance: float, count: int, index: int) -> Vector2:
	var point := origin + Vector2(distance, 0)
	match formation:
		0: point += Vector2(15 * index, 0)
		1: point = origin + Vector2(0, distance + 15 * index)
		2: point = origin + Vector2(distance + 11 * index, (index - (count - 1) / 2.0) * 15)
		3: point += Vector2((index % 5) * 17, (floori(index / 5.0) - floorf(count / 10.0)) * 18 + (index % 2) * 13)
		4: point = origin + Vector2.from_angle(TAU * index / count) * distance
		5:
			var bounds := arena.combat_bounds.grow(-36)
			var t := 4.0 * index / count
			var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end,
				Vector2(bounds.position.x, bounds.end.y)]
			var side := floori(t)
			point = (corners[side] as Vector2).lerp(corners[(side + 1) % 4], t - side)
	var field := arena.combat_bounds.grow(-30)
	return point.clamp(field.position, field.end)


func demo() -> void:
	_mode.select(0)
	_continuous.set_pressed_no_signal(false)
	reset()
	var config := classes[_hero_type.selected]
	var origin := arena.combat_bounds.get_center() + Vector2(-176, 76)
	selected = combat.add_hero(_loadout(config), origin)
	var layout: Array = DEMOS[config.id]
	_spawn_group(origin, layout[0], layout[1], layout[2], 4, config.id not in [&"druid", &"alchemist"], false)
	if config.id == &"cleric":
		selected.health.current = selected.health.maximum * 0.5
	elif config.id in [&"bard", &"paladin"]:
		for index in 2:
			var ally := combat.add_hero(_loadout(classes[0]), origin + Vector2(-26, (index * 2 - 1) * 27))
			ally.health.current *= 0.36 + index * 0.2
	if config.id == &"necromancer":
		_continuous.set_pressed_no_signal(true)
		_apply_controls()
	_refresh_picker()
	selected.special_remaining = 0.0
	_show_comparison(selected)
	_notice.text = "Demonstração · " + selected.skill.title
	_render_inspection()
	set_paused(false)


func _on_unit_added(unit: CombatUnit) -> void:
	unit.sprite.visible = _flags[&"sprites"]
	if unit is CombatHero:
		_refresh_picker()


func _set_flag(checked: bool, key: StringName) -> void:
	_flags[key] = checked
	if key in [&"sprites", &"vfx"]:
		combat.death_effects.visible = _flags[&"sprites"] and _flags[&"vfx"]
	if key == &"sprites":
		for hero: CombatHero in combat._heroes:
			hero.sprite.visible = checked
		for enemy: CombatEnemy in combat._enemies:
			enemy.sprite.visible = checked
		if is_instance_valid(arena.tower):
			arena.tower.get_node("Sprite2D").visible = checked
	if key == &"vfx":
		for projectile: CombatProjectile in combat.projectiles_layer.get_children():
			projectile.effects_visible = checked
			projectile.queue_redraw()
	combat.visuals.queue_redraw()


func _refresh_picker() -> void:
	_unit_picker.clear()
	_unit_picker.add_item("Selecionar herói", 0)
	var index := 0
	for hero: CombatHero in combat._heroes:
		_unit_picker.add_item("#%d · %s" % [hero.spawn_id, String(hero.loadout.hero_class.id).capitalize()], hero.spawn_id)
		if hero == selected:
			index = _unit_picker.item_count - 1
	_unit_picker.select(index)
	combat.visuals.selected = selected if _has_selection() else null
	combat.visuals.queue_redraw()


func _select_unit(index: int) -> void:
	selected = null
	var key := _unit_picker.get_item_id(index)
	for hero: CombatHero in combat._heroes:
		if hero.spawn_id == key:
			selected = hero
			break
	combat.visuals.selected = selected
	combat.visuals.queue_redraw()


func _render_inspection() -> void:
	var rows: PackedStringArray = []
	var stats: PackedStringArray = []
	if _flags[&"fps"]:
		var fps := Engine.get_frames_per_second()
		stats.append("%d FPS · %.1f ms\n%d heróis · %d inimigos · %d projéteis" % [fps, 1000.0 / maxf(1.0, fps),
			combat._heroes.size(), combat._enemies.size(), combat.projectiles_layer.get_child_count()])
	if not combat.running:
		stats.append("Survival encerrado · %d baixas" % combat.progress.enemy_kills)
	if _has_selection():
		var skill := selected.skill
		var unit_name := String(selected.loadout.hero_class.id).capitalize()
		rows.append("%s · %s%s" % [unit_name, selected.loadout.rank_label(),
			" · invulnerável" if not selected.health.damage_enabled else ""])
		rows.append("%.2f/%.2f HP   ·   %.2f ATK" % [selected.health.current,
			selected.health.maximum, selected.effective_attack()])
		rows.append("%.2f ataques/s · %.1f movimento" % [selected.attack_rate_multiplier() /
			combat.skills.interval(selected), selected.loadout.move_speed])
		var basic_name := selected.basic.title if selected.basic else "Melee"
		rows.append("%s · alcance %.1f" % [basic_name, selected.effective_reach()])
		rows.append(AI_LABELS[selected.state])
		if selected.animation_player.profile:
			rows.append("Quadro · %s %d" % [
				HeroAnimation.Pose.keys()[selected.animation_player.pose].to_lower(),
				selected.animation_player.frame_index + 1])
		if selected.hit_remaining > 0.0:
			rows.append("Hit · %.2f s" % selected.hit_remaining)
		elif selected.stagger_protection_remaining > 0.0:
			rows.append("Proteção · %.2f s · %.0f%%" % [selected.stagger_protection_remaining,
				_stagger_reduction * 100.0])
		var target := selected._target
		rows.append("Alvo · %s" % ("#%d" % target.spawn_id if is_instance_valid(target) and target.is_targetable() else "nenhum"))
		if skill:
			rows.append("")
			rows.append(skill.title + " · " + skill.type_label())
			rows.append("Base · " + skill.description if selected.loadout.effective_skill else skill.description)
			rows.append("Carga %.0f%% · %.2f s restantes" % [selected.skill_charge() * 100.0, selected.special_remaining])
		for key: StringName in selected.statuses:
			var status := selected.statuses[key]
			rows.append("%s · %.1f s · #%d" % [key, status.remaining, status.source])
		var record := metrics.units[selected.spawn_id]
		var survival := combat.elapsed_seconds - float(record.spawned)
		var basic_damage: float = record.basic_damage
		var skill_damage: float = record.skill_damage + record.summon_damage
		var time := maxf(0.001, survival)
		stats.append("Básico %.2f · %.2f DPS" % [basic_damage, basic_damage / time])
		stats.append("Skill %.2f · %.2f DPS" % [skill_damage, skill_damage / time])
		stats.append("Total %.2f · %.2f DPS" % [basic_damage + skill_damage, (basic_damage + skill_damage) / time])
		stats.append("%.2f s vivo · %.2f s em hit" % [survival, selected.hit_seconds])
		stats.append("%d ataques · %d ativações · %d hits" % [record.attacks, record.skills, record.hits])
		stats.append("%.2f cura · %.2f absorção · %d invocações" % [record.healing, record.absorbed, record.summons])
	_inspect.text = "\n".join(rows)
	_stats.text = "\n".join(stats)


func _has_selection() -> bool:
	return is_instance_valid(selected) and selected.is_targetable()


func _force() -> void:
	if _has_selection() and combat.running:
		var success := combat.skills.cast(selected, combat, true)
		_notice.text = "Habilidade executada." if success else "Sem condição válida para a habilidade."


func _force_basic() -> void:
	if _has_selection() and combat.running:
		var success := combat.skills.basic_attack(selected, combat, null, true)
		_notice.text = "Ataque básico executado." if success else "Sem alvo para o ataque básico."


func _set_charge(full: bool) -> void:
	if _has_selection():
		selected.special_remaining = 0.0 if full else selected.skill_cooldown()


func _set_cdr(percent: float) -> void:
	var id := classes[_hero_type.selected].id
	_cdr_by_class[id] = percent / 100.0
	for hero: CombatHero in combat._heroes:
		if hero.loadout.hero_class.id == id:
			hero.set_skill_cdr(hero.loadout.mastery_cdr + _cdr_by_class[id])


func _move() -> void:
	if _has_selection():
		_moving = true
		_notice.text = "Clique no chão para reposicionar o herói."


func _heal() -> void:
	if _has_selection():
		selected.health.heal(selected.health.maximum)


func _wound() -> void:
	if _has_selection():
		selected.health.take_damage(selected.health.maximum * 0.35)


func _fatal_damage() -> void:
	if _has_selection():
		var health := selected.health
		var residual := health.current / (1.0 - health.residual_damage_reduction)
		health.take_damage(health.shield + residual + 1.0)


func _set_stagger_reduction(enabled: bool) -> void:
	_stagger_reduction = 0.25 if enabled else 0.0
	combat.stagger_protection_damage_reduction = _stagger_reduction
	for hero: CombatHero in combat._heroes:
		hero.refresh_stagger_reduction()


func _toggle_invulnerability() -> void:
	if _has_selection():
		selected.health.damage_enabled = not selected.health.damage_enabled


func _remove() -> void:
	if _has_selection():
		combat.remove_hero(selected)
		selected = null
		_refresh_picker()


func _reset_cooldowns() -> void:
	for hero: CombatHero in combat._heroes:
		hero.special_remaining = 0.0
		hero._cooldown = 0.0
	for enemy: CombatEnemy in combat._enemies:
		enemy._cooldown = 0.0
	if is_instance_valid(arena.tower):
		arena.tower._cooldown = 0.0


func set_paused(value: bool) -> void:
	paused = value
	_pause.text = "Jogar" if paused else "Pausar"


func _toggle_pause() -> void:
	set_paused(not paused)


func _frame() -> void:
	set_paused(true)
	_step_pending = true


func _export() -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://hero-lab-%s-%d.json" % [stamp, Time.get_ticks_msec()]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(metrics.report(), "\t"))
		file.close()
		_notice.text = "Relatório salvo em " + ProjectSettings.globalize_path(path)
	else:
		_notice.text = "Falha ao exportar o relatório."

