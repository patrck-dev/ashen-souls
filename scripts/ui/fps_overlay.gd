extends CanvasLayer

static var enabled := OS.is_debug_build()

@onready var _label: Label = $Label
@onready var _timer: Timer = $Timer


func _ready() -> void:
	_timer.timeout.connect(_refresh)
	_apply_visibility()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fps_overlay", false, true):
		enabled = not enabled
		_apply_visibility()
		get_viewport().set_input_as_handled()


func _apply_visibility() -> void:
	visible = enabled
	if visible:
		_refresh()
		_timer.start()
	else:
		_timer.stop()


func _refresh() -> void:
	_label.text = "FPS: %d" % roundi(Engine.get_frames_per_second())
