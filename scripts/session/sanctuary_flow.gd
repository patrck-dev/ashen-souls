extends "res://scripts/ui/journey_presentation.gd"

const HUD_THEME := preload("res://data/ui/sanctuary_home_theme.tres")
const TAB_HEADER_HEIGHT := 88
const TAB_CONTENT_GAP := 32
const TAB_CONTENT_TOP_MARGIN := TAB_HEADER_HEIGHT + TAB_CONTENT_GAP

var _profile := SoulContractProfile.new()
var _arena: AshenArena
var _screen: ArenaPreparation
var _home
const LOBBY_PATHS: Array[String] = [
	"res://scenes/ui/sanctuary_home.tscn",
	"res://scenes/ui/metaprogression_view.tscn",
	"res://scripts/ui/mastery_radial_view.gd",
	"res://scenes/ui/relic_loadout_view.tscn",
	"res://scenes/ui/bestiary_view.tscn",
	"res://scenes/ui/arena_preparation.tscn",
]
const SETTINGS_SCENE := preload("res://scenes/ui/settings_screen.tscn")
var _settings: Control
var _pause_settings: Button
var _pause_view: ArenaPause
var _selected := -1
var _settings_return := Callable()
const RelicCatalog := SoulContractProfile.Relics.Catalog
var _relic_selection: StringName
var _bestiary_before: Dictionary
var _bestiary_bosses := false
var _bestiary_selection: StringName
var _heroes_tier := 0
var _heroes_query := ""
var _shop_focus: StringName
var _near_greater := false
var _near_demon_lord := false
var _phoenix_until := -1.0
var _interface_layer: CanvasLayer
var _tab_header: PanelContainer
var _tab_title: Label
var _tab_buttons: Dictionary = {}
var _tab_wallet: HBoxContainer
var _tab_view: Control
var _tabs: Dictionary[StringName, Control] = {}
var _tab_id: StringName = &"P094_ROOT"
var _tab_transition: Tween
var _tab_switching := false
var _hero_class: StringName = &"knight"
var _terminal_cycle := 0
var _settled := false
var _terminal_attempted := false
var _abandon: Button
var _seen_awakenings := 0
var _awakening_until := 0.0
var _shown_relic: StringName
var _relic_notice_until := 0.0
var _encounter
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


