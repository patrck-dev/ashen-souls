extends Control

signal closed

const Canvas := preload("res://scripts/ui/global_mastery_canvas.gd")
const HERO_TREE := MasteryProgress.HeroTree
const GLOBAL_TREE := MasteryProgress.GlobalTree

var profile: SoulContractProfile
var show_heroes := false
var class_id: StringName = &"knight"
var tree_focus: StringName = Canvas.ROOT
var tree_filter := -1
var _canvas: Canvas
var _details: VBoxContainer
var _roster: VBoxContainer
var _balance: Label
var _tier := 0
var _query := ""
var tree_pan := Vector2.ZERO
var tree_zoom := 1.0
var _tier_buttons: Array[Button] = []
var _selected: StringName
var _dialog: ConfirmationDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = get_theme_color(&"background_color", &"Label")
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var back := _button(header, tr("P04_BACK"), closed.emit)
	back.grab_focus()
	var heading := _label(header, tr("P06_HEROES" if show_heroes else "P092_TREE"), 28)
	heading.theme_type_variation = &"Heading"
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_balance = _label(header, "", 21)
	_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	var split := HBoxContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	body.add_child(split)
	if show_heroes:
		_build_gallery(split)
	else:
		_build_mastery(split)
	_dialog = ConfirmationDialog.new()
	_dialog.theme = theme
	_dialog.title = tr("P093_CONFIRM")
	_dialog.ok_button_text = tr("P093_CONFIRM")
	_dialog.cancel_button_text = tr("P093_CANCEL")
	_dialog.get_ok_button().theme_type_variation = &"PrimaryButton"
	add_child(_dialog)
	_dialog.confirmed.connect(_commit)
	_update_details()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not _dialog.visible:
		get_viewport().set_input_as_handled()
		closed.emit()


func _build_mastery(split: HBoxContainer) -> void:
	var tree := _panel(split, 0)
	tree.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	var filters := HBoxContainer.new()
	tree.add_child(filters)
	var regions := OptionButton.new()
	regions.add_item(tr("P094_ALL"))
	for index in Canvas.SECTORS.size():
		regions.add_item(tr("P094_REGION_%d" % index))
	filters.add_child(regions)
	regions.select(tree_filter + 1)
	_canvas = Canvas.new()
	_canvas.profile = profile
	_canvas.filter = tree_filter
	_canvas.focus_id = tree_focus
	_canvas.pan = tree_pan
	_canvas.zoom = tree_zoom
	_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	tree.add_child(_canvas)
	regions.item_selected.connect(func(index: int) -> void:
		tree_filter = index - 1
		_canvas.filter = tree_filter
		_canvas._select(Canvas.ROOT if index == 0 else Canvas.region_id(index - 1))
	)
	_canvas.selected.connect(func(id: StringName) -> void:
		_selected = id
		tree_focus = id
		_update_details()
	)
	_button(filters, tr("P094_CENTER"), _canvas.reset_view)
	_label(tree, tr("P094_PAN"), 16)
	_details = _scroll(_panel(split, 315))
	_selected = tree_focus


func _build_gallery(split: HBoxContainer) -> void:
	var left := _panel(split, 248)
	var filters := HBoxContainer.new()
	left.add_child(filters)
	for tier in 4:
		var filter := _button(filters, tr("P094_ALL") if tier == 0 else "T%d" % tier, _filter_tier.bind(tier))
		filter.theme_type_variation = &"ChoiceButton"
		filter.toggle_mode = true
		_tier_buttons.append(filter)
	var search := LineEdit.new()
	search.placeholder_text = tr("P094_SEARCH")
	search.text = _query
	left.add_child(search)
	search.text_changed.connect(func(value: String) -> void:
		_query = value
		_refresh_roster()
	)
	_roster = _scroll(left)
	var right := _panel(split, 0)
	right.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_details = _scroll(right)
	_refresh_roster()


func _filter_tier(tier: int) -> void:
	_tier = tier
	_refresh_roster()


func _refresh_roster() -> void:
	_clear(_roster)
	for index in _tier_buttons.size():
		_tier_buttons[index].set_pressed_no_signal(index == _tier)
	var entries := 0
	var search := _query.strip_edges().to_lower()
	for tier in range(1, 4):
		if _tier != 0 and _tier != tier:
			continue
		var heading_added := false
		for config in SoulRecruitment.CATALOG.classes:
			var name_label := tr(HeroConfig.name_key(config.id))
			if config.tier != tier or (not search.is_empty() and not name_label.to_lower().contains(search)):
				continue
			if not heading_added:
				_label(_roster, "Tier %d" % tier, 18)
				heading_added = true
			var row := _button(_roster, "%s\n%s" % [name_label, _discovery(config.id)], _select_class.bind(config.id))
			row.icon = _portrait(config)
			row.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.expand_icon = true
			row.add_theme_constant_override("icon_max_width", 36)
			row.custom_minimum_size.y = 54
			row.set_meta(&"hero_id", config.id)
			row.theme_type_variation = &"ChoiceButton"
			row.toggle_mode = true
			row.set_pressed_no_signal(config.id == class_id)
			entries += 1
	if entries == 0:
		_label(_roster, tr("P094_EMPTY"))


