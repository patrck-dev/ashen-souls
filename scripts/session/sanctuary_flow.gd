extends "res://scripts/ui/journey_presentation.gd"

const HUD_THEME := preload("res://data/ui/sanctuary_home_theme.tres")

var _profile := SoulContractProfile.new()
var _arena: AshenArena
const ENCOUNTER_SCENE := preload("res://scenes/ui/arena_encounter_view.tscn")
const RESULTS_SCENE := preload("res://scenes/ui/run_results_view.tscn")
const PREPARATION_SCENE := preload("res://scenes/ui/arena_preparation.tscn")
var _screen: ArenaPreparation
var _home: HomeView
const HomeView := preload("res://scripts/ui/sanctuary_home.gd")
const HOME_PATH := "res://scenes/ui/sanctuary_home.tscn"
const PAUSE_SCENE := preload("res://scenes/ui/arena_pause.tscn")
const SETTINGS_SCENE := preload("res://scenes/ui/settings_screen.tscn")
var _settings: Control
var _pause_settings: Button
var _pause_view: ArenaPause
var _selected := -1
const MetaView := preload("res://scripts/ui/metaprogression_view.gd")
const META_SCENE := preload("res://scenes/ui/metaprogression_view.tscn")
var _settings_return := Callable()
const CollectionView := preload("res://scripts/ui/cinematic_collection.gd")
const RelicView := preload("res://scripts/ui/relic_loadout_view.gd")
const RELIC_SCENE := preload("res://scenes/ui/relic_loadout_view.tscn")
const RelicCatalog := SoulContractProfile.Relics.Catalog
var _relic_selection: StringName
var _relic_filter := 0
const BestiaryView := preload("res://scripts/ui/bestiary_view.gd")
const BESTIARY_SCENE := preload("res://scenes/ui/bestiary_view.tscn")
var _bestiary_before: Dictionary
var _bestiary_bosses := false
var _bestiary_filter := 0
var _bestiary_selection: StringName
var _heroes_tier := 0
var _heroes_query := ""
var _tree_pan := Vector2.ZERO
var _tree_zoom := 1.0
var _shop_focus: StringName
var _near_greater := false
var _near_demon_lord := false
var _phoenix_until := -1.0
var _interface_layer: CanvasLayer
var _hero_class: StringName = &"knight"
var _tree_focus: StringName = &"sanctuary"
var _tree_filter := -1
var _terminal_cycle := 0
var _settled := false
var _terminal_attempted := false
var _abandon: Button
var _seen_awakenings := 0
var _awakening_until := 0.0
var _shown_relic: StringName
var _relic_notice_until := 0.0
var _encounter: ArenaEncounterView
var _results: RunResultsView
var _terminal_result: RunResult
var _encounter_name := ""
var _hud_phase := -1
var _relic_override := false
var _diagnostic_relics: Array[StringName] = []
var _prepared_relics: Array[StringName] = []
var _soul_bar_increment: int = HeroProgression.BALANCE.soul_bar_increment


var _flow_host: Node
var _run_context := ArenaCombat.Context.DIAGNOSTIC


func _mount_sanctuary(host: Node, home_scene: PackedScene = null) -> void:
	_flow_host = host
	var layer := CanvasLayer.new()
	_interface_layer = layer
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_flow_host.add_child(layer)
	_screen = PREPARATION_SCENE.instantiate() as ArenaPreparation
	_screen.hide()
	layer.add_child(_screen)
	_screen.confirmed.connect(_battle)
	_screen.returned.connect(_return_to_shop)
	var scene := home_scene if home_scene != null else load(HOME_PATH) as PackedScene
	_home = scene.instantiate() as HomeView
	layer.add_child(_home)
	var actions: Dictionary[StringName, Callable] = {
		&"P092_TREE": _open_metaprogression.bind(false), &"P06_HEROES": _open_metaprogression.bind(true),
		&"P112_RELIC_TAB": _open_relics, &"P12_BESTIARY": _open_bestiary,
		&"P092_LAB": _open_lab, &"UI_SETTINGS": _open_settings.bind(false),
		&"SANCTUARY_BATTLE": _prepare_team,
	}
	for id in actions:
		var action := actions[id]
		_home.actions[id].pressed.connect(func() -> void:
			_shop_focus = id
			action.call()
		)
	_home.purchase_requested.connect(_purchase_offer)
	_mount_settings(host)
	_render_shop()


func _mount_settings(host: Node) -> void:
	if is_instance_valid(_settings):
		return
	var settings_layer := CanvasLayer.new()
	settings_layer.layer = 12
	host.add_child(settings_layer)
	_settings = SETTINGS_SCENE.instantiate()
	settings_layer.add_child(_settings)
	_settings.closed.connect(_close_settings)


