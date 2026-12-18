extends Control

signal progress_changed
signal closed
signal settings_requested

const Portrait := preload("res://scripts/ui/hero_gallery_portrait.gd")
const SOUL_ICON := preload("res://data/ui/souls_cinematic.tres")
const ASH_ICON := preload("res://data/ui/ashes_cinematic.tres")
const DORMANT_EMBLEM := preload("res://assets/runtime/ui/cinematic/soul-emblems-1.png")
const AWAKENED_EMBLEM := preload("res://assets/runtime/ui/cinematic/soul-emblems-3.png")
const ROMAN_RANKS := ["I", "II", "III", "IV", "V"]

@export var heroes_background: Texture2D
@export var mastery_background: Texture2D
@export_range(0.2, 0.5, 0.01) var mastery_detail_ratio := 0.28
@export var hero_roster_width := 456.0
@export var hero_detail_width := 408.0

@onready var _portrait_stage: Portrait = $Portrait
@onready var settings_button: Button = %Settings

const Canvas := preload("res://scripts/ui/global_mastery_canvas.gd")
const MasteryLook := preload("res://scripts/ui/mastery_visual_style.gd")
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
var _hero_chain: VBoxContainer
var _hero_rank: StringName
var _rank_buttons: Array[Button] = []
var tree_pan := Vector2.ZERO
var tree_zoom := 1.0
var _roster_buttons: Array[Button] = []
var _mastery_tabs: Array[Button] = []
var _selected: StringName
var _dialog: ConfirmationDialog


func _ready() -> void:
	var art := $Backdrop/Art as TextureRect
	art.texture = heroes_background if show_heroes else mastery_background
	_portrait_stage.visible = show_heroes
	if art.texture != null:
		_portrait_stage.background_size = art.texture.get_size()
	%Back.pressed.connect(closed.emit)
	settings_button.pressed.connect(settings_requested.emit)
	%Back.grab_focus()
	%Heading.text = &"P06_HEROES" if show_heroes else &"P092_TREE"
	%WalletIcon.texture = SOUL_ICON if show_heroes else ASH_ICON
	%Help.text = &"SANCTUARY_SHORTCUTS" if show_heroes else &"P094_PAN"
	if show_heroes:
		_build_gallery(%Split)
	else:
		_build_mastery(%Split)
	_dialog = ConfirmationDialog.new()
	_dialog.theme = theme
	_dialog.title = tr("P093_CONFIRM")
	_dialog.ok_button_text = tr("P093_CONFIRM")
	_dialog.cancel_button_text = tr("P093_CANCEL")
	_dialog.get_ok_button().theme_type_variation = &"Primary"
	_dialog.get_ok_button().mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dialog.get_cancel_button().theme_type_variation = &"NavButton"
	_dialog.get_cancel_button().mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(_dialog)
	_dialog.confirmed.connect(_commit)
	_update_details()


func refresh_locale() -> void:
	if show_heroes:
		_refresh_roster()
	_update_details()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not _dialog.visible:
		get_viewport().set_input_as_handled()
		closed.emit()