func _select_class(id: StringName) -> void:
	class_id = id
	for child in _roster.get_children():
		if child is Button:
			child.set_pressed_no_signal(child.get_meta(&"hero_id", &"") == id)
	_update_details()


func _discovery(id: StringName) -> String:
	if id in profile.awakened_classes:
		return tr("P06_AWAKENED")
	return tr("P06_DORMANT" if profile.discovered(id) else "P094_UNDISCOVERED")


func _portrait(config: HeroConfig) -> Texture2D:
	return config.texture if profile.discovered(config.id) else preload("res://scripts/ui/hero_silhouette.gd").shade(config.texture)


func _update_details() -> void:
	_clear(_details)
	_balance.text = tr("P084_SOUL_BALANCE").format({"amount": profile.hero_souls}) if show_heroes \
		else tr("P05_BALANCE").format({"amount": profile.ashes})
	if show_heroes:
		_hero_details()
	else:
		_mastery_details()
	if not profile.notice.is_empty():
		_label(_details, tr(profile.notice))


func _mastery_details() -> void:
	if not GLOBAL_TREE.NODES.has(_selected):
		_label(_details, tr("P094_ROOT" if _selected == Canvas.ROOT else "P094_" + _selected.to_upper()), 27)
		_label(_details, tr("P094_FREE" if _selected == Canvas.ROOT else "P094_SELECT_NODE"))
		return
	var steps := _canvas.stages(_selected)
	var next: StringName
	var count := 0
	for id in steps:
		if profile.mastery.global_tree.owns(id):
			count += 1
		elif next.is_empty():
			next = id
	_label(_details, tr("P094_REGION_%d" % int(_canvas.groups[_selected])), 17)
	_label(_details, tr("P092_" + _selected.to_upper()), 27)
	_label(_details, tr("P094_PROGRESS") % [count, steps.size()])
	if _selected in profile.mastery.global_tree.legacy and _selected in [&"tower_hp", &"tower_atk"]:
		_label(_details, tr("P094_LEGACY") % ("+5 HP" if _selected == &"tower_hp" else "+1 ATK"), 17)
	var shown: StringName = steps.back() if next.is_empty() else next
	_label(_details, tr("P092_" + shown.to_upper() + "_EFFECT"))
	if not next.is_empty() and next != _selected:
		_label(_details, tr("P094_NEXT") % tr("P092_" + next.to_upper()), 17)
	if next.is_empty():
		_label(_details, tr("P092_OWNED"))
		return
	var row: Array = GLOBAL_TREE.NODES[next]
	var eligible := profile.mastery.global_tree.available(next)
	if count > 0 and row[1] != &"":
		_label(_details, tr("P092_LOCK") % tr("P092_" + String(row[1]).to_upper()), 17)
	_purchase_details(_details, next, tr("P092_" + next.to_upper()), row[0], eligible, false)


func _hero_details() -> void:
	var config := SoulRecruitment.CATALOG.find_class(class_id)
	var top := HBoxContainer.new()
	_details.add_child(top)
	var portrait := TextureRect.new()
	portrait.texture = _portrait(config)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(145, 130)
	top.add_child(portrait)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(identity)
	_label(identity, tr(HeroConfig.name_key(class_id)), 29)
	_label(identity, "Tier %d · %s" % [config.tier, _discovery(class_id)])
	var shown := profile.discovered(class_id)
	if not shown:
		_label(identity, tr("P094_DISCOVER_HINT"), 17)
	else:
		_label(identity, tr("P094_ROLE_%d" % config.attack), 17)
		_stats(config)
	var acquired := profile.mastery.acquired()
	acquired.append_array(profile.mastery.hero_purchases)
	var count := 0
	for id: StringName in HERO_TREE.NODES:
		count += int(HERO_TREE.NODES[id][0] == class_id and id in acquired)
	_label(_details, tr("P094_INDIVIDUAL") + " · %d/5" % count, 23)
	if shown and class_id not in profile.awakened_classes:
		_label(_details, tr("P094_AWAKEN_HINT"), 17)
	for id: StringName in HERO_TREE.NODES:
		var row: Array = HERO_TREE.NODES[id]
		if row[0] != class_id:
			continue
		var key := "P093_" + id.replace(".", "_").to_upper()
		var box := _panel(_details, 0)
		_label(box, tr(key), 19)
		_label(box, tr(key + "_EFFECT"), 17)
		if id in acquired:
			_label(box, tr("P092_OWNED"), 16)
		else:
			var eligible := profile.hero_upgrade_available(id)
			if not eligible:
				_label(box, tr("P093_CHAIN" if class_id in profile.awakened_classes else "P06_DORMANT"), 16)
			_purchase_details(box, id, tr(key), row[2], eligible, true)


