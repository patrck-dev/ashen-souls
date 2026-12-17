extends "res://scripts/ui/metaprogression_view.gd"

const Radial := preload("res://scripts/ui/mastery_radial_canvas.gd")
var _floating: PanelContainer
var _acquired_check: Label
const M3_BACKGROUND := preload("res://assets/runtime/ui/cinematic/mastery-tree-background.png")

func _ready() -> void:
	mastery_background = M3_BACKGROUND
	super()
	var art: TextureRect = $Backdrop/Art
	art.texture = M3_BACKGROUND
	art.show()

func _build_mastery(split: HBoxContainer) -> void:
	_canvas = Radial.new()
	_canvas.profile = profile
	_canvas.filter = 0
	_canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_child(_canvas)
	tree_focus = _canvas.focus_id
	_selected = tree_focus
	_floating = PanelContainer.new()
	_floating.add_theme_stylebox_override("panel", MasteryLook.frame_box("panel"))
	add_child(_floating)
	_floating.size = Vector2(320, 480)
	_floating.z_index = 5
	var body := VBoxContainer.new()
	_floating.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	_acquired_check = Label.new()
	_acquired_check.text = "✓"
	_acquired_check.add_theme_color_override("font_color", Color("#79c98a"))
	_acquired_check.add_theme_font_size_override("font_size", 25)
	header.add_child(_acquired_check)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := _button(header, "×", _floating.hide)
	close.size_flags_horizontal = SIZE_SHRINK_END
	_details = _scroll(body)
	var scroll: ScrollContainer = _details.get_parent() as ScrollContainer
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details.size_flags_vertical = SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 8)
	_floating.hide()
	_canvas.selected.connect(_show_node)
	_canvas.gui_input.connect(_dismiss_on_navigation)


func _show_node(id: StringName) -> void:
	_selected = id
	tree_focus = id
	_update_details()
	var node: Button = _canvas.buttons[id]
	var point: Vector2 = get_global_transform().affine_inverse() * node.get_global_rect().get_center()
	var dimensions: Vector2 = Vector2(320, minf(480.0, size.y - 104.0))
	_floating.size = dimensions
	var x: float = point.x + 40.0
	if x + dimensions.x > size.x - 16.0:
		x = point.x - dimensions.x - 40.0
	_floating.position = Vector2(clampf(x, 16.0, maxf(16.0, size.x - dimensions.x - 16.0)), clampf(point.y - 60.0, 88.0, maxf(88.0, size.y - dimensions.y - 16.0)))
	_floating.show()


func _dismiss_on_navigation(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_floating.hide()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_floating.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _floating.visible and not _dialog.visible:
		_floating.hide()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _mastery_purchase(id: StringName, title: String, cost: int, eligible: bool) -> void:
	var radial: Radial = _canvas as Radial
	if radial.experimental_previous.has(id):
		var previous: StringName = radial.experimental_previous[id]
		if not profile.mastery.global_tree.owns(previous):
			_label(_details, tr("P092_LOCK") % tr("P092_" + previous.to_upper()), 16)
	var buy: Button = _button(_details, "", _buy_direct.bind(id, cost), not eligible or not radial.experimental_available(id) or profile.ashes < cost)
	var price_row := HBoxContainer.new()
	buy.add_child(price_row)
	price_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_theme_constant_override("separation", 8)
	var ash := TextureRect.new()
	ash.texture = ASH_ICON
	ash.custom_minimum_size = Vector2(26, 26)
	ash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(ash)
	var amount := Label.new()
	amount.text = str(cost)
	amount.add_theme_font_size_override("font_size", 22)
	amount.add_theme_color_override("font_color", MasteryLook.MUTED if buy.disabled else MasteryLook.PARCHMENT)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(amount)
	buy.theme_type_variation = &"Primary"
	MasteryLook.apply_button(buy, "action")
	buy.custom_minimum_size.y = 56
	buy.tooltip_text = tr("CINEMATIC_UNLOCK") + " — " + title


func _buy_direct(id: StringName, cost: int) -> void:
	var radial: Radial = _canvas as Radial
	if profile.mastery.global_tree.owns(id) or not radial.experimental_available(id) or profile.ashes < cost:
		return
	_pending = id
	_commit()


func _commit() -> void:
	var radial: Radial = _canvas as Radial
	var purchased_id: StringName = _pending
	_pending = &""
	if purchased_id.is_empty() or not radial.experimental_available(purchased_id):
		_update_details()
		return
	if profile.buy_upgrade(purchased_id):
		_canvas.play_acquired(purchased_id)
		progress_changed.emit()
	_selected = purchased_id
	tree_focus = purchased_id
	_canvas.focus_id = purchased_id
	_canvas.refresh()
	_refresh_mastery_tabs()
	if _floating.visible:
		_show_node(purchased_id)
	else:
		_update_details()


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
	_acquired_check.visible = state == Canvas.Purchase.COMPLETE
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