func _build_mastery(split: HBoxContainer) -> void:
	var tabs := HBoxContainer.new()
	tabs.name = "MasteryCategories"
	tabs.add_theme_constant_override("separation", 5)
	%Page.add_child(tabs)
	%Page.move_child(tabs, split.get_index())
	var tab_group := ButtonGroup.new()
	tab_group.allow_unpress = false
	tree_filter = clampi(tree_filter, 0, Canvas.SECTORS.size() - 1)
	for index in Canvas.SECTORS.size():
		var tab := _button(tabs, tr("P094_REGION_%d" % index), _select_mastery_region.bind(index))
		tab.name = "Category%d" % index
		tab.theme_type_variation = &"NavButton"
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 48
		MasteryLook.apply_button(tab, "tab")
		tab.toggle_mode = true
		tab.button_group = tab_group
		_mastery_tabs.append(tab)
	_mastery_tabs[tree_filter].set_pressed_no_signal(true)
	var tree := VBoxContainer.new()
	tree.size_flags_horizontal = SIZE_EXPAND_FILL
	tree.size_flags_stretch_ratio = 1.0 - mastery_detail_ratio
	split.add_child(tree)
	_canvas = Canvas.new()
	_canvas.profile = profile
	_canvas.filter = tree_filter
	_canvas.focus_id = tree_focus
	_canvas.pan = tree_pan
	_canvas.zoom = tree_zoom
	_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	tree.add_child(_canvas)
	tree_focus = _canvas.focus_id
	_canvas.selected.connect(func(id: StringName) -> void:
		_selected = id
		tree_focus = id
		_update_details()
	)
	var legend := HFlowContainer.new()
	tree.add_child(legend)
	for state: int in Canvas.PURCHASE_STATES:
		var entry := _label(legend, Canvas.state_caption(state), 13)
		entry.theme_type_variation = &"Footnote"
		entry.add_theme_color_override("font_color", [MasteryLook.GOLD, Color("#d49a91"), MasteryLook.MUTED, MasteryLook.PARCHMENT][state])
		entry.autowrap_mode = TextServer.AUTOWRAP_OFF
	var center_button := _button(legend, tr("P094_CENTER"), _canvas.reset_view)
	center_button.theme_type_variation = &"NavButton"
	center_button.add_theme_color_override("font_color", MasteryLook.GOLD)
	var sidebar := _panel(split, 304)
	var frame := sidebar.get_parent() as PanelContainer
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = mastery_detail_ratio
	frame.add_theme_stylebox_override("panel", MasteryLook.frame_box("panel"))
	_details = _scroll(sidebar)
	_details.add_theme_constant_override("separation", 10)
	_selected = tree_focus
	_refresh_mastery_tabs()


func _select_mastery_region(index: int) -> void:
	tree_filter = index
	_mastery_tabs[index].set_pressed_no_signal(true)
	_canvas.set_region(index)
	_refresh_mastery_tabs()


func _refresh_mastery_tabs() -> void:
	for index in _mastery_tabs.size():
		var progress := _canvas.region_progress(index)
		_mastery_tabs[index].text = "%s  %d/%d" % [tr("P094_REGION_%d" % index), progress.x, progress.y]


func _build_gallery(split: HBoxContainer) -> void:
	var left := _panel(split, maxi(456, int(hero_roster_width)))
	_section(left, tr("CINEMATIC_HERO_CLASSES"), &"OfferTitle")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_roster = _scroll(left, 10)
	var stage_space := Control.new()
	stage_space.mouse_filter = MOUSE_FILTER_IGNORE
	stage_space.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(stage_space)
	var right := _panel(split, hero_detail_width)
	_details = _scroll(right)
	_hero_chain = VBoxContainer.new()
	_hero_chain.add_theme_constant_override(&"separation", 6)
	right.add_child(_hero_chain)
	_refresh_roster()


