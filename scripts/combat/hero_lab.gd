class_name HeroLab
extends Node2D

signal closed

const ARENA_PATH := "res://scenes/arena.tscn"
const MINIMAL_BENCHMARK := preload("res://scripts/combat/minimal_enemy_benchmark.gd")
const ENEMY_FOUNDATION := preload("res://scripts/combat/enemy_foundation_lab.gd")
const LightweightGroup := preload("res://scripts/combat/lightweight_enemy_group.gd")
const THEME := preload("res://data/ui/b01_iron.tres")
const HordeCapture := preload("res://scripts/combat/lab_performance_capture.gd")
const CAPTURE_ENEMIES := 300
const HISTORICAL_SIEGE_ENEMIES := 500
const CAPTURE_ROSTER := [&"guardian", &"knight", &"cleric", &"bard", &"druid",
	&"necromancer", &"paladin", &"firemage", &"archer", &"alchemist"]
const CAPTURE_SEED := 704
const DemonLord := preload("res://scripts/combat/demon_lord_spec.gd")
const DEMON_LORD_OPTION := 11
const PERFORMANCE_COUNTS := [100, 200, 500, 1000]
const MINIMAL_SCENARIO := 0
const FOUNDATION_SCENARIO := 1
const LIGHTWEIGHT_COMBAT_SCENARIO := 2
const LIGHTWEIGHT_SKILL_NOTES := {
	&"mage": "Projétil de dano direto, com base de 170% do ATK.",
	&"guardian": "Dano radial de 120% do ATK e redução de dano por 5 s.",
	&"alchemist": "Impacto de 75% do ATK e cinco pulsos de 35% na poça.",
	&"druid": "Impacto de 50% do ATK e dois pulsos de 50% na área de espinhos.",
}
const MINIMAL_MAX_COUNT := 2000
const STEP := 1.0 / 60.0
const AI_LABELS := ["Reposicionando", "Patrulhando", "Buscando", "Perseguindo", "Atacando", "Eliminado",
	"Recuperando movimento", "Reagindo ao dano"]
const SPEEDS := [0.25, 0.5, 1.0, 2.0, 4.0]
const FLAGS := {
	&"reach": "Alcance básico", &"skill_reach": "Alcance especial", &"detection": "Detecção", &"hitboxes": "Colisões",
	&"areas": "Áreas especiais", &"basic_areas": "Áreas básicas", &"trajectories": "Origem e trajetória dos projéteis", &"effect_origins": "Origens dos efeitos", &"targets": "Alvos",
	&"hp": "Barras de HP", &"charge": "Barras de carga", &"cooldowns": "Recargas", &"numbers": "Dano flutuante",
	&"healing": "Cura flutuante", &"statuses": "Status", &"vfx": "VFX",
	&"sprites": "Sprites", &"fps": "Entidades",
}
const DEMOS := {
	&"knight": [1, 0, 32], &"archer": [5, 4, 112], &"mage": [1, 0, 125],
	&"assassin": [3, 4, 28], &"guardian": [5, 3, 36], &"barbarian": [6, 4, 42],
	&"cleric": [1, 0, 50], &"firemage": [6, 3, 52], &"bard": [3, 3, 104],
	&"paladin": [8, 4, 67], &"lancer": [6, 0, 23], &"druid": [8, 3, 132],
	&"necromancer": [3, 3, 110], &"alchemist": [8, 2, 116],
}

var classes: Array[HeroConfig]
var mastery: MasteryProgress
const RelicPreview := preload("res://scripts/session/relic_progress.gd")
var _diagnostic_relics: Array[StringName] = []
var _diagnostic_monster_masteries: Array[String] = []
var arena: AshenArena
var combat: ArenaCombat
var metrics: LabMetrics
var selected: CombatHero
var paused := false
var _step_pending := false
var _accumulator := 0.0
var _refresh_delay := 0.0
var _moving := false
var _drag: Node2D
var _flags: Dictionary[StringName, bool] = {&"vfx": true, &"sprites": true, &"fps": true, &"hp": true, &"charge": true}
var _hero_type: OptionButton
var _rarity: OptionButton
var _hero_count: SpinBox
var _enemy_type: OptionButton
var _formation: OptionButton
var _enemy_count: SpinBox
var _enemy_still: CheckBox
var _dummy_hp: SpinBox
var _basic_enabled: CheckBox
var _skill_enabled: CheckBox
var _cdr: SpinBox
var _cdr_by_class: Dictionary[StringName, float] = {}
var _stagger_reduction := 0.0
var _seed: SpinBox
var _speed: OptionButton
var _mode: OptionButton
var _mastery: CheckBox
var _fixture_ids: Array[StringName] = []
var _fixture_list: VBoxContainer
var _comparison: Label
var _tower_safe: CheckBox
var _card_battle_enemies: SpinBox
var _card_battle_heroes: SpinBox
var _card_battle_respawn: CheckBox
var _tower_attack: CheckBox
var _enemies_ai: CheckBox
var _heroes_ai: CheckBox
var _continuous: CheckBox
var _unit_picker: OptionButton
var _diagnostic_level: SpinBox
var _diagnostic_cards: OptionButton
var _active_cards: OptionButton
var _card_parameters: Label
var _card_geometry: CheckBox
var _time_chromatic: CheckBox
var _diagnostic_choices: SoulChoices
var _card_overlay: SoulChoiceOverlay
var _inspect: Label
var _stats: Label
var _notice: Label
var _tabs: TabContainer
var _setup_sidebar: PanelContainer
var _pause: Button
var _performance_stats: Label
var _performance_start: Button
var _minimal: MINIMAL_BENCHMARK
var _foundation: ENEMY_FOUNDATION
var _foundation_controls: VBoxContainer
var _foundation_damage: SpinBox
var _foundation_hp: Label
var _foundation_target_hp: Label
var _foundation_initial_target_hp: SpinBox
var _foundation_targets_invulnerable: CheckBox
var _foundation_hit_one: Button
var _foundation_hit_all: Button
var _foundation_area_radius: SpinBox
var _foundation_area_interval: SpinBox
var _foundation_auto_damage: CheckBox
var _foundation_respawn: CheckBox
var _foundation_fade: CheckBox
var _foundation_drop: CheckBox
var _foundation_sample_time: float
var _foundation_sample_hits: int
var _foundation_sample_deaths: int
var _foundation_hits_per_second: float
var _foundation_deaths_per_second: float
var _lightweight_count: int
var _lightweight_respawn: CheckBox
var _lightweight_collisions: CheckBox
var _lightweight_congestion: CheckBox
var _leave_lightweight: Button
var _sandbox_controls: Array[Control] = []
var _sandbox_enemy_controls: VBoxContainer
var _performance_tab: int
var _inspection_panel: PanelContainer
var _leave_minimal: Button
var _performance_refresh: float
var _sampled_simulation: float
var _sampled_movement: int
var _horde_capture: HordeCapture
var _capture_button: Button
var _siege_capture_button: Button
var _capture_reset: Button
var _capture_status: Label
var _capture_path := ""
var _capture_activity: Dictionary
var _capture_window_size: Vector2i
var _capture_ashes := 0
var _capture_siege := false
var _capture_recruits: Array[StringName] = []
var _capture_enemy_replacements := 0
var _capture_hero_replacements := 0
var _capture_previous_controls: Dictionary[CheckBox, bool] = {}
var _capture_previous_flags: Dictionary[StringName, bool] = {}
var _capture_previous_seed: float
var _capture_previous_speed: int
var _capture_previous_mode: int
var _capture_previous_congestion_disabled: bool


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if mastery.global_tree != null:
		_mastery.set_pressed_no_signal(true)
	reset()


