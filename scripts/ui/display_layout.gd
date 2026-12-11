extends Node

const MINIMUM_CLIENT_SIZE := Vector2i(960, 540)

var _previous_mode: Window.Mode = Window.MODE_WINDOWED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().min_size = MINIMUM_CLIENT_SIZE


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or event.keycode != KEY_F11 or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	toggle_fullscreen()


func toggle_fullscreen() -> void:
	var window := get_window()
	if window.mode == Window.MODE_FULLSCREEN:
		window.mode = _previous_mode
	else:
		_previous_mode = window.mode
		window.mode = Window.MODE_FULLSCREEN
