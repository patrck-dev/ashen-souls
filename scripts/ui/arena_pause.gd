class_name ArenaPause
extends ColorRect

const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")
const ModalFocus := preload("res://scripts/ui/modal_focus.gd")

@export_range(0.0, 0.5, 0.01, "suffix:s") var reveal_duration := 0.15
@onready var resume: Button = %Resume
@onready var settings: Button = %Settings
@onready var abandon: Button = %Abandon

var _reveal: Tween


func present(open: bool) -> void:
	if visible == open:
		return
	if _reveal != null:
		_reveal.kill()
	visible = open
	if open:
		ModalFocus.cycle([resume, settings, abandon])
		_reveal = Reveal.play(%Panel, reveal_duration, 0.45)
		resume.grab_focus()