func reset(team: Array[HeroLoadout] = [], lightweight_count := 0, lightweight_waves := false,
		capture_setup := false, card_battle := false) -> void:
	_interrupt_horde_capture("arena_reset")
	_capture_recruits.clear()
	if not capture_setup:
		_restore_capture_setup()
	_diagnostic_choices = null
	_card_overlay = null
	if is_instance_valid(_foundation):
		remove_child(_foundation)
		_foundation.queue_free()
		_foundation = null
		_foundation_controls.hide()
		_performance_start.text = "Iniciar teste"
		_set_minimal_ui(false)
	if is_instance_valid(_minimal):
		remove_child(_minimal)
		_minimal.queue_free()
		_minimal = null
		_set_minimal_ui(false)
	_performance_refresh = 0.0
	_sampled_simulation = 0.0
	_sampled_movement = 0
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	selected = null
	_moving = false
	_accumulator = 0.0
	_step_pending = false
	arena = (load(ARENA_PATH) as PackedScene).instantiate()
	arena.auto_start = false
	add_child(arena)
	_drag = arena.get_node(^"HeroDrag")
	_drag.hero_grabbed.connect(_select_dragged_hero)
	_drag.set_capture_enabled(not paused)
	for node_name: String in ["CombatFeedback", "Inspection"]:
		var node := arena.get_node(node_name)
		arena.remove_child(node)
		node.queue_free()
	var fps_label: Label = arena.get_node("FPSOverlay/Label")
	fps_label.offset_top = 5.0
	fps_label.offset_bottom = 29.0
	arena.get_node("EnemyAIOverlay").process_mode = Node.PROCESS_MODE_DISABLED
	combat = arena.combat
	combat.lab_mode = true
	combat.lab_card_battle = card_battle
	combat.diagnostic_ashes = capture_setup
	_lightweight_count = lightweight_count
	if not capture_setup:
		combat.stagger_protection_damage_reduction = _stagger_reduction
		combat.skill_cdr_by_class = _cdr_by_class
	combat.lab_survival = _mode.selected == 2 and lightweight_count == 0
	combat.starting_team = team
	combat.spawn_seed = int(_seed.value)
	if card_battle:
		combat.journey = CombatJourney.new()
		combat.journey.state = CombatJourney.State.HORDE
	if not lightweight_waves:
		var points := PackedVector2Array()
		if lightweight_count > 0:
			points = _performance_spawn_points(lightweight_count, arena.combat_bounds,
				arena.tower.get_footprint(), combat.spawn_seed, 22.0, lightweight_count)
		combat.configure_population(points, lightweight_count, lightweight_count > 0 and _lightweight_collisions.button_pressed)
		combat.lightweight_respawn = lightweight_count > 0 and _lightweight_respawn.button_pressed
		combat.lightweight_enemies.congestion_aware = _lightweight_congestion.button_pressed
	for control in _sandbox_controls:
		control.visible = lightweight_count == 0
	_sandbox_enemy_controls.visible = lightweight_count == 0 and not lightweight_waves
	_mode.disabled = lightweight_count > 0
	_leave_lightweight.visible = lightweight_count > 0
	metrics = LabMetrics.new(combat)
	combat.unit_added.connect(_on_unit_added)
	combat.hero_defeated.connect(func(_id: int) -> void: _refresh_picker())
	combat.hold_ended.connect(_refresh_picker)
	var valid_tower := not _mastery.button_pressed or mastery.apply_tower(arena.tower, true)
	var use_global := _mastery.button_pressed and mastery.global_tree != null
	if use_global:
		var reposition := mastery.resolve_reposition(ArenaCombat.REPOSITION_INTERVAL)
		combat.reposition_interval = reposition.values[&"ATTRIBUTE.reposition_interval"]
	var relics: Array[StringName] = []
	var monster_masteries: Array[String] = []
	if lightweight_count == 0:
		relics = _diagnostic_relics
		monster_masteries = _diagnostic_monster_masteries
	if use_global or not relics.is_empty() or not monster_masteries.is_empty():
		var source := mastery if _mastery.button_pressed else MasteryProgress.new(mastery.catalog)
		_diagnostic_choices = SoulChoices.new(source, combat.spawn_seed, 10, 10, relics, monster_masteries)
		combat.apply_run_passives(_diagnostic_choices)
		combat.enable_hero_progression()
	if card_battle:
		combat.lightweight_respawn = _card_battle_respawn.button_pressed
		combat.lightweight_enemies.crystals = null
		var source := mastery if _mastery.button_pressed else MasteryProgress.new(mastery.catalog)
		_diagnostic_choices = SoulChoices.new(source, combat.spawn_seed,
			HeroProgression.BALANCE.soul_bar_initial, HeroProgression.BALANCE.soul_bar_increment,
			_diagnostic_relics, _diagnostic_monster_masteries)
		combat.soul_choices = _diagnostic_choices
		combat.enable_hero_progression()
	combat.start(ArenaCombat.Context.DIAGNOSTIC if lightweight_count > 0 else ArenaCombat.Context.HERO_LAB)
	if card_battle:
		var offer := SoulChoiceOverlay.new()
		offer.combat = combat
		arena.add_child(offer)
	combat.set_physics_process(false)
	combat.visuals.flags = _flags
	combat.visuals.card_effects.enabled = _card_geometry.button_pressed
	combat.time_distortion_chromatic_override = int(_time_chromatic.button_pressed)
	_refresh_card_parameters()
	_set_flag(_flags[&"sprites"], &"sprites")
	_apply_controls()
	_refresh_picker()
	_notice.text = "" if valid_tower else "COMBAT_INVALID_ATTRIBUTES"
	_render_inspection()


func _physics_process(delta: float) -> void:
	if is_instance_valid(_card_overlay) and _card_overlay.busy():
		return
	if paused and not _step_pending:
		return
	if _step_pending:
		_step_pending = false
		_advance_lab_step()
		return
	_accumulator += delta * float(SPEEDS[_speed.selected])
	while _accumulator + 0.000001 >= STEP:
		_accumulator -= STEP
		_advance_lab_step()


func session_context() -> ArenaCombat.Context:
	if is_instance_valid(_foundation) or is_instance_valid(_minimal):
		return ArenaCombat.Context.DIAGNOSTIC if is_inside_tree() else ArenaCombat.Context.INACTIVE
	return combat.session_context() if is_instance_valid(combat) else ArenaCombat.Context.INACTIVE


func set_diagnostic_relics(ids: Array) -> bool:
	if session_context() != ArenaCombat.Context.HERO_LAB or not RelicPreview.valid_ids(ids, 4):
		return false
	_diagnostic_relics.assign(ids)
	return true


func diagnostic_relics() -> Array[StringName]:
	return _diagnostic_relics.duplicate()


func _advance_lab_step() -> void:
	if is_instance_valid(_foundation):
		_foundation.advance(STEP)
		return
	if is_instance_valid(_minimal):
		_minimal.advance(STEP)
		return
	var card_waiting := _diagnostic_choices != null and _diagnostic_choices.queued_count() > 0
	combat.advance(STEP)
	if card_waiting and _diagnostic_choices.queued_count() == 0:
		_notice.text = tr("P071_LAB_APPLIED")
	if combat.diagnostic_ashes and not _capture_siege:
		_replace_capture_heroes()


func _process(delta: float) -> void:
	_tick_horde_capture()
	if is_instance_valid(_foundation):
		_foundation_sample_time += delta
		if _foundation_sample_time >= 0.5:
			_sample_foundation_rates()
			_update_foundation_stats()
		return
	if is_instance_valid(_minimal):
		_performance_refresh -= delta
		if _performance_refresh <= 0.0:
			_performance_refresh = 0.5
			_update_performance_stats(_minimal.entity_count, _minimal.moving_count if not paused else 0,
				_minimal.elapsed_seconds, _minimal.movement_calls)
		return
	_refresh_delay -= delta
	if _refresh_delay <= 0.0:
		_refresh_delay = 0.15
		_render_inspection()
	if _performance_stats.is_visible_in_tree():
		_performance_refresh -= delta
		if _performance_refresh <= 0.0:
			_performance_refresh = 0.5
			_refresh_performance_stats()


func _refresh_performance_stats() -> void:
	var group := combat.lightweight_enemies
	if combat.diagnostic_ashes:
		_performance_stats.text = tr(&"P144_COMBAT_STATS").format({
			"fps": roundi(Engine.get_frames_per_second()), "alive": group.count(), "deaths": group.deaths,
			"ashes": combat.crystals.active_count(), "areas": combat.skills.persistent_areas.active.size()})
		return
	_performance_stats.text = "FPS: %d · Vivos: %d\nHits: %d · Mortes: %d · Cristais ativos: %d" % [
		roundi(Engine.get_frames_per_second()), group.count(), group.hits_received + group.hits_caused,
		group.deaths, combat.crystals.active_count()]
	_performance_stats.text += "\nÁreas ativas: %d" % combat.skills.persistent_areas.active.size()
	_performance_stats.text += _movement_stats(group)


