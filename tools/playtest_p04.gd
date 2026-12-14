extends "res://tools/playtest_p03_1.gd"

const SANCTUARY_THEME := preload("res://data/ui/sanctuary_theme.tres")
const TIER_LABELS: Array[StringName] = [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]

var _profile := SoulContractProfile.new()
var _arena: AshenArena
var _screen: ScrollContainer
var _shop_background: ColorRect
const SETTINGS_SCENE := preload("res://scenes/ui/settings_screen.tscn")
var _settings: Control
var _pause_settings: Button
var _body: VBoxContainer
var _selected := -1
const MetaView := preload("res://scripts/ui/metaprogression_view.gd")
const RelicView := preload("res://scripts/ui/relic_loadout_view.gd")
const RelicCatalog := SoulContractProfile.Relics.Catalog
var _relic_selection: StringName
const BestiaryView := preload("res://scripts/ui/bestiary_view.gd")
var _bestiary_before: Dictionary
var _bestiary_bosses := false
var _bestiary_filter := 0
var _bestiary_selection: StringName
var _heroes_tier := 0
var _heroes_query := ""
var _tree_pan := Vector2.ZERO
var _tree_zoom := 1.0
var _shop_focus := "P092_TREE"
var _near_greater := false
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
var _chest_details: Label
var _battle_stats: Label
var _tower_max_hp := 0.0
var _hud_phase := -1
var _relic_override := false
var _diagnostic_relics: Array[StringName] = []
var _prepared_relics: Array[StringName] = []


func _open_slice() -> void:
	var fixture := "default"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--locale="):
			root.get_node("SettingsManager").preview_locale(argument.trim_prefix("--locale="))
		elif argument == "--stock-fixture":
			fixture = "stock"
		elif argument == "--hero-mastery-fixture":
			fixture = "hero-souls"
		elif argument == "--bestiary-fixture":
			fixture = "bestiary"
		elif argument == "--relic-fixture":
			fixture = "relic-playtest"
			_near_greater = true
		elif argument == "--migration-fixture":
			fixture = "migration"
		elif argument.begins_with("--relics="):
			_relic_override = true
			_diagnostic_relics.assign(Array(argument.trim_prefix("--relics=").split(",", false)))
	if not SoulContractProfile.Relics.valid_ids(_diagnostic_relics, 4):
		push_error(tr("P112_RELIC_INVALID"))
		quit(1)
		return
	if not _profile.open(fixture):
		push_error(tr(_profile.notice if not _profile.notice.is_empty() else "P04_INVALID_PROFILE"))
		quit(1)
		return
	if fixture == "migration" and _profile.migration.is_empty():
		push_error(tr("P094_MIGRATION_REQUIRED"))
		quit(1)
		return
	var layer := CanvasLayer.new()
	_interface_layer = layer
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(layer)
	_shop_background = ColorRect.new()
	_shop_background.color = SANCTUARY_THEME.get_color(&"background_color", &"Label")
	_shop_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shop_background)
	_shop_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen = ScrollContainer.new()
	_screen.visibility_changed.connect(func() -> void:
		_shop_background.visible = _screen.visible and not is_instance_valid(_arena)
	)
	_screen.theme = SANCTUARY_THEME
	_screen.theme_type_variation = &"ScreenPanel"
	_screen.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_screen.follow_focus = true
	layer.add_child(_screen)
	_screen.anchor_bottom = 1.0
	_screen.offset_left = 24.0
	_screen.offset_top = 24.0
	_screen.offset_right = 634.0
	_screen.offset_bottom = -24.0
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 8)
	_screen.add_child(_body)
	print("P04 ", ProjectSettings.globalize_path(SoulContractProfile.DIRECTORY.path_join(fixture).path_join("profile.json")))
	var settings_layer := CanvasLayer.new()
	settings_layer.layer = 12
	root.add_child(settings_layer)
	_settings = SETTINGS_SCENE.instantiate()
	_settings.theme = SANCTUARY_THEME
	settings_layer.add_child(_settings)
	_settings.closed.connect(_close_settings)
	_render_shop()


