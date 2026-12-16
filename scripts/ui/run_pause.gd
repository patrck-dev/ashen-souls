extends ColorRect

signal settings_requested

@onready var _session: GameSession = $"../.."
@onready var _resume_button: Button = %Resume
@onready var _settings_button: Button = %PauseSettings


func _ready() -> void:
	_resume_button.pressed.connect(_resume)
	_settings_button.pressed.connect(settings_requested.emit)
	%Leave.pressed.connect(_leave)


func _input(event: InputEvent) -> void:
	if not $Center.visible or _session.phase != GameSession.Phase.COMBAT \
			or _session.arena.tower.showing_destruction() \
			or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if visible:
		_resume()
	elif not get_tree().paused:
		get_tree().paused = true
		show()
		_resume_button.grab_focus()


func set_settings_open(open: bool) -> void:
	$Center.visible = not open
	if not open:
		_settings_button.grab_focus()


func _resume() -> void:
	hide()
	get_tree().paused = false


func _leave() -> void:
	_session.abandon_run()
	_resume()


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false
