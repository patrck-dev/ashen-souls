extends Control

@export_range(0.0, 1.0, 0.01, "suffix:s") var reveal_duration := 0.24

@onready var _art: TextureRect = $Art


func _ready() -> void:
	if reveal_duration <= 0.0:
		return
	var resting_color := _art.modulate
	_art.modulate.a = 0.0
	create_tween().tween_property(_art, "modulate", resting_color, reveal_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
