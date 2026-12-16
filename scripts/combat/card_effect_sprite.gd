class_name CardEffectSprite
extends Resource

@export var texture: Texture2D
@export var cell := Vector2i(96, 96)
@export var columns := 8
@export var frames := 16
@export_range(1.0, 60.0) var fps := 24.0
@export var scale := 1.0
@export var offset := Vector2.ZERO
@export var pivot := Vector2.ZERO
@export var z_index := 1
@export var event_frame := 0
@export var loop := false
@export var fade := 0.0
@export var scale_in := 0.0
@export var scale_out := 0.0


func event_delay() -> float:
	return clampi(event_frame, 0, frames - 1) / fps


func duration() -> float:
	return frames / fps
