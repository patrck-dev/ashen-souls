extends Node2D

const TRACK := Rect2(-41, -9, 82, 9)
const BACKGROUND := Color("#1b1722")
const HIGH := Color("#92cfac")
const MEDIUM := Color("#e8c568")
const LOW := Color("#e37b71")

@onready var _health: CombatHealth = $"../Health"

var _fraction: float = -1.0


func _process(_delta: float) -> void:
	# A maestria e outros ajustes diretos de vida também devem aparecer na barra.
	var fraction := clampf(float(_health.current) / _health.maximum, 0.0, 1.0)
	if fraction != _fraction:
		_fraction = fraction
		queue_redraw()


func _draw() -> void:
	draw_rect(TRACK, BACKGROUND)
	var fill := TRACK.grow(-1.0)
	fill.size.x *= maxf(_fraction, 0.0)
	var color := HIGH
	if _fraction <= 1.0 / 3.0:
		color = LOW
	elif _fraction <= 2.0 / 3.0:
		color = MEDIUM
	draw_rect(fill, color)