func _render_shop() -> void:
	_screen.hide()
	_home.show()
	_home.refresh(_profile, _selected)
	_home.focus_action(_shop_focus)


func _open_settings(from_pause: bool) -> void:
	if not from_pause and is_instance_valid(_home):
		_home.hide()
	_settings.open(from_pause)
	if from_pause and is_instance_valid(_pause_view):
		_pause_view.present(false)


func _close_settings() -> void:
	if _settings_return.is_valid():
		var reopen := _settings_return
		_settings_return = Callable()
		reopen.call()
		return
	if is_instance_valid(_arena) and _arena.combat.running:
		_refresh()
		if is_instance_valid(_pause_settings):
			_pause_settings.grab_focus()
	else:
		_render_shop()


func _open_bestiary(focus_settings := false) -> void:
	_home.hide()
	var view := BESTIARY_SCENE.instantiate() as BestiaryView
	view.book = _profile.bestiary
	if _settled:
		view.prior_book = _bestiary_before
	view._bosses = _bestiary_bosses
	view.filter_index = _bestiary_filter
	view.selected_id = _bestiary_selection
	var remember := func() -> void:
		_bestiary_bosses = view._bosses
		_bestiary_filter = view.filter_index
		_bestiary_selection = view.selected_id
	_mount_collection(view, remember, _open_bestiary.bind(true), focus_settings)


func _open_relics(focus_settings := false) -> void:
	_home.hide()
	var view := RELIC_SCENE.instantiate() as RelicView
	view.profile = _profile
	view.selected = _relic_selection
	view.specialty_filter = _relic_filter
	var receipt: Dictionary = _profile.snapshot().relics.receipt
	if receipt.get("cycle", 0) == _profile.cycle - 1:
		view.recent_id = receipt.get("id", &"")
	var remember := func() -> void:
		_relic_selection = view.selected
		_relic_filter = view.specialty_filter
	_mount_collection(view, remember, _open_relics.bind(true), focus_settings)


func _mount_collection(view: CollectionView, remember: Callable, reopen: Callable, focus_settings: bool) -> void:
	view.closed.connect(func() -> void:
		remember.call()
		view.hide()
		view.queue_free()
		_render_shop()
	, CONNECT_ONE_SHOT)
	view.settings_requested.connect(func() -> void:
		remember.call()
		view.hide()
		view.queue_free()
		_settings_return = reopen
		_open_settings(false)
	, CONNECT_ONE_SHOT)
	_interface_layer.add_child(view)
	if focus_settings:
		view.settings_button.grab_focus()


func _open_metaprogression(heroes: bool, focus_settings := false) -> void:
	_home.hide()
	var view := META_SCENE.instantiate() as MetaView
	view.profile = _profile
	view.show_heroes = heroes
	view.class_id = _hero_class
	view.tree_focus = _tree_focus
	view.tree_filter = _tree_filter
	view.tree_pan = _tree_pan
	view.tree_zoom = _tree_zoom
	view._tier = _heroes_tier
	view._query = _heroes_query
	view.closed.connect(func() -> void:
		_close_metaprogression(view)
		_render_shop()
	, CONNECT_ONE_SHOT)
	view.settings_requested.connect(func() -> void:
		_close_metaprogression(view)
		_settings_return = _open_metaprogression.bind(heroes, true)
		_open_settings(false)
	, CONNECT_ONE_SHOT)
	_interface_layer.add_child(view)
	if focus_settings:
		view.settings_button.grab_focus()


func _close_metaprogression(view: MetaView) -> void:
	_hero_class = view.class_id
	_tree_focus = view.tree_focus
	_tree_filter = view.tree_filter
	if view.show_heroes:
		_heroes_tier = view._tier
		_heroes_query = view._query
	else:
		_tree_pan = view._canvas.pan
		_tree_zoom = view._canvas.zoom
	view.hide()
	view.queue_free()


func _open_lab() -> void:
	_profile.in_combat = true
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _profile.mastery
	_home.hide()
	lab.closed.connect(func() -> void:
		lab.queue_free()
		_profile.in_combat = false
		_home.show()
		_home.focus_action(_shop_focus)
	, CONNECT_ONE_SHOT)
	_flow_host.add_child(lab)


func _select(index: int) -> void:
	_selected = index


func _purchase_offer(index: int) -> void:
	_selected = index
	_buy()


func _buy() -> void:
	var previous := _selected
	var purchased := _profile.buy(_selected)
	_selected = -1
	_render_shop()
	if purchased:
		_home.confirm_purchase(previous)
		_home.focus_after_purchase(maxi(0, previous))