func _mount_sanctuary(host: Node, resources: Array[Resource] = []) -> void:
	_flow_host = host
	if resources.is_empty():
		resources = []
		for path in LOBBY_PATHS:
			resources.append(load(path))
	var layer := CanvasLayer.new()
	_interface_layer = layer
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_flow_host.add_child(layer)
	_screen = (resources[5] as PackedScene).instantiate() as ArenaPreparation
	_set_tab_active(_screen, false)
	layer.add_child(_screen)
	_screen.confirmed.connect(_battle)
	_screen.returned.connect(_return_to_shop)
	_home = (resources[0] as PackedScene).instantiate()
	_set_tab_active(_home, false)
	_home.get_node("Backdrop").set("reveal_duration", 0.0)
	layer.add_child(_home)
	var actions: Dictionary[StringName, Callable] = {
		&"P092_TREE": _switch_tab.bind(&"P092_TREE"), &"P06_HEROES": _switch_tab.bind(&"P06_HEROES"),
		&"P112_RELIC_TAB": _switch_tab.bind(&"P112_RELIC_TAB"), &"P12_BESTIARY": _switch_tab.bind(&"P12_BESTIARY"),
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
	_home.reroll_requested.connect(_reroll)
	_mount_settings(host)
	_build_tab_header()
	_tabs[&"P094_ROOT"] = _home
	var meta := resources[1] as PackedScene
	_build_meta(meta, false, resources[2] as Script)
	_build_meta(meta, true)
	_build_relics(resources[3] as PackedScene)
	_build_bestiary(resources[4] as PackedScene)
	_interface_layer.move_child(_tab_header, _interface_layer.get_child_count() - 1)
	_render_shop()



func _build_tab_header() -> void:
	var original := _home.get_node("Margins/Frame/Page/Header") as HBoxContainer
	_tab_header = PanelContainer.new()
	_tab_header.theme = HUD_THEME
	# UI text must not inherit the global nearest-neighbor pixel-art filter.
	_tab_header.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tab_header.theme_type_variation = &"Surface"
	_tab_header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tab_header.offset_left = 0
	_tab_header.offset_right = 0
	_tab_header.offset_top = 0
	_tab_header.offset_bottom = TAB_HEADER_HEIGHT
	_interface_layer.add_child(_tab_header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_tab_header.add_child(row)
	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	row.add_child(tabs)
	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	_tab_title = Label.new()
	_tab_title.theme_type_variation = &"SectionTitle"
	_tab_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_tab_title)
	for id: StringName in [&"P094_ROOT", &"P092_TREE", &"P06_HEROES", &"P112_RELIC_TAB", &"P12_BESTIARY"]:
		var button := Button.new()
		button.text = &"SANCTUARY_TAB_MASTERY" if id == &"P092_TREE" else id
		button.theme_type_variation = &"NavButton"
		button.toggle_mode = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_switch_tab.bind(id))
		tabs.add_child(button)
		_tab_buttons[id] = button
	var lab := Button.new()
	lab.text = &"P092_LAB"
	lab.theme_type_variation = &"HUDButton"
	lab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lab.pressed.connect(func() -> void:
		if _tab_switching:
			return
		_switch_tab(&"P094_ROOT", false)
		_open_lab()
	)
	tabs.add_child(lab)
	_tab_wallet = original.get_node("Wallet").duplicate(0) as HBoxContainer
	right.add_child(_tab_wallet)
	var settings := Button.new()
	settings.theme_type_variation = &"HUDButton"
	settings.icon = _home.actions[&"UI_SETTINGS"].icon
	settings.custom_minimum_size = Vector2(42, 42)
	settings.tooltip_text = &"UI_SETTINGS"
	settings.accessibility_name = &"UI_SETTINGS"
	settings.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	settings.pressed.connect(_tab_settings)
	right.add_child(settings)
	original.hide()
	_home.get_node("Margins/Frame/Page/HeaderRule").hide()
	_home.get_node("Margins").add_theme_constant_override("margin_top", TAB_CONTENT_TOP_MARGIN)


func _update_tab_wallet() -> void:
	if not is_instance_valid(_tab_header) or not _tab_header.visible:
		return
	(_tab_wallet.get_node("Ashes/Stack/AshesValue") as Label).text = str(_profile.ashes)
	(_tab_wallet.get_node("Souls/Stack/SoulsValue") as Label).text = str(_profile.hero_souls)


func _update_tab_header() -> void:
	_tab_title.text = &"SANCTUARY_TITLE_MASTERY" if _tab_id == &"P092_TREE" else _tab_id
	for id in _tab_buttons:
		var button: Button = _tab_buttons[id]
		button.set_pressed_no_signal(id == _tab_id)
		button.modulate = Color("#f4d18b") if id == _tab_id else Color.WHITE
	_update_tab_wallet()


func _tab_settings() -> void:
	if not _tab_switching:
		_open_settings(false)


func _switch_tab(id: StringName, animate := true) -> void:
	if _tab_switching or id == _tab_id:
		return
	var old := _tab_view
	var incoming := _tabs[id]
	_tab_id = id
	_tab_view = incoming
	_interface_layer.move_child(incoming, _interface_layer.get_child_count() - 1)
	_interface_layer.move_child(_tab_header, _interface_layer.get_child_count() - 1)
	_update_tab_header()
	_set_tab_active(old, false)
	if not animate:
		_set_tab_active(incoming, true)
		return
	_tab_switching = true
	# Keep the outgoing artwork behind the fade while both tabs ignore input.
	old.show()
	incoming.modulate.a = 0.0
	incoming.show()
	_tab_transition = incoming.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tab_transition.tween_property(incoming, "modulate:a", 1.0, 0.24)
	_tab_transition.finished.connect(func() -> void:
		old.hide()
		_set_tab_active(incoming, true)
		_tab_transition = null
		_tab_switching = false
	)