func _render_shop() -> void:
	_clear_view()
	_screen.show()
	_shop_background.show()
	var heading := _label(tr("P094_ROOT"))
	heading.theme_type_variation = &"Heading"
	heading.add_theme_font_size_override(&"font_size", 28)
	_label(tr("P092_COINS").format({"coins": _profile.shop.coins, "capacity": _profile.shop.max_coins}))
	_label(tr("P05_BALANCE").format({"amount": _profile.ashes}))
	_label(tr("P084_SOUL_BALANCE").format({"amount": _profile.hero_souls}))
	_button("P092_TREE", _open_metaprogression.bind(false))
	_button("P092_LAB", _open_lab)
	_button("P06_HEROES", _open_metaprogression.bind(true))
	_button("P112_RELIC_TAB", _open_relics)
	_button("P12_BESTIARY", _open_bestiary)
	_button("UI_SETTINGS", _open_settings.bind(false))
	_show_loadout(_profile.equipped_relics())
	_label(tr("P04_SHOP")).theme_type_variation = &"Heading"
	_render_offers()
	for child in _body.get_children():
		if child is Button and child.get_meta(&"shop_action", "") == _shop_focus and not child.disabled:
			child.grab_focus()
			break
	_show_notice()


func _open_settings(from_pause: bool) -> void:
	if not from_pause:
		_screen.hide()
	_settings.open(from_pause)


func _close_settings() -> void:
	if is_instance_valid(_arena) and _arena.combat.running:
		_refresh()
		if is_instance_valid(_pause_settings):
			_pause_settings.grab_focus()
	else:
		_render_shop()


func _open_bestiary() -> void:
	_screen.hide()
	var view := BestiaryView.new()
	view.theme = SANCTUARY_THEME
	view.book = _profile.bestiary
	view._bosses = _bestiary_bosses
	view.filter_index = _bestiary_filter
	view.selected_id = _bestiary_selection
	view.closed.connect(func() -> void:
		_bestiary_bosses = view._bosses
		_bestiary_filter = view.filter_index
		_bestiary_selection = view.selected_id
		view.hide()
		view.queue_free()
		_render_shop()
	, CONNECT_ONE_SHOT)
	_interface_layer.add_child(view)


func _open_relics() -> void:
	_screen.hide()
	var view := RelicView.new()
	view.profile = _profile
	view.theme = SANCTUARY_THEME
	view.selected = _relic_selection
	view.closed.connect(func() -> void:
		_relic_selection = view.selected
		view.hide()
		view.queue_free()
		_render_shop()
	, CONNECT_ONE_SHOT)
	_interface_layer.add_child(view)


func _show_loadout(ids: Array[StringName], diagnostic_override := false) -> void:
	var names := PackedStringArray()
	for id in ids:
		names.append(RelicCatalog.localized(id, "name"))
	var capacity := 4 if diagnostic_override else _profile.relic_capacity()
	var loadout := _label(tr("P113_LOADOUT").format({"count": ids.size(), "capacity": capacity}))
	if not names.is_empty():
		loadout.text += "\n" + ", ".join(names)
	loadout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _open_metaprogression(heroes: bool) -> void:
	_screen.hide()
	var view := MetaView.new()
	view.profile = _profile
	view.show_heroes = heroes
	view.class_id = _hero_class
	view.tree_focus = _tree_focus
	view.tree_filter = _tree_filter
	view.tree_pan = _tree_pan
	view.tree_zoom = _tree_zoom
	view._tier = _heroes_tier
	view._query = _heroes_query
	view.theme = SANCTUARY_THEME
	view.closed.connect(func() -> void:
		_hero_class = view.class_id
		_tree_focus = view.tree_focus
		_tree_filter = view.tree_filter
		if heroes:
			_heroes_tier = view._tier
			_heroes_query = view._query
		else:
			_tree_pan = view._canvas.pan
			_tree_zoom = view._canvas.zoom
		view.hide()
		view.queue_free()
		_render_shop()
	, CONNECT_ONE_SHOT)
	_interface_layer.add_child(view)