func _prepare_team() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not _profile.prepare(rng.randi()):
		_render_shop()
		return
	_prepared_relics = _diagnostic_relics.duplicate() if _relic_override else _profile.prepared_relics()
	_arena = ARENA.instantiate()
	_journey = prepare(_arena, 5 if _near_demon_lord else (3 if _near_greater else 1))
	_journey.use_lesser_bosses = true
	_journey.use_boss_chests = true
	_journey.use_demon_lord = true
	_flow_host.add_child(_arena)
	_arena.get_node("CombatFeedback/RunProgress").hide()
	_layout_diagnostics()
	_home.hide()
	_screen.present(_profile.team(), _prepared_relics, 4 if _relic_override else _profile.relic_capacity())

func _layout_diagnostics() -> void:
	var speed := _arena.get_node("CombatFeedback/RunSpeed") as HBoxContainer
	speed.theme = HUD_THEME
	speed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	speed.offset_left = -141
	speed.offset_right = -16
	speed.offset_top = -61
	speed.offset_bottom = -31
	speed.add_theme_constant_override(&"separation", 4)
	for child in speed.get_children():
		var button := child as Button
		button.theme_type_variation = &"HUDButton"
		button.custom_minimum_size = Vector2(36, 28)
	var fps := _arena.get_node("FPSOverlay/Label") as Label
	fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fps.offset_left = -84
	fps.offset_right = -16
	fps.offset_top = -28
	fps.offset_bottom = -11
	fps.add_theme_font_size_override(&"font_size", 12)
	fps.add_theme_constant_override(&"outline_size", 3)


func _battle() -> void:
	if not is_instance_valid(_arena) or _arena.combat.running:
		return
	if not _profile.configure_arena(_arena):
		_screen.show_invalid_team()
		return
	_screen.hide()
	_terminal_cycle = _profile.cycle
	_bestiary_before = _profile.bestiary.snapshot()
	_settled = false
	_terminal_attempted = false
	_seen_awakenings = 0
	_awakening_until = 0.0
	_shown_relic = &""
	_relic_notice_until = 0.0
	_arena.combat.enable_hero_progression(_profile.awakened_classes)
	_arena.combat.soul_choices = SoulChoices.new(_profile.mastery, _arena.combat.spawn_seed,
		HeroProgression.BALANCE.soul_bar_initial, _soul_bar_increment, _prepared_relics, _profile.prepared_monster_masteries())
	if OS.is_debug_build():
		var diagnostics := preload("res://scripts/ui/progression_diagnostics.gd").new()
		diagnostics.attach(_arena.combat)
		_arena.add_child(diagnostics)
	_profile.bind_relic_chests(_arena.combat)
	_phoenix_until = -1.0
	_arena.combat.phoenix_saved.connect(_show_phoenix)
	_arena.combat.enable_world_events = true
	_terminal_result = null
	_encounter_name = ""
	_arena.combat.run_finished.connect(_remember_terminal, CONNECT_ONE_SHOT)
	_arena.combat.start(_run_context)
	_arena.combat.unit_added.connect(_profile.track_run_recruit)
	_journey.begin()
	if _near_greater or _near_demon_lord:
		_journey.horde_seconds = _journey.current_depth().horde_seconds - 5.0
	_hud_phase = -1
	_mount_encounter()
	_attach_journey_hud(_arena, true)
	var soul_overlay := SoulChoiceOverlay.new()
	soul_overlay.combat = _arena.combat
	soul_overlay.show_legacy_meter = false
	soul_overlay.toggle_pause = _toggle_pause
	soul_overlay.settings_open = func() -> bool: return _settings.visible
	_arena.add_child(soul_overlay)


func _mount_encounter() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_arena.add_child(layer)
	_encounter = ENCOUNTER_SCENE.instantiate() as ArenaEncounterView
	_results = RESULTS_SCENE.instantiate() as RunResultsView
	layer.add_child(_encounter)
	layer.add_child(_results)
	_pause_view = PAUSE_SCENE.instantiate() as ArenaPause
	layer.add_child(_pause_view)
	_abandon = _pause_view.abandon
	_pause_settings = _pause_view.settings
	_pause_view.resume.pressed.connect(_toggle_pause)
	_abandon.pressed.connect(_abandon_journey)
	_pause_settings.pressed.connect(_open_settings.bind(true))
	_encounter.claim_requested.connect(_proceed)
	_results.action_requested.connect(_proceed)
	_arena.combat.unit_added.connect(_remember_boss)
	_arena.combat.enemy_died.connect(_announce_boss_defeat)


func _remember_boss(unit: CombatUnit) -> void:
	if unit is CombatBoss and _journey.state == CombatJourney.State.BOSS:
		_encounter_name = _boss_caption()


func _announce_boss_defeat(id: int, _species: StringName, kind: EnemySpecies.Kind,
		_context: ArenaCombat.Context) -> void:
	if kind == EnemySpecies.Kind.BOSS and id == _journey.boss_id and not _journey.is_final_encounter():
		_encounter.announce(&"ARENA_BOSS_FALLEN", _encounter_name)


