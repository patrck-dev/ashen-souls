extends RefCounted

const SHEET := preload("res://assets/runtime/ui/cinematic/entry/cursors.png")


static func apply() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sheet := SHEET.get_image()
	_set_shape(sheet, Rect2i(40, 12, 48, 36), Vector2(2, 2), Input.CURSOR_ARROW)
	_set_shape(sheet, Rect2i(166, 12, 48, 36), Vector2(2, 2), Input.CURSOR_POINTING_HAND)
	_set_shape(sheet, Rect2i(296, 10, 48, 42), Vector2(24, 20), Input.CURSOR_DRAG)
	_set_shape(sheet, Rect2i(419, 12, 48, 36), Vector2(2, 2), Input.CURSOR_FORBIDDEN)


static func _set_shape(sheet: Image, region: Rect2i, hotspot: Vector2, shape: Input.CursorShape) -> void:
	Input.set_custom_mouse_cursor(sheet.get_region(region), shape, hotspot)


static func restore() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_DRAG)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_FORBIDDEN)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