func _render_offers() -> void:
	var stock := _profile.shop
	var offers := GridContainer.new()
	offers.columns = 5
	_body.add_child(offers)
	for index in stock.offer_count():
		var definition := stock.offer(index)
		var state := stock.state(index)
		var slot := _slot(offers, definition.texture, tr(TIER_LABELS[definition.type]))
		slot.toggle_mode = true
		slot.disabled = state != ShopStock.OfferState.AVAILABLE
		slot.caption.text = str(definition.price)
		slot.price_icon.visible = not slot.disabled
		slot.tooltip_text = tr("P04_TIER_INFO") % [int(definition.type) + 1, definition.price]
		match state:
			ShopStock.OfferState.RESERVED: slot.caption.text = tr("P04_RESERVED")
			ShopStock.OfferState.UNAFFORDABLE: slot.caption.text = tr("P04_NO_COINS")
			ShopStock.OfferState.LOCKED: slot.caption.text = tr("P04_LOCKED")
		slot.button_pressed = _selected == index
		slot.pressed.connect(_select.bind(index))
	var selected_label := tr(TIER_LABELS[stock.offer(_selected).type]) \
		if stock.state(_selected) == ShopStock.OfferState.AVAILABLE else ""
	_button(tr("P04_BUY_SELECTED") % selected_label if not selected_label.is_empty() else "P04_BUY",
		_buy, selected_label.is_empty())
	_label(tr("P04_RESERVATIONS").format({"count": stock.reservation_count()}))
	var reserved := GridContainer.new()
	reserved.columns = 5
	_body.add_child(reserved)
	for contract in stock.reservations():
		var slot := _slot(reserved, contract.texture, tr(TIER_LABELS[contract.type]))
		slot.disabled = true
	_button("P04_PREPARE", _prepare_team, stock.reservation_count() == 0).theme_type_variation = &"PrimaryButton"


func _open_lab() -> void:
	_profile.in_combat = true
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _profile.mastery
	_screen.hide()
	lab.closed.connect(func() -> void:
		lab.queue_free()
		_profile.in_combat = false
		_screen.show()
	, CONNECT_ONE_SHOT)
	root.add_child(lab)


func _select(index: int) -> void:
	_selected = index
	_render_shop()


func _buy() -> void:
	if _profile.buy(_selected):
		_selected = -1
	_render_shop()