func _refresh_roster() -> void:
	_clear(_roster)
	_roster_buttons.clear()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	_roster.add_child(grid)
	var classes: Array = []
	for tier in range(1, 4):
		for config in SoulRecruitment.CATALOG.classes:
			if config.tier == tier:
				classes.append(config)
	for config in classes:
		var name_label := tr(HeroConfig.name_key(config.id))
		var tile := _button(grid, "", _select_class.bind(config.id))
		tile.custom_minimum_size = Vector2(98, 112)
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.theme_type_variation = &"RosterButton"
		_apply_roster_tier_style(tile, config.tier)
		tile.toggle_mode = true
		tile.set_pressed_no_signal(config.id == class_id)
		tile.set_meta(&"hero_id", config.id)
		tile.tooltip_text = "%s · %s" % [name_label, _discovery(config.id)]
		tile.accessibility_name = tile.tooltip_text
		_roster_buttons.append(tile)
		tile.focus_entered.connect(_focus_class.bind(config.id))
		var content := VBoxContainer.new()
		content.mouse_filter = MOUSE_FILTER_IGNORE
		tile.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_top = 4
		content.offset_bottom = -4
		content.add_theme_constant_override("separation", 2)
		var art := Control.new()
		art.custom_minimum_size.y = 76
		art.size_flags_vertical = SIZE_EXPAND_FILL
		art.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(art)
		var portrait := TextureRect.new()
		portrait.texture = _portrait(config)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		art.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var emblem := TextureRect.new()
		emblem.texture = AWAKENED_EMBLEM if config.id in profile.awakened_classes else DORMANT_EMBLEM
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		art.add_child(emblem)
		emblem.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		emblem.offset_left = 0
		emblem.offset_right = 30
		emblem.offset_top = -4
		emblem.offset_bottom = 26
		if config.id not in profile.awakened_classes:
			emblem.modulate = Color(0.8, 0.8, 0.8)
		var caption := _label(content, name_label, 12)
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


	# Keep directional navigation inside the roster, including row boundaries.
	for index in _roster_buttons.size():
		var tile := _roster_buttons[index]
		var last := _roster_buttons.size() - 1
		tile.focus_neighbor_left = tile.get_path_to(_roster_buttons[maxi(0, index - 1)])
		tile.focus_neighbor_right = tile.get_path_to(_roster_buttons[mini(last, index + 1)])
		tile.focus_neighbor_top = tile.get_path_to(_roster_buttons[index - 4 if index >= 4 else index])
		tile.focus_neighbor_bottom = tile.get_path_to(_roster_buttons[index + 4 if index + 4 <= last else index])


func _apply_roster_tier_style(tile: Button, tier: int) -> void:
	# Selection styling is shared by mouse and keyboard; hide only the focus outline.
	tile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tint: Color = [Color(0.65, 0.67, 0.70), Color(0.28, 0.50, 0.82), Color(0.65, 0.43, 0.82)][clampi(tier - 1, 0, 2)]
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var original := tile.get_theme_stylebox(state)
		var style := original.duplicate() as StyleBoxFlat
		if style == null:
			style = StyleBoxFlat.new()
		var selected: bool = state == "pressed" or state == "hover_pressed"
		tint.a = 0.15 if selected else (0.11 if state == "hover" else 0.07)
		style.bg_color = tint
		if selected:
			style.border_color = Color(0.85, 0.57, 0.30)
			style.border_width_bottom = 2
		tile.add_theme_stylebox_override(state, style)


func _focus_class(id: StringName) -> void:
	if id != class_id:
		_select_class(id)


func _select_class(id: StringName) -> void:
	if id != class_id:
		_hero_rank = &""
	class_id = id
	for tile in _roster_buttons:
		tile.set_pressed_no_signal(tile.get_meta(&"hero_id", &"") == id)
	_update_details()


func _discovery(id: StringName) -> String:
	if id in profile.awakened_classes:
		return tr("P06_AWAKENED")
	return tr("P06_DORMANT" if profile.discovered(id) else "P094_UNDISCOVERED")


func _portrait(config: HeroConfig) -> Texture2D:
	return config.texture if profile.discovered(config.id) else preload("res://scripts/ui/hero_silhouette.gd").shade(config.texture)


func _update_details() -> void:
	_clear(_details)
	%Balance.text = tr("P084_SOUL_BALANCE").format({"amount": profile.hero_souls}) if show_heroes \
		else tr("P05_BALANCE").format({"amount": profile.ashes})
	if show_heroes:
		_hero_details()
	else:
		_mastery_details()
	if not profile.notice.is_empty():
		_label(_details, tr(profile.notice))