func _update_performance_stats(alive: int, moving: int, simulation: float, calls: int) -> void:
	var sim_delta := simulation - _sampled_simulation
	var rate := roundi((calls - _sampled_movement) / sim_delta) if sim_delta > 0.0 else 0
	_sampled_simulation = simulation
	_sampled_movement = calls
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var draw_text := str(draws) if DisplayServer.get_name() != "headless" and draws > 0 else "N/D"
	_performance_stats.text = "FPS: %d · %d entidades · %d em movimento\nDraw calls: %s · %d chamadas/s sim." % [
		roundi(Engine.get_frames_per_second()), alive, moving, draw_text, rate]


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_foundation):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var notice := _foundation.click_field(event.position, int(_foundation_initial_target_hp.value))
			if not notice.is_empty():
				_notice.text = notice
				_update_foundation_stats()
				get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_minimal):
		return
	if is_instance_valid(_card_overlay) and _card_overlay.busy():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := arena.viewport_to_world(event.position)
		if _moving and _has_selection():
			var result := combat.try_reposition(selected, point)
			_notice.text = "Herói reposicionado." if result == ArenaCombat.Drop.READY else "Destino bloqueado."
			_moving = result != ArenaCombat.Drop.READY
			_drag.set_capture_enabled(not paused and not _moving)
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
	_setup_sidebar = sidebar
	root.add_child(sidebar)
	sidebar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	sidebar.offset_left = -306
	sidebar.offset_top = 32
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
	_button(bar, "Sair", func() -> void:
		_interrupt_horde_capture("left_lab")
		closed.emit())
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
	_button(setup, "Reiniciar arena", _restart_arena)
	_sandbox_controls.append(_button(setup, "Iniciar Survival com a equipe", _survival))
	_button(setup, "Zerar recargas", _reset_cooldowns)
	_mastery = _check(setup, "Usar melhorias de maestria", false)
	_mastery.toggled.connect(_toggle_mastery)
	_tower_safe = _check(setup, "Torre invulnerável", true)
	_tower_attack = _check(setup, "Ataque da torre", false)
	_enemies_ai = _check(setup, "IA dos inimigos", true)
	_heroes_ai = _check(setup, "IA dos heróis", true)
	_continuous = _check(setup, "Ondas contínuas", false)
	_sandbox_controls.append(_continuous)
	for control: CheckBox in [_tower_safe, _tower_attack, _enemies_ai, _heroes_ai, _continuous]:
		control.toggled.connect(func(_pressed: bool) -> void: _apply_controls())

	_label(setup, "Batalha com cartas", 18, &"Heading")
	_card_battle_enemies = _spin(setup, "Inimigos simultâneos", 1, 1000, 150)
	_card_battle_heroes = _spin(setup, "Heróis aleatórios iniciais", 1, 50, 12)
	_card_battle_respawn = _check(setup, "Respawn automático de inimigos", true)
	_card_battle_respawn.toggled.connect(func(enabled: bool) -> void:
		if is_instance_valid(combat) and combat.lab_card_battle:
			combat.lightweight_respawn = enabled)
	_button(setup, "Iniciar batalha com cartas", _start_card_battle)

	var actors := _tab(_tabs, "Unidades")
	var names: PackedStringArray = []
	for config: HeroConfig in classes:
		names.append("%s · T%d" % [String(config.id).capitalize(), config.tier])
	_hero_type = _option(actors, names)
	_rarity = _option(actors, HeroLoadout.RARITY_NAMES)
	_rarity.visible = mastery.global_tree == null
	_hero_count = _spin(actors, "Quantidade de heróis", 1, 20, 1)
	_button(actors, "Adicionar heróis", _add_heroes)
	_sandbox_controls.append(_button(actors, "Demonstrar habilidade", demo))
	var sandbox_enemies := VBoxContainer.new()
	_sandbox_enemy_controls = sandbox_enemies
	actors.add_child(sandbox_enemies)
	_sandbox_controls.append(sandbox_enemies)
	_label(sandbox_enemies, "Inimigos", 20, &"Heading")
	_enemy_type = _option(sandbox_enemies, ["Comuns", "Chefe", "Alvo de treino"])
	for id in LesserBossSpec.IDS:
		_enemy_type.add_item(tr("P081_" + String(id).to_upper()))
	for id in GreaterBossSpec.IDS:
		_enemy_type.add_item(tr("P082_" + String(id).to_upper()))
	for id in SupremeBossSpec.IDS:
		_enemy_type.add_item(tr("P083_" + String(id).to_upper()))
	_enemy_type.add_item(tr(DemonLord.NAME_KEY))
	_enemy_type.select(2)
	_formation = _option(sandbox_enemies, ["Horizontal", "Vertical", "Diagonal", "Grupo", "Círculo", "Bordas"])
	_enemy_count = _spin(sandbox_enemies, "Quantidade de inimigos", 1, 1000, 3)
	_enemy_still = _check(sandbox_enemies, "Estacionários", true)
	_dummy_hp = _spin(sandbox_enemies, "HP do alvo de treino", 1, 999, 60)
	_button(sandbox_enemies, "Gerar inimigos", _add_enemies)
	_button(sandbox_enemies, "Remover inimigos", func() -> void: combat.clear_enemies())

	var masteries := _tab(_tabs, "Maestrias")
	_label(masteries, "Classe selecionada em Unidades", 16)
	_fixture_list = VBoxContainer.new()
	masteries.add_child(_fixture_list)
	_button(masteries, "Ativar as quatro da classe", _select_class_masteries)
	_button(masteries, "Limpar seleção de teste", _clear_fixture)
	_button(masteries, "Aplicar e demonstrar", _apply_and_demonstrate_masteries)
	_comparison = _label(masteries, "", 15)
	_comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_type.item_selected.connect(func(_index: int) -> void: _refresh_masteries())
	_refresh_masteries()

	var relic_tab := _tab(_tabs, tr("P112_RELIC_TAB"))
	var selectors: Array[OptionButton] = []
	var catalog := RelicPreview.Catalog
	var options := PackedStringArray([tr("P112_RELIC_NONE")])
	for id in catalog.ids():
		options.append(catalog.localized(id, "name"))
	for slot in range(4):
		selectors.append(_option(relic_tab, options))
	_button(relic_tab, tr("P112_RELIC_APPLY"), func() -> void:
		var ids: Array[StringName] = []
		for selector in selectors:
			if selector.selected > 0:
				ids.append(catalog.ids()[selector.selected - 1])
		if set_diagnostic_relics(ids):
			reset(_resolve_team())
		else:
			_notice.text = tr("P112_RELIC_INVALID")
	)
	var bestiary_tab := _tab(_tabs, tr("P12_BESTIARY"))
	var mastery_ids := LineEdit.new()
	mastery_ids.placeholder_text = tr("P12_IDS")
	bestiary_tab.add_child(mastery_ids)
	_button(bestiary_tab, tr("P112_RELIC_APPLY"), func() -> void:
		var ids := Array(mastery_ids.text.replace(" ", "").split(",", false))
		for id in ids:
			if not SoulContractProfile.Bestiary.REWARDS.has(id):
				_notice.text = tr("P12_INVALID")
				return
		_diagnostic_monster_masteries.assign(ids)
		reset(_resolve_team())
	)
	var debug := _tab(_tabs, "Debug")
	var cards_tab := _tab(_tabs, tr("P071_LAB_CARDS"))
	_diagnostic_cards = _option(cards_tab, PackedStringArray())
	for card in SoulCardContent.FRAMES:
		_diagnostic_cards.add_item(SoulCardContent.title_for(card), card)
	for card: int in SoulChoices.RECRUIT_CLASSES:
		_diagnostic_cards.add_item(SoulCardContent.title_for(card), card)
	for card in [SoulChoices.Card.COMMON, SoulChoices.Card.RARE, SoulChoices.Card.EPIC]:
		_diagnostic_cards.add_item(SoulCardContent.title_for(card), card)
	_diagnostic_cards.select(0)
	_button(cards_tab, tr("CARD_LAB_PREVIEW"), _show_diagnostic_cards.bind(1, true))
	_button(cards_tab, tr("P071_LAB_USE"), _show_diagnostic_cards.bind(1, false))
	_button(cards_tab, tr("CARD_LAB_OFFER"), _show_diagnostic_cards.bind(3, false))
	var active_tab := _tab(_tabs, tr("CARD_LAB_ACTIVE_TAB"))
	_active_cards = _option(active_tab, PackedStringArray())
	for card in SoulCardContent.FRAMES:
		if SoulChoices.active_effect(card) != null:
			_active_cards.add_item(SoulCardContent.title_for(card), card)
	_active_cards.select(0)
	_active_cards.item_selected.connect(func(_index: int) -> void: _refresh_card_parameters())
	_button(active_tab, tr("CARD_LAB_ACTIVATE"), _activate_lab_card)
	_card_geometry = _check(active_tab, tr("CARD_LAB_GEOMETRY"), SoulChoices.ACTIVE_EFFECTS.show_geometry)
	_card_geometry.toggled.connect(_toggle_card_geometry)
	var profile := SoulChoices.active_effect(SoulChoices.Card.TIME_DISTORTION).time_distortion
	_time_chromatic = _check(active_tab, tr("CARD_LAB_CHROMATIC"), profile.chromatic_enabled)
	_time_chromatic.toggled.connect(func(enabled: bool) -> void:
		if is_instance_valid(combat):
			combat.time_distortion_chromatic_override = int(enabled))
	_card_parameters = _label(active_tab, "", 14)
	_card_parameters.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var events_tab := _tab(_tabs, tr("WORLD_EVENTS_LAB"))
	for id: StringName in ArenaCombat.WorldEvents.EVENTS:
		_button(events_tab, tr(ArenaCombat.WorldEvents.HUD.KEYS[id][0]), _start_lab_event.bind(id))
	_button(events_tab, tr("P101_CANCEL_BUTTON"), func() -> void:
		if session_context() == ArenaCombat.Context.HERO_LAB:
			combat.world_events.cancel()
	)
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
	_label(debug, "F6 · Formas de combate", 15)
	var mitigation := _check(debug, "Proteção pós-hit · redução de 25%", false)
	mitigation.toggled.connect(_set_stagger_reduction)
	_button(debug, "Aplicar dano fatal", _fatal_damage)
	_button(debug, "Zerar carga da skill", _set_charge.bind(false))
	_button(debug, "Preencher carga da skill", _set_charge.bind(true))
	for key: StringName in FLAGS:
		var toggle := _check(debug, FLAGS[key], _flags.get(key, false))
		toggle.toggled.connect(_set_flag.bind(key))
	_button(debug, "Exportar relatório JSON", _export)
	var performance := _tab(_tabs, "Performance")
	_performance_tab = _tabs.get_tab_count() - 1
	_performance_stats = _label(performance, "", 14)
	_performance_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scenario := _option(performance, ["Minimal Enemy Benchmark", "Stress de dano em área", "Combate com inimigos comuns"])
	var enemy_count := _option(performance, ["100", "200", "500", "1.000", "2.000"])
	enemy_count.select(1)
	var minimal_mode := _option(performance, ["A — Static Sprites", "B — Movement Only",
		"C — Movement + Walk Animation", "D — Physics Movement + Walk Animation"])
	_performance_start = _button(performance, "Iniciar teste", func() -> void:
		if scenario.selected == LIGHTWEIGHT_COMBAT_SCENARIO:
			_start_lightweight_combat(PERFORMANCE_COUNTS[enemy_count.selected])
			return
		if scenario.selected == FOUNDATION_SCENARIO:
			_start_enemy_foundation(PERFORMANCE_COUNTS[enemy_count.selected])
			return
		if scenario.selected == MINIMAL_SCENARIO:
			var count: int = MINIMAL_MAX_COUNT if enemy_count.selected == PERFORMANCE_COUNTS.size() \
				else PERFORMANCE_COUNTS[enemy_count.selected]
			_start_minimal_benchmark(count, minimal_mode.selected as MINIMAL_BENCHMARK.Mode)
			return
	)
	_leave_minimal = _button(performance, "Sair do benchmark", func() -> void: reset())
	_leave_minimal.hide()
	_lightweight_collisions = _check(performance, "Colisão entre inimigos comuns", false)
	_lightweight_collisions.hide()
	_lightweight_collisions.toggled.connect(func(enabled: bool) -> void:
		_lightweight_congestion.disabled = not enabled
		var group := _active_lightweight_group()
		if group != null:
			group.common_collisions = enabled)
	_lightweight_congestion = _check(performance, "Congestion-Aware Movement (E08.1)", false)
	_lightweight_congestion.disabled = true
	_lightweight_congestion.hide()
	_lightweight_congestion.toggled.connect(func(enabled: bool) -> void:
		var group := _active_lightweight_group()
		if group != null:
			group.congestion_aware = enabled)
	_lightweight_respawn = _check(performance, "Respawn dos inimigos", false)
	_lightweight_respawn.hide()
	_lightweight_respawn.toggled.connect(func(enabled: bool) -> void:
		if is_instance_valid(combat) and _lightweight_count > 0:
			combat.lightweight_respawn = enabled)
	_leave_lightweight = _button(performance, "Sair do combate", func() -> void: reset())
	_leave_lightweight.hide()
	_capture_button = _button(performance, tr(&"P144_CAPTURE_START"), _start_horde_capture)
	_capture_button.visible = false
	_siege_capture_button = _button(performance, tr(&"P144_SIEGE_START"), _start_horde_capture.bind(true))
	_siege_capture_button.visible = false
	_capture_reset = _button(performance, tr(&"P144_CAPTURE_RESET"), _reset_after_capture)
	_capture_reset.visible = false
	_capture_status = _label(performance, "", 14)
	_capture_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_foundation_controls = VBoxContainer.new()
	performance.add_child(_foundation_controls)
	_foundation_controls.hide()
	_foundation_hp = _label(_foundation_controls, "", 14)
	_foundation_damage = _spin(_foundation_controls, "Dano do hit", 0, 999, 1)
	_foundation_damage.min_value = 0.25
	_foundation_damage.step = 0.25
	_foundation_damage.value = 1.0
	_foundation_damage.value_changed.connect(func(value: float) -> void: _foundation.area_damage = value)
	_foundation_hit_one = _button(_foundation_controls, "Atingir referência", _hit_foundation.bind(false))
	_foundation_hit_all = _button(_foundation_controls, "Atingir todos", _hit_foundation.bind(true))
	_build_foundation_area_controls()
	_foundation_target_hp = _label(_foundation_controls, "", 14)
	_foundation_initial_target_hp = _spin(_foundation_controls, "HP inicial dos alvos", 1, 999, 30)
	_foundation_initial_target_hp.tooltip_text = "Vale para cada novo marcador e para a torre ao iniciar ou reiniciar."
	_foundation_targets_invulnerable = _check(_foundation_controls, "Alvos invulneráveis", true)
	_foundation_targets_invulnerable.toggled.connect(func(enabled: bool) -> void:
		_foundation.set_targets_invulnerable(enabled))
	_button(_foundation_controls, "Adicionar alvo", func() -> void:
		_foundation.prepare_target_placement()
		_notice.text = "Clique no terreno para colocar um alvo.")
	_button(_foundation_controls, "Remover alvo selecionado", func() -> void:
		_foundation.remove_selected_target()
		_notice.text = ""
		_update_foundation_stats())
	_button(_foundation_controls, "Usar só a torre", func() -> void:
		_foundation.clear_targets()
		_notice.text = ""
		_update_foundation_stats())
	scenario.item_selected.connect(func(index: int) -> void:
		var minimal := index == MINIMAL_SCENARIO
		var foundation := index == FOUNDATION_SCENARIO
		var lightweight_combat := index == LIGHTWEIGHT_COMBAT_SCENARIO
		_capture_button.visible = lightweight_combat
		_siege_capture_button.visible = lightweight_combat
		_capture_reset.visible = lightweight_combat and _horde_capture != null
		_lightweight_respawn.visible = lightweight_combat
		_lightweight_collisions.visible = foundation or lightweight_combat
		_lightweight_congestion.visible = foundation or lightweight_combat
		if _lightweight_count > 0 and not lightweight_combat:
			reset()
		if (is_instance_valid(_minimal) and not minimal) or (is_instance_valid(_foundation) and not foundation):
			reset()
		minimal_mode.visible = minimal
		if minimal and enemy_count.item_count == PERFORMANCE_COUNTS.size():
			enemy_count.add_item("2.000")
		elif not minimal and enemy_count.item_count > PERFORMANCE_COUNTS.size():
			if enemy_count.selected == PERFORMANCE_COUNTS.size():
				enemy_count.select(PERFORMANCE_COUNTS.size() - 1)
			enemy_count.remove_item(PERFORMANCE_COUNTS.size()))
	_tabs.current_tab = 1

	var panel := PanelContainer.new()
	_inspection_panel = panel
	panel.theme_type_variation = &"FramedPanel"
	root.add_child(panel)
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size.x = 252
	var selection := VBoxContainer.new()
	panel.add_child(selection)
	_unit_picker = _option(selection, ["Selecionar herói"])
	_unit_picker.item_selected.connect(_select_unit)
	_diagnostic_level = _spin(selection, tr("P06_LAB_LEVEL"), 1, 5, 2)
	_button(selection, tr("P06_LAB_APPLY"), _diagnose_level)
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
	var team := _resolve_team()
	if team.is_empty():
		team.append(_loadout(classes[_hero_type.selected]))
	_mode.select(2)
	_continuous.set_pressed_no_signal(true)
	_tower_safe.set_pressed_no_signal(false)
	_tower_attack.set_pressed_no_signal(true)
	_enemies_ai.set_pressed_no_signal(true)
	_heroes_ai.set_pressed_no_signal(true)
	reset(team, 0, true)
	set_paused(false)


