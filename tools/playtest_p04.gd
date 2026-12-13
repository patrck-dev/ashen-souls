extends "res://tools/playtest_p03_1.gd"

const IRON_THEME := preload("res://data/ui/b01_iron.tres")
const TIER_LABELS: Array[StringName] = [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]

var _profile := SoulContractProfile.new()
var _arena: AshenArena
var _screen: ScrollContainer
var _body: VBoxContainer
var _selected := -1
const MetaView := preload("res://scripts/ui/metaprogression_view.gd")
const RelicView := preload("res://scripts/ui/relic_loadout_view.gd")
const RelicCatalog := SoulContractProfile.Relics.Catalog
var _relic_selection: StringName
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
var _relic_override := false
var _diagnostic_relics: Array[StringName] = []
var _prepared_relics: Array[StringName] = []


func _open_slice() -> void:
	var fixture := "default"
	for argument in OS.get_cmdline_user_args():
		if argument in ["--locale=en", "--locale=pt_BR"]:
			TranslationServer.set_locale(argument.trim_prefix("--locale="))
		elif argument == "--stock-fixture":
			fixture = "stock"
		elif argument == "--hero-mastery-fixture":
			fixture = "hero-souls"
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
	_screen = ScrollContainer.new()
	_screen.position = Vector2(24, 24)
	_screen.size = Vector2(610, 630)
	_screen.theme = IRON_THEME
	layer.add_child(_screen)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 8)
	_screen.add_child(_body)
	print("P04 ", ProjectSettings.globalize_path(SoulContractProfile.DIRECTORY.path_join(fixture).path_join("profile.json")))
	_render_shop()


func _render_shop() -> void:
	_clear_view()
	_screen.show()
	_label(tr("P04_SHOP"))
	_label(tr("P092_COINS") % [_profile.shop.coins, _profile.shop.max_coins])
	_label(tr("P05_BALANCE") % _profile.ashes)
	_label(tr("P084_SOUL_BALANCE") % _profile.hero_souls)
	_button("P092_TREE", _open_metaprogression.bind(false))
	_button("P092_LAB", _open_lab)
	_button("P06_HEROES", _open_metaprogression.bind(true))
	_button("P112_RELIC_TAB", _open_relics)
	_show_loadout(_profile.equipped_relics())
	_render_offers()
	_show_notice()


func _open_relics() -> void:
	_screen.hide()
	var view := RelicView.new()
	view.profile = _profile
	view.theme = IRON_THEME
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
	var loadout := _label(tr("P113_LOADOUT") % [ids.size(), capacity])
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
	view.theme = IRON_THEME
	view.closed.connect(func() -> void:
		_hero_class = view.class_id
		_tree_focus = view.tree_focus
		_tree_filter = view.tree_filter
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
	_label(tr("P04_RESERVATIONS") % stock.reservation_count())
	var reserved := GridContainer.new()
	reserved.columns = 5
	_body.add_child(reserved)
	for contract in stock.reservations():
		var slot := _slot(reserved, contract.texture, tr(TIER_LABELS[contract.type]))
		slot.disabled = true
	_button("P04_PREPARE", _prepare_team, stock.reservation_count() == 0)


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
	_clear_view()
	_label(tr("P04_TEAM"))
	_show_loadout(_prepared_relics, _relic_override)
	var lineup := GridContainer.new()
	lineup.columns = 5
	_body.add_child(lineup)
	for setup in _profile.team():
		var slot := _slot(lineup, setup.hero_class.texture, tr(HeroConfig.name_key(setup.hero_class.id)))
		slot.caption.text = "T%d · %s HP" % [setup.hero_class.tier, str(setup.max_hp)]
		slot.disabled = true
	_button("P04_FIGHT", _battle)
	_button("P04_BACK", _return_to_shop)


func _battle() -> void:
	if not is_instance_valid(_arena) or _arena.combat.running:
		return
	if not _profile.configure_arena(_arena):
		_label(tr("P04_INVALID_TEAM"))
		return
	_screen.hide()
	_terminal_cycle = _profile.cycle
	_settled = false
	_terminal_attempted = false
	_seen_awakenings = 0
	_awakening_until = 0.0
	_arena.combat.enable_hero_progression(_profile.awakened_classes)
	_arena.combat.soul_choices = SoulChoices.new(_profile.mastery, _arena.combat.spawn_seed, 10, 10, _prepared_relics)
	_profile.bind_relic_chests(_arena.combat)
	_phoenix_until = -1.0
	_arena.combat.phoenix_saved.connect(func() -> void: _phoenix_until = _arena.combat.elapsed_seconds + 2.0)
	_arena.combat.enable_world_events = true
	_arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	_arena.combat.unit_added.connect(_profile.track_run_recruit)
	_journey.begin()
	if _near_greater:
		_journey.horde_seconds = _journey.current_depth().horde_seconds - 5.0
	_attach_journey_hud(_arena)
	_chest_details = Label.new()
	_chest_details.add_theme_constant_override(&"outline_size", 5)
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
	var soul_overlay := SoulChoiceOverlay.new()
	soul_overlay.combat = _arena.combat
	_arena.add_child(soul_overlay)


func _refresh() -> void:
	super()
	var choices := _arena.combat.soul_choices
	var chest_tier := choices.chest_tier(_journey)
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
	if is_instance_valid(_abandon):
		_abandon.visible = _journey.paused and not _journey.choice_blocked \
			and _journey.state != CombatJourney.State.ENDED
	if _journey.state != CombatJourney.State.ENDED:
		return
	# Só tenta uma gravação automática. Uma falha exige ação explícita.
	if not _terminal_attempted:
		_terminal_attempted = true
		_settled = _finish_profile()
	_continue.show()
	_continue.text = tr("P04_BACK" if _settled else "P04_RETRY")
	if not _settled:
		_status.text += "\n" + tr(_profile.notice)
	elif not choices.confirmed_relic.is_empty():
		_status.text += "\n" + tr("P113_NEW") % RelicCatalog.localized(choices.confirmed_relic, "name")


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
	return _profile.finish(_terminal_cycle, _journey, combat.soul_choices, combat.hero_progression)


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
	button.pressed.connect(action)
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