func _mastery_details() -> void:
	var icon := _canvas.icon_for(_selected)
	if icon != null:
		_mastery_emblem(icon)
	var steps := _canvas.chain_for(_selected)
	var count := 0
	for id in steps:
		count += int(profile.mastery.global_tree.owns(id))
	var region := _section(_details, tr("P094_REGION_%d" % int(_canvas.groups[_selected])), &"AccentText")
	region.add_theme_color_override("font_color", MasteryLook.GOLD)
	region.add_theme_font_size_override("font_size", 15)
	var title := _section(_details, tr("P092_" + _selected.to_upper()))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", MasteryLook.PARCHMENT)
	var progress_caption := _label(_details, tr("P094_PROGRESS") % [count, steps.size()], 16)
	progress_caption.add_theme_color_override("font_color", MasteryLook.PARCHMENT)
	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = steps.size()
	progress.value = count
	progress.custom_minimum_size.y = 5
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#272129")
	track.border_color = Color("#69533a")
	track.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#c9934c")
	progress.add_theme_stylebox_override("background", track)
	progress.add_theme_stylebox_override("fill", fill)
	progress.mouse_filter = MOUSE_FILTER_IGNORE
	_details.add_child(progress)
	var state := _canvas.purchase_state(_selected)
	var status := _section(_details, Canvas.state_caption(state), &"AccentText")
	status.add_theme_font_size_override("font_size", 16)
	status.add_theme_color_override("font_color", [MasteryLook.GOLD, Color("#d49a91"), MasteryLook.MUTED, MasteryLook.GOLD][state])
	_mastery_divider()
	var first: StringName = steps[0]
	if first in profile.mastery.global_tree.legacy and first in [&"tower_hp", &"tower_atk"]:
		var adjustment := tr("UI_LEGACY_TOWER_HP") if first == &"tower_hp" else tr("UI_LEGACY_TOWER_ATK")
		_label(_details, tr("P094_LEGACY") % adjustment, 16)
	# Locked future stages expose their rank, price and prerequisite, not their effect.
	if state != Canvas.Purchase.LOCKED:
		var effect := _label(_details, tr("P092_" + _selected.to_upper() + "_EFFECT"), 18)
		effect.add_theme_color_override("font_color", MasteryLook.PARCHMENT)
	if state == Canvas.Purchase.COMPLETE:
		return
	var row: Array = GLOBAL_TREE.NODES[_selected]
	if row[1] != &"" and not profile.mastery.global_tree.owns(row[1]):
		_label(_details, tr("P092_LOCK") % tr("P092_" + String(row[1]).to_upper()), 16)
	_mastery_purchase(_selected, tr("P092_" + _selected.to_upper()), row[0],
		profile.mastery.global_tree.available(_selected))


func _mastery_emblem(texture: Texture2D) -> void:
	var stage := Control.new()
	stage.custom_minimum_size.y = 106
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	_details.add_child(stage)
	var sigil := TextureRect.new()
	sigil.texture = MasteryLook.sigil()
	sigil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sigil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sigil.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(sigil)
	sigil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	art.offset_left = -36
	art.offset_top = -36
	art.offset_right = 36
	art.offset_bottom = 36


func _mastery_divider() -> void:
	var ornament := TextureRect.new()
	ornament.texture = MasteryLook.divider()
	ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ornament.stretch_mode = TextureRect.STRETCH_SCALE
	ornament.custom_minimum_size.y = 8
	ornament.mouse_filter = MOUSE_FILTER_IGNORE
	_details.add_child(ornament)


func _mastery_purchase(id: StringName, title: String, cost: int, eligible: bool) -> void:
	var enough := profile.ashes >= cost
	var price := tr("P092_COST") % cost
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 8)
	price_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_child(price_row)
	_picture(price_row, ASH_ICON, Vector2(24, 24))
	var label := _label(price_row, price, 19)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", MasteryLook.GOLD if eligible and enough else MasteryLook.MUTED)
	var buy := _button(_details, tr("CINEMATIC_UNLOCK"), _confirm.bind(id, title, price), not eligible or not enough)
	buy.theme_type_variation = &"Primary"
	MasteryLook.apply_button(buy, "action")
	buy.custom_minimum_size.y = 56