func _apply_controls() -> void:
	if not is_instance_valid(combat):
		return
	combat.enemy_ai = _enemies_ai.button_pressed
	combat.hero_ai = _heroes_ai.button_pressed
	combat.basic_enabled = _basic_enabled.button_pressed
	combat.skill_enabled = _skill_enabled.button_pressed
	combat.spawn_enabled = _continuous.button_pressed and _lightweight_count == 0
	combat.tower_attack = _tower_attack.button_pressed
	if combat.running and is_instance_valid(arena.tower):
		arena.tower.health.damage_enabled = not _tower_safe.button_pressed


func _loadout(config: HeroConfig) -> HeroLoadout:
	var setup := HeroLoadout.new()
	setup.hero_class = config
	if mastery.global_tree == null:
		setup.rarity = _rarity.selected as HeroLoadout.Rarity
	return _resolve_loadout(setup)


func _resolve_loadout(base: HeroLoadout) -> HeroLoadout:
	if _mastery.button_pressed:
		return mastery.effective_hero(base)
	return mastery.apply_individual(base, _fixture_ids)


func _resolve_team() -> Array[HeroLoadout]:
	var team: Array[HeroLoadout] = []
	if not is_instance_valid(combat):
		return team
	for hero: CombatHero in combat._heroes:
		if hero.summoner_id == 0 and hero.is_targetable():
			var base := HeroLoadout.new()
			base.hero_class = hero.loadout.hero_class
			base.rarity = hero.loadout.rarity
			team.append(_resolve_loadout(base))
	return team