func _stats(config: HeroConfig) -> void:
	var base := profile.recruitment.loadout_for(config.id)
	var effective := profile.mastery.effective_hero(base)
	var resolved := effective.resolved_profile()
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 22)
	_details.add_child(stats)
	var frequency := profile.mastery.global_tree.bonus(&"combat_mastery", 0.10) \
		+ resolved.attributes.value(AttributeResolver.Scope.ATTRIBUTE, &"mastery_basic_frequency")
	var rows := [
		["HP", base.max_hp, effective.max_hp], ["ATK", base.attack_damage, effective.attack_damage],
		[tr("P094_MOVE"), base.move_speed, effective.move_speed],
		[tr("P094_INTERVAL"), base.attack_interval, maxf(0.2, effective.attack_interval / (1.0 + frequency))],
		[tr("P094_REACH"), base.resolved_profile().basic_reach, resolved.basic_reach],
	]
	if config.attack != HeroConfig.Attack.MELEE:
		rows.append([tr("P094_PROJECTILE"), base.projectile_speed, effective.projectile_speed])
	_label(_details, tr("P094_ATTRIBUTES"), 20)
	_details.move_child(stats, _details.get_child_count() - 1)
	for row: Array in rows:
		var stat := _label(stats, "%s · %.2f → %.2f" % row, 18)
		stat.autowrap_mode = TextServer.AUTOWRAP_OFF
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_details.add_child(actions)
	var cdr := minf(0.5, clampf(effective.mastery_cdr, 0, 0.25) + profile.mastery.global_tree.bonus(&"arcane_knowledge", 0.05) \
		+ resolved.attributes.value(AttributeResolver.Scope.ATTRIBUTE, &"mastery_skill_cdr_bonus"))
	var basic_damage := 1.0 + resolved.attributes.value(AttributeResolver.Scope.ATTRIBUTE, &"mastery_basic_damage")
	_action(actions, resolved.basic, "P094_BASIC", maxf(0.2, effective.attack_interval / (1.0 + frequency)), basic_damage)
	_action(actions, resolved.skill, "P094_SKILL", resolved.skill.cooldown * (1.0 - cdr))


func _action(parent: Control, skill: HeroSkill, heading: String, seconds: float, damage_scale := 1.0) -> void:
	var panel := _panel(parent, 0)
	panel.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_label(panel, tr(heading), 16)
	_label(panel, skill.display_title(), 21)
	var key := "P094_ACTION_" + String(HeroSkill.Action.keys()[skill.action])
	_label(panel, tr(key), 16)
	_label(panel, tr("P094_TIMING") % seconds, 16)
	match skill.action:
		HeroSkill.Action.HEAL, HeroSkill.Action.JUDGMENT, HeroSkill.Action.ANTHEM, HeroSkill.Action.SUMMON:
			_label(panel, tr("P094_MAGNITUDE") % (skill.magnitude * 100.0), 16)
		_:
			_label(panel, tr("P094_POWER") % (skill.damage * damage_scale * 100.0), 16)
	if skill.radius > 0.0:
		_label(panel, tr("P094_RADIUS") % skill.radius, 16)
	if skill.duration > 0.0:
		_label(panel, tr("P094_DURATION") % skill.duration, 16)
	if skill.secondary > 0.0:
		_label(panel, tr("P094_SECONDARY") % (skill.secondary * damage_scale * 100.0), 16)
	if skill.limit > 1 and skill.action != HeroSkill.Action.SUMMON:
		_label(panel, tr("P094_LIMIT") % skill.limit, 16)
	if skill.leaves_damage_area():
		_label(panel, tr("P094_PULSE_LIMIT") % (skill.limit + skill.pulse_limit_bonus), 16)


func _purchase_details(parent: VBoxContainer, id: StringName, title: String, cost: int, eligible: bool, hero: bool) -> void:
	var enough := (profile.hero_souls if hero else profile.ashes) >= cost
	var price := tr("P093_COST" if hero else "P092_COST") % cost
	var label := _label(parent, price if enough else price + " · " + tr("P094_NO_FUNDS"), 17)
	if eligible and enough:
		label.add_theme_color_override("font_color", get_theme_color(&"accent_color", &"Label"))
	_button(parent, tr("P093_BUY"), _confirm.bind(id, title, price), not eligible or not enough) \
		.theme_type_variation = &"PrimaryButton"


var _pending: StringName


func _confirm(id: StringName, title: String, cost: String) -> void:
	_pending = id
	_dialog.dialog_text = "%s\n%s" % [title, cost]
	_dialog.popup_centered(Vector2i(420, 160))


func _commit() -> void:
	if show_heroes:
		profile.buy_hero_upgrade(_pending)
		_refresh_roster()
	else:
		profile.buy_upgrade(_pending)
		_canvas.refresh()
	_pending = &""
	_update_details()


func _panel(parent: Control, width: int) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = width
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	frame.add_child(box)
	return box


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _button(parent: Control, caption: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.disabled = disabled
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Control, caption: String, font_size := 20) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
