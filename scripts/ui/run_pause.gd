extends ColorRect

@onready var _session: GameSession = $"../.."
@onready var _resume_button: Button = %Resume


func _ready() -> void:
	_resume_button.pressed.connect(_resume)
	%Leave.pressed.connect(_leave)


func _input(event: InputEvent) -> void:
	if _session.phase != GameSession.Phase.COMBAT or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if visible:
		_resume()
	elif not get_tree().paused:
		get_tree().paused = true
		show()
		_resume_button.grab_focus()


func _resume() -> void:
	hide()
	get_tree().paused = false


func _leave() -> void:
	_session.abandon_run()
	_resume()


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false