func _toggle_mastery(_enabled: bool) -> void:
	var team := _resolve_team()
	reset(team, _lightweight_count, combat.lab_survival)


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


func _apply_and_demonstrate_masteries() -> void:
	if _lightweight_count == 0 and not combat.lab_survival:
		demo()
		return
	var config := classes[_hero_type.selected]
	reset(_resolve_team(), _lightweight_count, combat.lab_survival)
	for hero: CombatHero in combat._heroes:
		if hero.loadout.hero_class == config and (mastery.global_tree != null or int(hero.loadout.rarity) == _rarity.selected):
			selected = hero
			break
	if not _has_selection():
		_add_heroes()
	if _has_selection():
		selected.special_remaining = 0.0
		_refresh_picker()
		_show_comparison(selected)
		_notice.text = "Demonstração · " + selected.skill.display_title()
		_render_inspection()


func _show_comparison(hero: CombatHero) -> void:
	var setup := HeroLoadout.new()
	setup.hero_class = hero.loadout.hero_class
	setup.rarity = hero.loadout.rarity
	var rows := PackedStringArray()
	var labels := ["HP máximo", "ATK", "Intervalo básico (s)", "Alcance básico", "Movimento", "Projétil", "CDR permanente"]
	for index in MasteryUpgrade.ATTRIBUTES.size():
		var field: StringName = MasteryUpgrade.ATTRIBUTES[index]
		rows.append("%s · %.2f → %.2f" % [labels[index], setup.get(field), hero.loadout.get(field)])
	var base_skill := HeroSkill.for_class(setup.hero_class.id)
	rows.append("Skill CD · %.2f → %.2f s" % [base_skill.cooldown, hero.skill_cooldown()])
	var ids := mastery.acquired() if _mastery.button_pressed else _fixture_ids
	if _mastery.button_pressed:
		ids.append_array(mastery.hero_purchases)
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
				previous = base_skill
				effective = hero.skill
		if node.parameter == &"reach_multiplier":
			rows.append("%s · %.1f → %.1f px" % [node.title,
				base_skill.attack_reach(setup), hero.skill.attack_reach(hero.loadout)])
			continue
		rows.append("%s · %.3f → %.3f" % [node.title, previous.get(node.parameter), effective.get(node.parameter)])
	_comparison.text = "\n".join(rows)


func _add_heroes() -> void:
	var setup := _loadout(classes[_hero_type.selected])
	for index in int(_hero_count.value):
		var origin := _staging_point()
		if not origin.is_finite():
			_notice.text = "Área de posicionamento ocupada."
			break
		selected = combat.add_hero(setup, origin)
	_refresh_picker()


func _staging_point() -> Vector2:
	var origin := arena.combat_bounds.get_center() + Vector2(-176, 76)
	var group := combat.lightweight_enemies
	var check_collisions := group != null and group.common_collisions
	for index in 120:
		var point := origin + Vector2((index % 8) * 40, floori(index / 8.0) * 26)
		if not arena.combat_bounds.grow(-30).has_point(point):
			continue
		if check_collisions and not group.is_spawn_clear(point):
			continue
		var occupied := false
		for unit: CombatHero in combat._heroes:
			if unit.global_position.distance_squared_to(point) < 23.0 ** 2:
				occupied = true
				break
		if not occupied:
			return point
	return Vector2.INF if check_collisions else origin


func _add_enemies() -> void:
	var center := selected.global_position if _has_selection() else _staging_point()
	_spawn_group(center, int(_enemy_count.value), _formation.selected, 100.0, _enemy_type.selected,
		_enemy_still.button_pressed)


func _spawn_group(origin: Vector2, count: int, formation: int, distance: float, type: int,
		still: bool) -> void:
	var stats: EnemyStats
	if still or type == 2:
		stats = combat.lightweight_enemies.profile.duplicate() as EnemyStats
		if still:
			stats.move_speed = 0.0
		if type == 2:
			stats.max_hp = int(_dummy_hp.value)
			stats.attack_damage = 0
	for index in count:
		var point := _formation_point(origin, formation, distance, count, index)
		if type == 1:
			combat.add_boss(point)
		elif type == DEMON_LORD_OPTION:
			combat.add_boss(point, DemonLord.make(combat.boss_config))
		elif type >= 9:
			combat.add_boss(point, SupremeBossSpec.make(type - 9, combat.boss_config))
		elif type >= 6:
			combat.add_boss(point, GreaterBossSpec.make(type - 6, combat.boss_config))
		elif type >= 3:
			combat.add_boss(point, LesserBossSpec.make(type - 3, combat.boss_config))
		else:
			combat.lightweight_enemies.spawn_diagnostic(point, stats, combat._next_spawn_id)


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
	if selected == null:
		_notice.text = "COMBAT_INVALID_ATTRIBUTES"
		return
	var layout: Array = DEMOS[config.id]
	_spawn_group(origin, layout[0], layout[1], layout[2], 2, config.id not in [&"druid", &"alchemist"])
	if config.id == &"cleric":
		selected.health.current = selected.health.maximum * 0.5
	elif config.id in [&"bard", &"paladin"]:
		for index in 2:
			var ally := combat.add_hero(_loadout(classes[0]), origin + Vector2(-26, (index * 2 - 1) * 27))
			if ally != null:
				ally.health.current *= 0.36 + index * 0.2
	if config.id == &"necromancer":
		_continuous.set_pressed_no_signal(true)
		_apply_controls()
	_refresh_picker()
	selected.special_remaining = 0.0
	_show_comparison(selected)
	_notice.text = "Demonstração · " + selected.skill.display_title()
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
		combat.lightweight_enemies.visible = checked
		for hero: CombatHero in combat._heroes:
			hero.sprite.visible = checked and not hero.action_hidden
		for boss: CombatBoss in combat._bosses:
			boss.sprite.visible = checked
		if is_instance_valid(arena.tower):
			arena.tower.get_node("Sprite2D").visible = checked
	if key == &"vfx":
		for projectile: CombatProjectile in combat.projectiles_layer.get_children():
			projectile.effects_visible = checked
			projectile.queue_redraw()
	combat.visuals.refresh_flags()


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