func _hero_details() -> void:
	var config := SoulRecruitment.CATALOG.find_class(class_id)
	var discovered := profile.discovered(class_id)
	var awakened := class_id in profile.awakened_classes
	_portrait_stage.present(config, discovered)
	_clear(%HeroIdentity)
	var title := _section(%HeroIdentity, tr(HeroConfig.name_key(class_id)), &"Title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var identity := _section(%HeroIdentity,
		tr("UI_HERO_TIER_STATUS").format({"tier": config.tier, "status": _discovery(class_id)}), &"AccentText")
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear(_hero_chain)
	_rank_buttons.clear()
	if not discovered:
		_section(_details, tr("P094_UNDISCOVERED"))
		_label(_details, tr("P094_DISCOVER_HINT"), 17)
		return
	var role := _label(%HeroIdentity, tr("P094_ROLE_%d" % config.attack), 16)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats(config)
	_render_hero_chain(awakened)


func _render_hero_chain(awakened: bool) -> void:
	var steps: Array[StringName] = []
	var acquired := profile.mastery.acquired()
	acquired.append_array(profile.mastery.hero_purchases)
	var first_missing: StringName
	var count := 0
	for id: StringName in HERO_TREE.NODES:
		if HERO_TREE.NODES[id][0] != class_id:
			continue
		steps.append(id)
		if id in acquired:
			count += 1
		elif first_missing.is_empty():
			first_missing = id
	if _hero_rank not in steps:
		_hero_rank = steps.back() if first_missing.is_empty() else first_missing
	_hero_chain.add_child(HSeparator.new())
	var heading := HBoxContainer.new()
	_hero_chain.add_child(heading)
	_picture(heading, AWAKENED_EMBLEM if awakened else DORMANT_EMBLEM, Vector2(48, 30))
	var title := _section(heading, "%s · %d/%d" % [tr("P094_INDIVIDUAL"), count, steps.size()], &"OfferTitle")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var chain := HBoxContainer.new()
	chain.theme_type_variation = &"Nav"
	_hero_chain.add_child(chain)
	for index in steps.size():
		var id := steps[index]
		var marker := "✓" if id in acquired else "+" if id == first_missing and awakened else "–"
		var rank := _button(chain, "%s %s" % [ROMAN_RANKS[index], marker], _select_rank.bind(id))
		rank.theme_type_variation = &"NavButton"
		rank.size_flags_horizontal = SIZE_EXPAND_FILL
		rank.custom_minimum_size.y = 34
		rank.toggle_mode = true
		rank.set_pressed_no_signal(id == _hero_rank)
		rank.tooltip_text = tr(_hero_rank_key(id))
		rank.set_meta(&"rank_id", id)
		rank.accessibility_name = "%s · %s" % [rank.text, rank.tooltip_text]
		_rank_buttons.append(rank)
	var description := _section(_hero_chain, "", &"Secondary")
	description.name = "RankDescription"
	var effect := _label(_hero_chain, "", 15)
	effect.name = "RankEffect"
	var cost := _label(_hero_chain, "", 14)
	cost.name = "RankCost"
	var buy := _button(_hero_chain, tr("P093_BUY"), _confirm_hero_rank)
	buy.name = "Upgrade"
	buy.theme_type_variation = &"Primary"
	buy.custom_minimum_size.y = 40
	_select_rank(_hero_rank)


func _select_rank(id: StringName) -> void:
	_hero_rank = id
	for rank in _rank_buttons:
		rank.set_pressed_no_signal(rank.get_meta(&"rank_id") == id)
	var key := _hero_rank_key(id)
	var description := _hero_chain.get_node("RankDescription") as Label
	var effect := _hero_chain.get_node("RankEffect") as Label
	var price := _hero_chain.get_node("RankCost") as Label
	var buy := _hero_chain.get_node("Upgrade") as Button
	description.text = tr(key)
	effect.text = tr(key + "_EFFECT")
	var cost: int = HERO_TREE.NODES[id][2]
	var available := profile.hero_upgrade_available(id)
	var acquired := id in profile.mastery.acquired() or id in profile.mastery.hero_purchases
	buy.visible = not acquired
	buy.disabled = not available or profile.hero_souls < cost
	if acquired:
		price.text = tr("P092_OWNED")
	else:
		price.text = tr("P093_COST") % cost
		if class_id not in profile.awakened_classes:
			price.text += " · " + tr("P094_AWAKEN_HINT")
		elif not available:
			price.text += " · " + tr("P093_CHAIN")
		elif buy.disabled:
			price.text += " · " + tr("P094_NO_FUNDS")