func _remember_terminal(result: RunResult) -> void:
	_terminal_result = result


func _show_phoenix(hero: CombatHero) -> void:
	_phoenix_until = _arena.combat.elapsed_seconds + 2.0
	var cue := HeroSkill.new()
	cue.color = Color("#ffc170")
	var point := hero.hit_point.global_position
	_arena.combat.visuals.add_effect(&"phoenix", cue, point, point, 23.0)


func _refresh() -> void:
	if _journey.state == CombatJourney.State.ENDED and is_instance_valid(_results) and _results.visible:
		if _results.confirmed != _settled:
			_show_terminal_results()
		return
	super()
	if _arena.tower.showing_destruction():
		return
	var choices := _arena.combat.soul_choices
	var chest_tier := choices.chest_tier(_journey)
	var phase_changed := _hud_phase != _journey.state
	_hud_phase = _journey.state
	_encounter.present_chest(chest_tier, choices.chest_relic, _encounter_name)
	if phase_changed and _journey.state == CombatJourney.State.BOSS:
		_encounter.announce(&"ARENA_BOSS_ENCOUNTER", _boss_caption())
	if _journey.state == CombatJourney.State.ENDED:
		# A tentativa automática é única. Um novo salvamento exige o botão de retry.
		if not _terminal_attempted:
			_terminal_attempted = true
			_settled = _finish_profile()
		_show_terminal_results()
		return
	if chest_tier > 0:
		_continue.hide()
		_run_hud.show_context(false)
		return

	var show_context := _continue.visible
	if not show_context:
		_status.text = ""
	var progress := _arena.combat.hero_progression
	var clock := _arena.combat.elapsed_seconds
	if clock < _phoenix_until:
		_status.text += "\n" + tr("P113_PHOENIX")
	if progress.awakenings.size() > _seen_awakenings:
		_seen_awakenings = progress.awakenings.size()
		_awakening_until = clock + 3.0
	if not progress.awakenings.is_empty() and clock < _awakening_until:
		var names := PackedStringArray()
		for id in progress.awakenings:
			names.append(tr(HeroConfig.name_key(id)))
		_status.text += "\n" + tr("P06_NEW_AWAKENINGS") % ", ".join(names)
	var paused_menu := _journey.paused and not _journey.choice_blocked and not _settings.visible
	_pause_view.present(paused_menu)
	if _settings.visible or paused_menu:
		_pause.hide()
	if choices.confirmed_relic != _shown_relic:
		_shown_relic = choices.confirmed_relic
		_relic_notice_until = clock + 3.0
	if not _shown_relic.is_empty() and clock < _relic_notice_until:
		_status.text += "\n" + tr("P113_PENDING") % RelicCatalog.localized(_shown_relic, "name")
	_status.text = _status.text.strip_edges()
	_run_hud.show_context(not _settings.visible and not paused_menu and (show_context or not _status.text.is_empty()))


func _show_terminal_results() -> void:
	if _terminal_result == null:
		return
	_encounter.hide()
	_run_hud.hide()
	(_arena.get_node("FPSOverlay/Label") as Label).hide()
	_results.present(_journey, _terminal_result, _arena.combat.soul_choices, _profile, _bestiary_before, _settled)


func _proceed() -> void:
	if not is_instance_valid(_arena) or _arena.tower.showing_destruction():
		return
	if _journey.state == CombatJourney.State.ENDED:
		if not _results.visible:
			return
		if _settled:
			_return_to_shop()
		else:
			_settled = _finish_profile()
			_show_terminal_results()
	elif _journey.state == CombatJourney.State.REWARD and _journey.has_boss_chest():
		_arena.combat.soul_choices.claim_boss_chest(_arena.combat)
		_refresh()
	else:
		super()


func _finish_profile() -> bool:
	var combat := _arena.combat
	return _profile.finish(_terminal_cycle, _journey, combat.soul_choices, combat.hero_progression,
		combat.progress.species_kill_snapshot())


func _abandon_journey() -> void:
	if _journey.paused and not _journey.choice_blocked and _journey.state != CombatJourney.State.ENDED:
		_return_to_shop()


func _toggle_pause() -> void:
	super()
	if not _journey.paused and _pause.visible:
		_pause.grab_focus()


func _return_to_shop() -> void:
	_profile.leave_run()
	if is_instance_valid(_arena):
		_flow_host.remove_child(_arena)
		_arena.queue_free()
		_arena = null
	_abandon = null
	_pause_view = null
	_pause_settings = null
	_encounter = null
	_results = null
	_terminal_result = null
	paused = false
	_selected = -1
	_render_shop()