func _select_unit(index: int) -> void:
	selected = null
	var key := _unit_picker.get_item_id(index)
	for hero: CombatHero in combat._heroes:
		if hero.spawn_id == key:
			selected = hero
			break
	combat.visuals.selected = selected


func _start_lab_event(id: StringName) -> void:
	if session_context() != ArenaCombat.Context.HERO_LAB:
		return
	var viewport_bounds := get_viewport().get_visible_rect()
	var start := arena.viewport_to_world(Vector2(_inspection_panel.get_global_rect().end.x, viewport_bounds.position.y))
	var end := arena.viewport_to_world(Vector2(_setup_sidebar.get_global_rect().position.x, viewport_bounds.end.y))
	if not combat.world_events.activate_lab(id, Rect2(start, end - start)):
		_notice.text = tr("WORLD_EVENTS_LAB_UNAVAILABLE")
		return
	_notice.text = ""
	if combat.run_passives == null:
		combat.apply_run_passives(_lab_run_choices())


func _lab_run_choices() -> SoulChoices:
	if _diagnostic_choices == null:
		var source := mastery
		if mastery.global_tree != null and not _mastery.button_pressed:
			source = MasteryProgress.new(mastery.catalog)
		_diagnostic_choices = SoulChoices.new(source, combat.spawn_seed)
	return _diagnostic_choices


func _show_diagnostic_cards(count: int, preview_only: bool) -> void:
	if not is_instance_valid(combat) or not combat.allows_card_diagnostics():
		return
	if not is_instance_valid(_card_overlay):
		_card_overlay = SoulChoiceOverlay.new()
		_card_overlay.diagnostic = true
		_card_overlay.combat = combat
		_card_overlay.diagnostic_resolved.connect(_report_diagnostic_card)
		arena.add_child(_card_overlay)
	var index := _diagnostic_cards.selected
	var ids: Array[int] = []
	for offset in count:
		ids.append(_diagnostic_cards.get_item_id((index + offset) % _diagnostic_cards.item_count))
	_card_overlay.show_diagnostic(ids, _lab_run_choices(), preview_only)


func _activate_lab_card() -> void:
	if not is_instance_valid(combat) or not combat.allows_card_diagnostics():
		return
	_report_diagnostic_card(_lab_run_choices().diagnose(combat, _active_cards.get_selected_id()))


func _toggle_card_geometry(enabled: bool) -> void:
	if is_instance_valid(combat):
		combat.visuals.card_effects.enabled = enabled


func _refresh_card_parameters() -> void:
	_card_parameters.text = SoulCardContent.effective_parameters(_active_cards.get_selected_id(), _lab_run_choices())


func _report_diagnostic_card(applied: bool) -> void:
	_notice.text = tr("CARD_LAB_QUEUED_PAUSED" if paused else "CARD_LAB_QUEUED") if applied \
		else tr("P071_LAB_INVALID")


func _diagnose_level() -> void:
	if not _has_selection() or not combat.running:
		return
	combat.enable_hero_progression()
	var target := int(_diagnostic_level.value)
	if target > selected.run_level:
		var xp := combat.hero_progression.thresholds[target - 2] - selected.run_xp
		combat.hero_progression.grant(selected, xp)
	combat.visuals.queue_redraw()
	_render_inspection()


func _render_inspection() -> void:
	var rows: PackedStringArray = []
	var stats: PackedStringArray = []
	if _flags[&"fps"]:
		stats.append("%d heróis · %d inimigos · %d projéteis" % [
			combat._heroes.size(), combat.enemy_targets().size(), combat.projectiles_layer.get_child_count()])
	if not combat.running:
		if combat.lab_survival:
			stats.append("Survival encerrado · %d baixas" % combat.progress.enemy_kills)
		else:
			stats.append("Torre destruída · reinicie a arena.")
	if _has_selection():
		var skill := selected.skill
		var unit_name := String(selected.loadout.hero_class.id).capitalize()
		rows.append("%s · %s%s" % [unit_name, selected.loadout.rank_label(),
			" · invulnerável" if not selected.health.damage_enabled else ""])
		rows.append("%.2f/%.2f HP   ·   %.2f ATK" % [selected.health.current,
			selected.health.maximum, selected.effective_attack()])
		rows.append("%.2f ataques/s · %.1f movimento" % [selected.attack_rate_multiplier() /
			combat.skills.interval(selected), selected.movement_speed()])
		if combat.hero_progression != null:
			rows.append(tr("P06_LEVEL") % selected.run_level + " · " + combat.hero_progression.xp_tooltip(selected))
		var basic_name := selected.basic.display_title() if selected.basic else "Melee"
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
			rows.append(skill.display_title() + " · " + skill.type_label())
			var note: String = LIGHTWEIGHT_SKILL_NOTES.get(selected.loadout.hero_class.id, "")
			if note.is_empty():
				note = "Base · " + skill.display_description() if selected.loadout.has_individual_upgrades else skill.display_description()
			rows.append(note)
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
		_drag.set_capture_enabled(false)
		_notice.text = "Clique no chão para reposicionar o herói."


func _select_dragged_hero(hero: CombatHero) -> void:
	selected = hero
	_refresh_picker()
	_render_inspection()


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
	for enemy: CombatBoss in combat._bosses:
		enemy._cooldown = 0.0
	for enemy in combat.lightweight_enemies.live_targets():
		enemy.next_attack_at = 0.0
	if is_instance_valid(arena.tower):
		arena.tower._cooldown = 0.0


func set_paused(value: bool) -> void:
	paused = value
	if is_instance_valid(_drag):
		_drag.set_capture_enabled(not paused and not _moving)
	_pause.text = "Jogar" if paused else "Pausar"


func _toggle_pause() -> void:
	set_paused(not paused)


func _frame() -> void:
	set_paused(true)
	_step_pending = true


func _export() -> void:
	_export_report(metrics.report(), "hero-lab")


func _export_report(report: Dictionary, prefix: String) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://%s-%s-%d.json" % [prefix, stamp, Time.get_ticks_msec()]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
		_notice.text = "Relatório salvo em " + ProjectSettings.globalize_path(path)
	else:
		_notice.text = "Falha ao exportar o relatório."



func _start_minimal_benchmark(count: int, mode: MINIMAL_BENCHMARK.Mode) -> void:
	if is_instance_valid(_foundation):
		reset()
	if not is_instance_valid(_minimal):
		_minimal = MINIMAL_BENCHMARK.new()
		_minimal.setup_field(arena, arena.combat_bounds, arena.tower.get_footprint())
		_detach_lab_arena()
		add_child(_minimal)
	var spacing := 18.0 if count == MINIMAL_MAX_COUNT else 22.0
	var points := _performance_spawn_points(count, _minimal.bounds, _minimal.tower_footprint,
		int(_seed.value), spacing)
	_minimal.start(points, mode)
	_prepare_isolated_ui("Sair do benchmark")