func _hero_rank_key(id: StringName) -> String:
	return "P093_" + id.replace(".", "_").to_upper()


func _confirm_hero_rank() -> void:
	var cost: int = HERO_TREE.NODES[_hero_rank][2]
	_confirm(_hero_rank, tr(_hero_rank_key(_hero_rank)), tr("P093_COST") % cost)


func _stats(config: HeroConfig) -> void:
	var base := profile.recruitment.loadout_for(config.id)
	var effective := profile.mastery.effective_hero(base)
	var resolved := effective.resolved_profile()
	var stats := GridContainer.new()
	stats.name = "PermanentAttributes"
	stats.columns = 3
	stats.add_theme_constant_override("h_separation", 12)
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
	_section(_details, tr("CINEMATIC_ATTRIBUTES"), &"OfferTitle")
	_details.move_child(stats, _details.get_child_count() - 1)
	for header: String in ["CINEMATIC_STAT", "CINEMATIC_BASE", "CINEMATIC_EFFECTIVE"]:
		_section(stats, tr(header), &"Eyebrow").autowrap_mode = TextServer.AUTOWRAP_OFF
	for row: Array in rows:
		var stat := _label(stats, row[0], 15)
		stat.size_flags_horizontal = SIZE_EXPAND_FILL
		for value: float in [row[1], row[2]]:
			var number := _label(stats, "%.2f" % value, 15)
			number.autowrap_mode = TextServer.AUTOWRAP_OFF
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var actions := HBoxContainer.new()
	actions.theme_type_variation = &"Nav"
	_details.add_child(actions)
	var cdr := minf(0.5, clampf(effective.mastery_cdr, 0, 0.25) + profile.mastery.global_tree.bonus(&"arcane_knowledge", 0.05) \
		+ resolved.attributes.value(AttributeResolver.Scope.ATTRIBUTE, &"mastery_skill_cdr_bonus"))
	var basic_damage := 1.0 + resolved.attributes.value(AttributeResolver.Scope.ATTRIBUTE, &"mastery_basic_damage")
	_action(actions, resolved.basic, "P094_BASIC", maxf(0.2, effective.attack_interval / (1.0 + frequency)), basic_damage)
	_action(actions, resolved.skill, "P094_SKILL", resolved.skill.cooldown * (1.0 - cdr))


