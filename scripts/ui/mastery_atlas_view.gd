extends "res://scripts/ui/metaprogression_view.gd"

const Atlas := preload("res://scripts/ui/mastery_atlas_canvas.gd")

func _build_mastery(split: HBoxContainer) -> void:
	var tree := VBoxContainer.new()
	tree.size_flags_horizontal = SIZE_EXPAND_FILL
	tree.size_flags_stretch_ratio = 1.0 - mastery_detail_ratio
	split.add_child(tree)
	_canvas = Atlas.new()
	_canvas.profile = profile
	_canvas.filter = 0
	_canvas.focus_id = tree_focus
	_canvas.pan = Vector2.ZERO
	_canvas.zoom = 1.0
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


