extends RefCounted

const ARROW := preload("res://assets/runtime/ui/cursor-pixel-pack/arrow.png")
const HAND := preload("res://assets/runtime/ui/cursor-pixel-pack/point.png")
const GRAB := preload("res://assets/runtime/ui/cursor-pixel-pack/drag.png")


static func apply() -> void:
	Input.set_custom_mouse_cursor(ARROW, Input.CURSOR_ARROW, Vector2(1, 1))
	Input.set_custom_mouse_cursor(HAND, Input.CURSOR_POINTING_HAND, Vector2(5, 1))
	Input.set_custom_mouse_cursor(GRAB, Input.CURSOR_DRAG, Vector2(8, 8))


static func restore() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_DRAG)