func _start_enemy_foundation(count: int) -> void:
	if is_instance_valid(_foundation) or is_instance_valid(_minimal):
		reset()
	_foundation = ENEMY_FOUNDATION.new()
	_foundation.setup_field(arena, arena.combat_bounds, arena.tower.get_footprint())
	var seed_value := int(_seed.value)
	var points := _performance_spawn_points(count, _foundation.bounds, _foundation.tower_footprint, seed_value, 22.0, count)
	_foundation.setup_crystals(arena, seed_value)
	_detach_lab_arena()
	add_child(_foundation)
	_foundation.start(points, count, int(_foundation_initial_target_hp.value),
		_foundation_targets_invulnerable.button_pressed, _lightweight_collisions.button_pressed)
	_foundation.enemy_group().congestion_aware = _lightweight_congestion.button_pressed
	_foundation.area_damage = _foundation_damage.value
	_foundation.area_radius = _foundation_area_radius.value
	_foundation.area_interval = _foundation_area_interval.value
	_foundation.automatic_damage = _foundation_auto_damage.button_pressed
	_foundation.automatic_respawn = _foundation_respawn.button_pressed
	_foundation.ashen_fade_enabled = _foundation_fade.button_pressed
	_foundation.crystal_drop_enabled = _foundation_drop.button_pressed
	_foundation_sample_time = 0.0
	_foundation_sample_hits = 0
	_foundation_sample_deaths = 0
	_foundation_hits_per_second = 0.0
	_foundation_deaths_per_second = 0.0
	_prepare_isolated_ui("Sair do stress de dano em área")
	_performance_start.text = "Reiniciar cenário"
	_foundation_controls.show()
	_update_foundation_stats()


func _start_card_battle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed.value) ^ 0x4845524F
	var team: Array[HeroLoadout] = []
	for index in int(_card_battle_heroes.value):
		team.append(_loadout(classes[rng.randi_range(0, classes.size() - 1)]))
	_mode.select(1)
	reset(team, int(_card_battle_enemies.value), false, false, true)
	set_paused(false)
	_notice.text = "Derrote inimigos e acumule cinzas para abrir ofertas da Soul Bar."


func _restart_arena() -> void:
	if is_instance_valid(combat) and combat.lab_card_battle:
		_start_card_battle()
	elif _lightweight_count > 0:
		_start_lightweight_combat(_lightweight_count)
	elif combat.lab_survival:
		_survival()
	else:
		reset()


func _start_lightweight_combat(count: int) -> void:
	var team := _resolve_team()
	_mode.select(1)
	reset(team, count)
	set_paused(false)
	_refresh_performance_stats()
	_notice.text = "Adicione heróis em Unidades. Use Arena para controlar a torre."


func _start_horde_capture(siege := false) -> void:
	if not SoulContractProfile.has_isolated_root() or DisplayServer.get_name() == "headless":
		_capture_status.text = tr(&"P144_CAPTURE_REQUIRES_WINDOW")
		return
	_interrupt_horde_capture("restarted")
	var idle := HordeCapture.snapshot(combat) if _lightweight_count == 0 and is_instance_valid(combat) else {}
	_remember_capture_setup()
	_seed.set_value_no_signal(CAPTURE_SEED)
	_speed.select(2)
	_mode.select(1)
	_mastery.set_pressed_no_signal(false)
	_tower_safe.set_pressed_no_signal(siege)
	_tower_attack.set_pressed_no_signal(true)
	_enemies_ai.set_pressed_no_signal(true)
	_heroes_ai.set_pressed_no_signal(true)
	_basic_enabled.set_pressed_no_signal(true)
	_skill_enabled.set_pressed_no_signal(true)
	_continuous.set_pressed_no_signal(false)
	_lightweight_collisions.set_pressed_no_signal(true)
	_lightweight_congestion.disabled = false
	_lightweight_congestion.set_pressed_no_signal(true)
	_lightweight_respawn.set_pressed_no_signal(true)
	for key: StringName in FLAGS:
		_flags[key] = key in [&"vfx", &"sprites", &"fps", &"hp", &"charge"]
	var team: Array[HeroLoadout] = []
	var roster := PackedStringArray()
	var recruitment := SoulRecruitment.new()
	if siege:
		for config in classes:
			roster.append(String(config.id))
	else:
		for id in CAPTURE_ROSTER:
			roster.append(String(id))
	for id in roster:
		team.append(recruitment.loadout_for(StringName(id)))
	var target := HISTORICAL_SIEGE_ENEMIES if siege else CAPTURE_ENEMIES
	_capture_siege = siege
	reset(team, target, false, true)
	if not siege:
		arena.tower.health.diagnostic_hp_floor = 1.0
	combat.enable_hero_progression()
	for hero: CombatHero in combat.living_heroes():
		combat.hero_progression.grant(hero, combat.hero_progression.thresholds[-1])
		if not siege:
			_track_capture_recruit(hero)
	_capture_enemy_replacements = 0
	_capture_hero_replacements = 0
	combat.lightweight_enemies.enemy_added.connect(func(_enemy: CombatTarget) -> void:
		_capture_enemy_replacements += 1)
	_capture_ashes = 0
	combat.crystals.absorbed.connect(func(value: int) -> void: _capture_ashes += value)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	_capture_path = "user://p14-4-combat-%s-%d.json" % [stamp, Time.get_ticks_msec()]
	_capture_activity = {}
	_capture_window_size = get_window().size
	_capture_siege = siege
	_horde_capture = HordeCapture.new()
	_horde_capture.begin({"scenario": "Invulnerable tower siege" if siege else "Common enemy combat",
		"target_common_alive": target, "target_recruited_alive": 0 if siege else CAPTURE_ROSTER.size(),
		"tower_hp_floor": arena.tower.health.diagnostic_hp_floor,
		"seed": CAPTURE_SEED, "roster": roster, "hero_level": 5, "permanent_masteries": [], "relics": [],
		"collisions": true, "congestion_e08_1": true, "respawn": true, "tower_vulnerable": not siege,
		"tower_attack": true, "hero_ai": true, "enemy_ai": true, "basic_attacks": true, "skills": true,
		"sprites": "1x", "walk": "Original", "filter": "Smooth", "drops": "Ashes",
		"visual_flags": _flags.duplicate(), "speed": 1.0, "preload_snapshot": idle})
	_capture_reset.visible = true
	set_paused(false)
	_capture_status.text = tr(&"P144_CAPTURE_WARMING")


func _remember_capture_setup() -> void:
	if not _capture_previous_controls.is_empty():
		return
	for control: CheckBox in [_mastery, _tower_safe, _tower_attack, _enemies_ai, _heroes_ai,
			_basic_enabled, _skill_enabled, _continuous, _lightweight_collisions, _lightweight_congestion,
			_lightweight_respawn]:
		_capture_previous_controls[control] = control.button_pressed
	_capture_previous_flags = _flags.duplicate()
	_capture_previous_seed = _seed.value
	_capture_previous_speed = _speed.selected
	_capture_previous_mode = _mode.selected
	_capture_previous_congestion_disabled = _lightweight_congestion.disabled


func _restore_capture_setup() -> void:
	if _capture_previous_controls.is_empty():
		return
	for control: CheckBox in _capture_previous_controls:
		control.set_pressed_no_signal(_capture_previous_controls[control])
	_capture_previous_controls.clear()
	_flags = _capture_previous_flags
	_seed.set_value_no_signal(_capture_previous_seed)
	_speed.select(_capture_previous_speed)
	_mode.select(_capture_previous_mode)
	_lightweight_congestion.disabled = _capture_previous_congestion_disabled


func _track_capture_recruit(hero: CombatHero) -> void:
	var id := hero.loadout.hero_class.id
	hero.died.connect(func(_unit: CombatUnit) -> void: _capture_recruits.append(id), CONNECT_ONE_SHOT)


func _replace_capture_heroes() -> void:
	if _capture_recruits.is_empty():
		return
	var recruitment := SoulRecruitment.new()
	for index in range(_capture_recruits.size() - 1, -1, -1):
		var setup := recruitment.loadout_for(_capture_recruits[index])
		var spawn_point := combat.find_recruit_position(setup)
		var hero := recruitment.spawn_loadout(combat, setup, spawn_point, MasteryProgress.new(mastery.catalog))
		if hero == null:
			continue
		combat.hero_progression.grant(hero, combat.hero_progression.thresholds[-1])
		_track_capture_recruit(hero)
		_capture_recruits.remove_at(index)
		_capture_hero_replacements += 1