func _action(parent: Control, skill: HeroSkill, heading: String, seconds: float, damage_scale := 1.0) -> void:
	var panel := VBoxContainer.new()
	panel.theme_type_variation = &"Stack"
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(panel)
	panel.add_child(HSeparator.new())
	var title_row := HBoxContainer.new()
	panel.add_child(title_row)
	var category := "basic-attacks" if heading == "P094_BASIC" else "hero-skills"
	var path := "res://assets/runtime/ui/cinematic/%s/%s.png" % [category, skill.id.replace("_", "-")]
	if ResourceLoader.exists(path, "Texture2D"):
		_picture(title_row, load(path) as Texture2D, Vector2(30, 30))
	var title := VBoxContainer.new()
	title.theme_type_variation = &"Stack"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title_row.add_child(title)
	_section(title, tr(heading), &"AccentText")
	_section(title, skill.display_title(), &"OfferTitle")
	_label(panel, tr("P094_TIMING") % seconds, 16)
	var key := "P094_ACTION_" + String(HeroSkill.Action.keys()[skill.action])
	var text := skill.display_description()
	if text.is_empty():
		text = tr(key)
	if not text.is_empty():
		_label(panel, text, 16)
	match skill.action:
		HeroSkill.Action.HEAL, HeroSkill.Action.JUDGMENT, HeroSkill.Action.ANTHEM, HeroSkill.Action.SUMMON:
			_label(panel, tr("P094_MAGNITUDE") % (skill.magnitude * 100.0), 16)
		_:
			if skill.initial_damage_scale > 0.0:
				_label(panel, tr("P094_POWER") % (skill.damage * skill.initial_damage_scale * damage_scale * 100.0), 16)
	if skill.radius > 0.0 and skill.action != HeroSkill.Action.RECTANGLE:
		_label(panel, tr("P094_RADIUS") % skill.radius, 16)
	if skill.duration > 0.0:
		_label(panel, tr("P094_DURATION") % skill.duration, 16)
	var secondary := skill.damage * skill.pulse_attack_scale if skill.pulse_attack_scale > 0.0 \
		else skill.secondary * skill.pulse_secondary_scale
	if secondary > 0.0:
		_label(panel, tr("P094_SECONDARY") % (secondary * damage_scale * 100.0), 16)
	if skill.limit > 1 and skill.action != HeroSkill.Action.SUMMON:
		_label(panel, tr("P094_LIMIT") % skill.limit, 16)
	if skill.leaves_damage_area():
		_label(panel, tr("P094_PULSE_LIMIT") % (skill.limit + skill.pulse_limit_bonus), 16)


func _purchase_details(id: StringName, title: String, cost: int, eligible: bool) -> void:
	var enough := profile.ashes >= cost
	var price := tr("P092_COST") % cost
	var label := _label(_details, price, 17)
	if eligible and enough:
		label.add_theme_color_override("font_color", get_theme_color(&"font_color", &"AccentText"))
	var buy := _button(_details, tr("CINEMATIC_UNLOCK"), _confirm.bind(id, title, price), not eligible or not enough)
	buy.theme_type_variation = &"Primary"
	buy.custom_minimum_size.y = 42


var _pending: StringName


func _confirm(id: StringName, title: String, cost: String) -> void:
	_pending = id
	_dialog.dialog_text = "%s\n%s" % [title, cost]
	_dialog.popup_centered(Vector2i(420, 160))


func _commit() -> void:
	if show_heroes:
		if profile.buy_hero_upgrade(_pending):
			_hero_rank = &""
			progress_changed.emit()
		_refresh_roster()
	else:
		if profile.buy_upgrade(_pending):
			_canvas.play_acquired(_pending)
			var chain := _canvas.chain_for(_pending)
			var index := chain.find(_pending)
			if index >= 0 and index + 1 < chain.size():
				_canvas.focus_id = chain[index + 1]
				_selected = chain[index + 1]
				tree_focus = _selected
		_canvas.refresh()
		_refresh_mastery_tabs()
	_pending = &""
	_update_details()
	if show_heroes:
		for rank in _rank_buttons:
			if rank.button_pressed:
				rank.grab_focus.call_deferred()
	else:
		var node: Button = _canvas.buttons[_selected]
		node.grab_focus.call_deferred()


func _panel(parent: Control, width: int) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"Surface"
	frame.custom_minimum_size.x = width
	parent.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	frame.add_child(box)
	return box


func _scroll(parent: Control, scrollbar_gap := 0) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	if scrollbar_gap > 0:
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = SIZE_EXPAND_FILL
		margin.add_theme_constant_override("margin_right", scrollbar_gap)
		scroll.add_child(margin)
		margin.add_child(list)
	else:
		scroll.add_child(list)
	return list


func _button(parent: Control, caption: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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


func _section(parent: Control, caption: String, variant: StringName = &"SectionTitle") -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variant
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _picture(parent: Control, texture: Texture2D, dimensions: Vector2) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = dimensions
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(icon)


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