func _prepare_team() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not _profile.prepare(rng.randi()):
		_render_shop()
		return
	_prepared_relics = _diagnostic_relics.duplicate() if _relic_override else _profile.prepared_relics()
	_arena = ARENA.instantiate()
	_journey = prepare(_arena, 3 if _near_greater else 1)
	_journey.use_lesser_bosses = true
	_journey.use_boss_chests = true
	root.add_child(_arena)
	_arena.get_node("CombatFeedback/RunProgress").hide()
	_layout_diagnostics()
	_shop_background.hide()
	_clear_view()
	var title := _label(tr("P04_TEAM"))
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", 28)
	var note := _label(tr("P132_PREPARED"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_show_loadout(_prepared_relics, _relic_override)
	var lineup := GridContainer.new()
	lineup.columns = 5
	_body.add_child(lineup)
	for setup in _profile.team():
		var slot := _slot(lineup, setup.hero_class.texture, tr(HeroConfig.name_key(setup.hero_class.id)))
		slot.caption.text = "T%d · %s HP" % [setup.hero_class.tier, str(setup.max_hp)]
		slot.disabled = true
	var fight := _button("P04_FIGHT", _battle)
	fight.theme_type_variation = &"PrimaryButton"
	_button("P04_BACK", _return_to_shop)
	fight.grab_focus()


func _layout_diagnostics() -> void:
	var speed := _arena.get_node("CombatFeedback/RunSpeed") as HBoxContainer
	speed.theme = SANCTUARY_THEME
	speed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	speed.offset_left = -216
	speed.offset_right = -16
	speed.offset_top = -84
	speed.offset_bottom = -44
	var fps := _arena.get_node("FPSOverlay/Label") as Label
	fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fps.offset_left = -112
	fps.offset_right = -16
	fps.offset_top = -40
	fps.offset_bottom = -16


func _battle() -> void:
	if not is_instance_valid(_arena) or _arena.combat.running:
		return
	if not _profile.configure_arena(_arena):
		_label(tr("P04_INVALID_TEAM"))
		return
	_screen.hide()
	_terminal_cycle = _profile.cycle
	_bestiary_before = _profile.bestiary.snapshot()
	_settled = false
	_terminal_attempted = false
	_seen_awakenings = 0
	_awakening_until = 0.0
	_arena.combat.enable_hero_progression(_profile.awakened_classes)
	_arena.combat.soul_choices = SoulChoices.new(_profile.mastery, _arena.combat.spawn_seed, 10, 10, _prepared_relics,
		_profile.prepared_monster_masteries())
	_profile.bind_relic_chests(_arena.combat)
	_phoenix_until = -1.0
	_arena.combat.phoenix_saved.connect(_show_phoenix)
	_arena.combat.enable_world_events = true
	_arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	_tower_max_hp = _arena.tower.health.maximum
	_arena.combat.unit_added.connect(_profile.track_run_recruit)
	_journey.begin()
	if _near_greater:
		_journey.horde_seconds = _journey.current_depth().horde_seconds - 5.0
	_hud_phase = -1
	_attach_journey_hud(_arena)
	_battle_stats = Label.new()
	_battle_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.add_child(_battle_stats)
	_hud.move_child(_battle_stats, 1)
	_chest_details = Label.new()
	_chest_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chest_details.hide()
	_hud.add_child(_chest_details)
	_hud.move_child(_chest_details, _continue.get_index())
	_continue.expand_icon = true
	_continue.add_theme_constant_override(&"icon_max_width", 28)
	_abandon = Button.new()
	_abandon.text = tr("P05_ABANDON")
	_abandon.pressed.connect(_abandon_journey)
	_hud.add_child(_abandon)
	_abandon.hide()
	_pause_settings = Button.new()
	_pause_settings.text = &"UI_SETTINGS"
	_pause_settings.pressed.connect(_open_settings.bind(true))
	_hud.add_child(_pause_settings)
	_pause_settings.hide()
	var soul_overlay := SoulChoiceOverlay.new()
	soul_overlay.combat = _arena.combat
	soul_overlay.toggle_pause = _toggle_pause
	soul_overlay.settings_open = func() -> bool: return _settings.visible
	_arena.add_child(soul_overlay)


func _show_phoenix(hero: CombatHero) -> void:
	_phoenix_until = _arena.combat.elapsed_seconds + 2.0
	var cue := HeroSkill.new()
	cue.color = Color("#ffc170")
	var point := hero.hit_point.global_position
	_arena.combat.visuals.add_effect(&"phoenix", cue, point, point, 23.0)


func _refresh() -> void:
	super()
	var choices := _arena.combat.soul_choices
	var chest_tier := choices.chest_tier(_journey)
	var phase_changed := _hud_phase != _journey.state
	_hud_phase = _journey.state
	if is_instance_valid(_battle_stats):
		_update_battle_stats()
	if _journey.paused:
		_status.text += "\n" + tr("P132_PAUSED")
	if _journey.state == CombatJourney.State.TRANSITION:
		_status.text += "\n" + tr("P132_TRANSITION").format({"seconds": ceili(maxf(0.0, _journey._remaining))})
	if phase_changed and chest_tier > 0:
		_continue.grab_focus()
	if is_instance_valid(_chest_details):
		_chest_details.visible = chest_tier > 0
		_continue.icon = ShopStock.PACK_DEFINITIONS[chest_tier - 1].texture if chest_tier > 0 else null
		if chest_tier > 0:
			var tier_index := chest_tier - 1
			var caption := tr("P084_CHEST") % [SoulChoices.CHEST_ASHES,
				SoulChoices.CHEST_SOULS[tier_index], tr(TIER_LABELS[tier_index])]
			if not choices.chest_relic.is_empty():
				caption += "\n" + tr("P113_PENDING") % RelicCatalog.localized(choices.chest_relic, "name")
			if _chest_details.text != caption:
				_chest_details.text = caption
	var progress := _arena.combat.hero_progression
	var clock := _arena.combat.elapsed_seconds
	if clock < _phoenix_until:
		_status.text += "\n" + tr("P113_PHOENIX")
	if progress.awakenings.size() > _seen_awakenings:
		_seen_awakenings = progress.awakenings.size()
		_awakening_until = clock + 3.0
	if not progress.awakenings.is_empty() and (clock < _awakening_until or _journey.state == CombatJourney.State.ENDED):
		var names := PackedStringArray()
		for id in progress.awakenings:
			names.append(tr(HeroConfig.name_key(id)))
		_status.text += "\n" + tr("P06_NEW_AWAKENINGS") % ", ".join(names)
	if _settings.visible:
		_pause.hide()
	if is_instance_valid(_abandon):
		_abandon.text = tr("P05_ABANDON")
		_abandon.visible = _journey.paused and not _journey.choice_blocked \
			and _journey.state != CombatJourney.State.ENDED and not _settings.visible
	if is_instance_valid(_pause_settings):
		_pause_settings.visible = _abandon.visible
	if _journey.state != CombatJourney.State.ENDED:
		if not choices.confirmed_relic.is_empty():
			_status.text += "\n" + tr("P113_PENDING") % RelicCatalog.localized(choices.confirmed_relic, "name")
		return
	# Só tenta uma gravação automática. Uma falha exige ação explícita.
	if not _terminal_attempted:
		_terminal_attempted = true
		_settled = _finish_profile()
	_continue.show()
	_continue.text = tr("P04_BACK" if _settled else "P04_RETRY")
	if phase_changed:
		_continue.grab_focus()
	if not _settled:
		_status.text += "\n" + tr(_profile.notice)
	else:
		_show_bestiary_results()
	if _settled and not choices.confirmed_relic.is_empty():
		_status.text += "\n" + tr("P113_NEW") % RelicCatalog.localized(choices.confirmed_relic, "name")


func _update_battle_stats() -> void:
	var combat := _arena.combat
	var hp := 0.0
	if is_instance_valid(_arena.tower):
		hp = _arena.tower.health.current
		_tower_max_hp = _arena.tower.health.maximum
	var heroes := combat.living_heroes().size()
	var text := tr("P132_TEAM").format({"hp": "%.1f" % hp, "maximum": "%.1f" % _tower_max_hp, "heroes": heroes})
	if _journey.state == CombatJourney.State.ENDED:
		text += "\n" + tr("P132_LOSSES").format({"count": combat._hero_deaths})
	elif not _journey.choice_blocked and _journey.active():
		text += "\n" + (tr("P132_REPOSITION_TIMER").format({"seconds": "%.1f" % combat.reposition_remaining}) \
			if combat.reposition_remaining > 0.0 else tr("P132_REPOSITION_READY"))
	if _battle_stats.text != text:
		_battle_stats.text = text


func _show_bestiary_results() -> void:
	var discoveries := 0
	var masteries := 0
	for id in _profile.bestiary.totals:
		discoveries += int(not _bestiary_before.totals.has(id))
	for id in _profile.bestiary.unlocked:
		masteries += int(id not in _bestiary_before.unlocked)
	if discoveries > 0 or masteries > 0:
		_status.text += "\n" + tr("P12_RESULTS") % [discoveries, masteries]


func _proceed() -> void:
	if _journey.state == CombatJourney.State.ENDED:
		if not _settled:
			_settled = _finish_profile()
			if not _settled:
				return
		_return_to_shop()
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


func _return_to_shop() -> void:
	_profile.leave_run()
	if is_instance_valid(_arena):
		root.remove_child(_arena)
		_arena.queue_free()
		_arena = null
	_abandon = null
	_chest_details = null
	_battle_stats = null
	paused = false
	_selected = -1
	_render_shop()


func _clear_view() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _slot(parent: Node, texture: Texture2D, title: String) -> InventorySlot:
	var slot := InventorySlot.new()
	parent.add_child(slot)
	slot.portrait.texture = texture
	slot.heading.text = title
	return slot


func _button(caption: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = tr(caption)
	button.disabled = disabled
	button.set_meta(&"shop_action", caption)
	button.pressed.connect(func() -> void:
		_shop_focus = caption
		action.call()
	)
	_body.add_child(button)
	return button


func _label(caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	_body.add_child(label)
	return label


func _show_notice() -> void:
	if not _profile.notice.is_empty():
		_label(tr(_profile.notice))