func _set_tab_active(view: Control, active: bool) -> void:
	view.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	view.visible = active


func _present_tab(id: StringName, view: Control) -> void:
	_tabs[id] = view
	_set_tab_active(view, false)
	view.get_node("Backdrop").set("reveal_duration", 0.0)
	view.connect(&"closed", _tab_settings)
	_interface_layer.add_child(view)
	view.get_node("Margins/Page/Header").hide()
	view.get_node("Margins/Page/HeaderRule").hide()
	view.get_node("Margins/Page/Footer").hide()
	view.get_node("Margins/Page/FooterRule").hide()
	view.get_node("Margins").add_theme_constant_override("margin_top", TAB_CONTENT_TOP_MARGIN)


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
	_set_tab_active(_screen, false)
	_tab_id = &"P094_ROOT"
	_tab_view = _home
	_set_tab_active(_home, true)
	_tab_header.show()
	_refresh_home()
	_home.focus_action(_shop_focus)


func _refresh_home(animate_recruit := false, contract_tier := -1) -> void:
	_home.refresh(_profile, _selected, animate_recruit, contract_tier)
	_update_tab_header()


func _open_settings(from_pause: bool) -> void:
	if not from_pause and is_instance_valid(_tab_view):
		var locale := TranslationServer.get_locale()
		_set_tab_active(_tab_view, false)
		_tab_header.hide()
		_settings_return = func() -> void:
			if locale != TranslationServer.get_locale():
				_refresh_home()
				for id in _tabs:
					if _tabs[id].has_method(&"refresh_locale"):
						_tabs[id].call(&"refresh_locale")
			_set_tab_active(_tab_view, true)
			_tab_header.show()
			_update_tab_header()
	_settings.open(from_pause)
	if from_pause and is_instance_valid(_pause_view):
		_pause_view.present(false)


func _close_settings() -> void:
	if _settings_return.is_valid():
		var reopen := _settings_return
		_settings_return = Callable()
		reopen.call()
	elif is_instance_valid(_arena) and _arena.combat.running:
		_refresh()
		if is_instance_valid(_pause_settings):
			_pause_settings.grab_focus()


func _build_bestiary(scene: PackedScene) -> void:
	var view = scene.instantiate()
	view.book = _profile.bestiary
	if _settled:
		view.prior_book = _bestiary_before
	view._bosses = _bestiary_bosses
	view.selected_id = _bestiary_selection
	_present_tab(&"P12_BESTIARY", view)


func _build_relics(scene: PackedScene) -> void:
	var view = scene.instantiate()
	view.profile = _profile
	view.selected = _relic_selection
	var receipt: Dictionary = _profile.snapshot().relics.receipt
	if receipt.get("cycle", 0) == _profile.cycle - 1:
		view.recent_id = receipt.get("id", &"")
	_present_tab(&"P112_RELIC_TAB", view)
	view.equipment_changed.connect(func() -> void: _home.refresh_relics(_profile))


func _build_meta(scene: PackedScene, heroes: bool, radial: Script = null) -> void:
	var view = scene.instantiate()
	if radial != null:
		view.set_script(radial)
	view.profile = _profile
	view.show_heroes = heroes
	view.class_id = _hero_class
	view._tier = _heroes_tier
	view._query = _heroes_query
	_present_tab(&"P06_HEROES" if heroes else &"P092_TREE", view)
	if heroes:
		view.progress_changed.connect(_update_tab_wallet)
	else:
		view.progress_changed.connect(_refresh_after_mastery)