func _tick_horde_capture() -> void:
	if _horde_capture == null or not _horde_capture.running():
		return
	if not is_instance_valid(combat) or not combat.running:
		_interrupt_horde_capture("combat_or_team_ended")
		return
	var group := combat.lightweight_enemies
	var valid := not paused and _speed.selected == 2 and get_window().has_focus() \
		and get_window().size == _capture_window_size and group.common_collisions and group.congestion_aware \
		and combat.lightweight_respawn and combat.tower_attack \
		and arena.tower.health.damage_enabled == (not _capture_siege) \
		and combat.hero_ai and combat.enemy_ai and combat.basic_enabled and combat.skill_enabled \
		and _flags[&"sprites"] and _flags[&"vfx"]
	if not valid:
		_interrupt_horde_capture("window_or_combat_settings_changed")
		return
	if _horde_capture.tick(combat, true):
		_save_horde_capture()
	elif _horde_capture.status() == "measuring":
		var caption := tr(&"P144_CAPTURE_MEASURING").format({
			"seconds": floori(_horde_capture.elapsed_seconds())})
		if _capture_status.text != caption:
			_capture_status.text = caption


func _interrupt_horde_capture(reason: String) -> void:
	if _horde_capture != null and _horde_capture.running():
		_horde_capture.interrupt(reason)
		_save_horde_capture()


func _save_horde_capture() -> void:
	if _capture_activity.is_empty() and is_instance_valid(combat):
		_capture_activity = {"basic_attacks": 0, "skills": 0, "summons": 0,
			"common_deaths": combat.lightweight_enemies.deaths, "ashes_absorbed": _capture_ashes,
			"hero_deaths": combat._hero_deaths, "hero_replacements": _capture_hero_replacements,
			"common_replacements": _capture_enemy_replacements}
		for row: Dictionary in metrics.units.values():
			_capture_activity.basic_attacks += int(row.attacks)
			_capture_activity.skills += int(row.skills)
			_capture_activity.summons += int(row.summons)
	var report := _horde_capture.report()
	report["historical_siege_reference"] = _capture_siege
	report["activity_including_warmup"] = _capture_activity
	var file := FileAccess.open(_capture_path, FileAccess.WRITE)
	if file == null:
		_capture_status.text = tr(&"P144_CAPTURE_WRITE_FAILED")
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	_capture_status.text = tr(&"P144_CAPTURE_SAVED").format({
		"path": ProjectSettings.globalize_path(_capture_path), "status": _horde_capture.status()})


func _reset_after_capture() -> void:
	if _horde_capture == null:
		return
	var captured := _horde_capture
	var removed: WeakRef = weakref(arena)
	reset()
	var clean_arena := arena
	await get_tree().create_timer(2.0, true, false, true).timeout
	if captured != _horde_capture or not is_instance_valid(clean_arena) or arena != clean_arena:
		return
	_horde_capture.record_reset(combat)
	_capture_activity["previous_arena_freed"] = removed.get_ref() == null
	_save_horde_capture()


func _build_foundation_area_controls() -> void:
	_foundation_area_radius = _spin(_foundation_controls, "Raio da área (px)", 8, 1600, 120)
	_foundation_area_radius.value_changed.connect(func(value: float) -> void: _foundation.area_radius = value)
	_foundation_area_interval = _spin(_foundation_controls, "Intervalo dos hits (s)", 0, 60, 1)
	_foundation_area_interval.min_value = 0.1
	_foundation_area_interval.step = 0.1
	_foundation_area_interval.value = 1.0
	_foundation_area_interval.value_changed.connect(func(value: float) -> void: _foundation.area_interval = value)
	_button(_foundation_controls, "Posicionar área", func() -> void:
		_foundation.prepare_area_placement()
		_notice.text = "Clique no terreno para posicionar a área.")
	_button(_foundation_controls, "Aplicar dano em área", func() -> void:
		_notice.text = "" if _foundation.pulse_area() else "Posicione a área antes de aplicar o dano."
		_update_foundation_stats())
	_foundation_auto_damage = _check(_foundation_controls, "Dano automático em área", false)
	_foundation_auto_damage.toggled.connect(func(enabled: bool) -> void: _foundation.automatic_damage = enabled)
	_foundation_respawn = _check(_foundation_controls, "Respawn automático", false)
	_foundation_respawn.toggled.connect(func(enabled: bool) -> void: _foundation.automatic_respawn = enabled)
	_foundation_fade = _check(_foundation_controls, "Ashen Fade", true)
	_foundation_fade.toggled.connect(func(enabled: bool) -> void: _foundation.ashen_fade_enabled = enabled)
	_foundation_drop = _check(_foundation_controls, "Drop de cristais", true)
	_foundation_drop.toggled.connect(func(enabled: bool) -> void: _foundation.crystal_drop_enabled = enabled)


func _hit_foundation(all_enemies: bool) -> void:
	if all_enemies:
		_foundation.hit_all(_foundation_damage.value)
	else:
		_foundation.hit_reference(_foundation_damage.value)
	_update_foundation_stats()


func _update_foundation_stats() -> void:
	var alive := _foundation.count()
	var hp := _foundation.reference_hp()
	_performance_stats.text = "FPS: %d · Vivos: %d\nHits/s: %.1f · Mortes/s: %.1f\nEm fade: %d · Cristais: %d" % [
		roundi(Engine.get_frames_per_second()), alive, _foundation_hits_per_second,
		_foundation_deaths_per_second, _foundation.active_fades(), _foundation.active_crystals()]
	_performance_stats.text += _movement_stats(_foundation.enemy_group())
	_foundation_hp.text = "HP da referência: %s / %d%s" % [
		String.num(hp, 2), _foundation.max_hp(), " · removida" if hp == 0.0 else ""]
	_foundation_target_hp.text = _foundation.target_hp_text()
	_foundation_hit_one.disabled = hp == 0.0
	_foundation_hit_all.disabled = alive == 0


func _active_lightweight_group() -> LightweightGroup:
	if is_instance_valid(_foundation):
		return _foundation.enemy_group()
	if is_instance_valid(combat):
		return combat.lightweight_enemies
	return null


func _movement_stats(group: LightweightGroup) -> String:
	if not group.common_collisions:
		return ""
	return "\nBloqueados: %d · Tentativas/s: %.0f" % [group.blocked_enemies, group.movement_attempts_per_second]


func _sample_foundation_rates() -> void:
	var hits := _foundation.hit_total()
	var deaths := _foundation.death_total()
	_foundation_hits_per_second = (hits - _foundation_sample_hits) / _foundation_sample_time
	_foundation_deaths_per_second = (deaths - _foundation_sample_deaths) / _foundation_sample_time
	_foundation_sample_hits = hits
	_foundation_sample_deaths = deaths
	_foundation_sample_time = 0.0


func _detach_lab_arena() -> void:
	_interrupt_horde_capture("arena_detached")
	_restore_capture_setup()
	remove_child(arena)
	arena.queue_free()
	arena = null
	combat = null
	metrics = null
	selected = null


func _prepare_isolated_ui(exit_label: String) -> void:
	_speed.select(2)
	_accumulator = 0.0
	_step_pending = false
	_performance_refresh = 0.0
	_sampled_simulation = 0.0
	_sampled_movement = 0
	_notice.text = ""
	set_paused(false)
	_leave_minimal.text = exit_label
	_set_minimal_ui(true)


func _set_minimal_ui(active: bool) -> void:
	_inspection_panel.visible = not active
	_leave_minimal.visible = active
	if active:
		_tabs.current_tab = _performance_tab
	for index in _tabs.get_tab_count():
		if index != _performance_tab:
			_tabs.set_tab_disabled(index, active)


func _performance_spawn_points(count: int, bounds: Rect2, footprint: Rect2, seed_value: int,
		spacing := 22.0, reserve := 0) -> PackedVector2Array:
	var points: Array[Vector2] = []
	var field := bounds.grow(-34.0)
	var keep_clear := footprint.grow(68.0)
	for row in floori(field.size.y / spacing):
		for column in floori(field.size.x / spacing):
			var point := field.position + Vector2(column, row) * spacing
			if not keep_clear.has_point(point):
				points.append(point)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sample_size := mini(count + reserve, points.size())
	for index in sample_size:
		var other := rng.randi_range(index, points.size() - 1)
		var point := points[index]
		points[index] = points[other]
		points[other] = point
	return PackedVector2Array(points.slice(0, sample_size))
