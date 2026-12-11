extends Control

var image: Texture2D
var pixel_scale: int = 1
var ink := Color.WHITE
var tower: Texture2D
@export var architecture: bool = false
@export var iron: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := (size * 0.5).floor()
	if architecture:
		_draw_architecture()
		return
	if tower:
		var base := Vector2(center.x, size.y - 5.0).floor()
		for step in range(5, -1, -1):
			var width := 148.0 + step * 22.0
			draw_rect(Rect2(base.x - width * 0.5, base.y - 23.0 - step * 22.0,
				width, 25), ink.darkened(0.92 - step * 0.008))
		draw_rect(Rect2(0, size.y - 22, size.x, 22), ink.darkened(0.78))
		draw_rect(Rect2(0, size.y - 22, size.x, 2), ink.darkened(0.48))
		draw_texture(tower, base - Vector2(102, 185))
		draw_texture(image, base - Vector2(-26, 61))
		return
	var step := 20.0 if pixel_scale == 3 else 36.0
	for strip in range(-2, 3):
		var inset := absf(strip) * (step * 0.33)
		draw_rect(Rect2(center.x - step * 1.8 + inset, center.y + step * 0.50 * strip - step * 0.26,
			step * 3.6 - inset * 2.0, step * 0.55), ink.darkened(0.80))
	var display_size := image.get_size() * pixel_scale
	draw_texture_rect(image, Rect2((center - display_size * 0.5).floor(), display_size), false)


func _draw_architecture() -> void:
	var sky := Color("#13141d") if iron else Color("#171112")
	var stone := Color("#1c1e2a") if iron else Color("#231819")
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	for column in range(0, int(size.x) + 256, 256):
		draw_rect(Rect2(column + 12, 0, 12, size.y), stone)
		draw_rect(Rect2(column - 4, 0, 6, size.y), stone)
		draw_rect(Rect2(column + 24, 80, 20, 6), stone)
		draw_rect(Rect2(column + 44, 74, 20, 6), stone)
		draw_rect(Rect2(column + 64, 68, 152, 6), stone)
		draw_rect(Rect2(column + 216, 74, 20, 6), stone)
		draw_rect(Rect2(column + 236, 80, 20, 6), stone)
	for row in range(0, int(size.y), 36):
		draw_rect(Rect2(0, row, size.x, 1), stone.darkened(0.12))