func _refresh_after_mastery() -> void:
	_refresh_home()
	_tabs[&"P06_HEROES"].call(&"_update_details")
	_tabs[&"P112_RELIC_TAB"].call(&"_refresh")


func _unmount_lobby() -> void:
	var heroes = _tabs[&"P06_HEROES"]
	_hero_class = heroes.class_id
	_heroes_tier = heroes._tier
	_heroes_query = heroes._query
	var relics = _tabs[&"P112_RELIC_TAB"]
	_relic_selection = relics.selected
	var bestiary = _tabs[&"P12_BESTIARY"]
	_bestiary_bosses = bestiary._bosses
	_bestiary_selection = bestiary.selected_id
	_settings_return = Callable()
	_tabs.clear()
	_tab_buttons.clear()
	_tab_view = null
	_tab_header = null
	_tab_title = null
	_tab_wallet = null
	_home = null
	_screen = null
	_interface_layer.get_parent().remove_child(_interface_layer)
	_interface_layer.queue_free()
	_interface_layer = null
	(load("res://scripts/ui/mastery_visual_style.gd") as Script).call(&"clear_cache")
	(load("res://scripts/ui/hero_silhouette.gd") as Script).call(&"clear_cache")


func _open_lab() -> void:
	if is_instance_valid(_tab_header):
		_tab_header.hide()
	_profile.in_combat = true
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _profile.mastery
	_set_tab_active(_home, false)
	lab.closed.connect(func() -> void:
		lab.queue_free()
		_profile.in_combat = false
		_set_tab_active(_home, true)
		if is_instance_valid(_tab_header):
			_tab_header.show()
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
	_refresh_home(purchased, _profile.shop.offer(previous).type if purchased else -1)
	if purchased:
		_tabs[&"P06_HEROES"].call(&"refresh_locale")
		_home.confirm_purchase(previous)
		_home.focus_after_purchase(maxi(0, previous))


func _reroll() -> void:
	_profile.reroll()
	_refresh_home()


func _prepare_team() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not _profile.prepare(rng.randi()):
		_render_shop()
		return
	_prepared_relics = _diagnostic_relics.duplicate() if _relic_override else _profile.prepared_relics()
	_arena = (load(ARENA_PATH) as PackedScene).instantiate()
	_journey = prepare(_arena, 5 if _near_demon_lord else (3 if _near_greater else 1))
	_journey.use_lesser_bosses = true
	_journey.use_boss_chests = true
	_journey.use_demon_lord = true
	_flow_host.add_child(_arena)
	_arena.get_node("CombatFeedback/RunProgress").hide()
	_layout_diagnostics()
	_set_tab_active(_home, false)
	if is_instance_valid(_tab_header):
		_tab_header.hide()
	_battle()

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
		push_warning("Arena configuration rejected; returning to Sanctuary.")
		_return_to_shop()
		return
	_unmount_lobby()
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
	_encounter = (load("res://scenes/ui/arena_encounter_view.tscn") as PackedScene).instantiate()
	_results = (load("res://scenes/ui/run_results_view.tscn") as PackedScene).instantiate() as RunResultsView
	layer.add_child(_encounter)
	layer.add_child(_results)
	_pause_view = (load("res://scenes/ui/arena_pause.tscn") as PackedScene).instantiate() as ArenaPause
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
	var lobby_was_mounted := is_instance_valid(_interface_layer)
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
	_hud_arena = null
	_hud = null
	_run_hud = null
	_status = null
	_continue = null
	_pause = null
	_boss_hp = null
	_journey = null
	_prepared_relics = []
	paused = false
	_selected = -1
	if lobby_was_mounted:
		_tabs[&"P12_BESTIARY"].call(&"refresh_book", _profile.bestiary)
		_tabs[&"P112_RELIC_TAB"].call(&"_refresh")
		_render_shop()
	else:
		_rebuild_lobby.call_deferred()


func _rebuild_lobby() -> void:
	_mount_sanctuary(_flow_host)
