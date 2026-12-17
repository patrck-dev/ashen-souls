extends "res://scripts/ui/metaprogression_view.gd"

const Radial := preload("res://scripts/ui/mastery_radial_canvas.gd")
var _floating: PanelContainer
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
	var close := _button(body, "×", _floating.hide)
	close.size_flags_horizontal = SIZE_SHRINK_END
	_details = _scroll(body)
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
	var buy: Button = _button(_details, str(cost), _buy_direct.bind(id, cost), not eligible or not radial.experimental_available(id) or profile.ashes < cost)
	buy.icon = ASH_ICON
	buy.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy.expand_icon = true
	buy.add_theme_constant_override("icon_max_width", 26)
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
	if not radial.experimental_available(_pending):
		_pending = &""
		_update_details()
		return
	super()
	if _floating.visible:
		_show_node(_selected)
