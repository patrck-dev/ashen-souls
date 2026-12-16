class_name AshenMainMenu
extends Control

signal play_requested
signal settings_requested
signal exit_requested

const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")

@export_range(0.0, 0.5, 0.01, "suffix:s") var reveal_duration := 0.22

@onready var play_button: Button = %Play
@onready var settings_button: Button = %Settings
@onready var exit_button: Button = %Exit

var _reveal: Tween


func _ready() -> void:
	play_button.pressed.connect(play_requested.emit)
	settings_button.pressed.connect(settings_requested.emit)
	exit_button.pressed.connect(exit_requested.emit)


func present(has_profile: bool, problem: StringName = &"") -> void:
	play_button.text = &"MENU_CONTINUE" if has_profile else &"MENU_PLAY"
	%Notice.text = problem
	%Notice.visible = not problem.is_empty()
	show()
	if _reveal != null:
		_reveal.kill()
	_reveal = Reveal.play(%Menu, reveal_duration, 0.45)
	play_button.grab_focus()
