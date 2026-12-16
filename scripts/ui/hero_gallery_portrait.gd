extends Control

const SILHOUETTE := preload("res://scripts/ui/hero_silhouette.gd")

@export var ground_anchor := Vector2(0.5, 0.826)
@export_range(1.0, 6.0, 0.1) var portrait_scale := 3.0

var background_size := Vector2.ZERO
var _puppet := HeroAnimationPlayer.new()


func _ready() -> void:
	add_child(_puppet)
	resized.connect(_place)
	set_process(false)


func present(config: HeroConfig, discovered: bool) -> void:
	_puppet.setup(config)
	if not discovered:
		_puppet.texture = SILHOUETTE.shade(_puppet.texture)
	set_process(discovered)
	_place()


func _process(delta: float) -> void:
	_puppet.tick(delta, false)


func _place() -> void:
	var ground := size * ground_anchor
	if background_size.x > 0.0 and background_size.y > 0.0:
		var fit := maxf(size.x / background_size.x, size.y / background_size.y)
		ground = size * 0.5 + (ground_anchor - Vector2.ONE * 0.5) * background_size * fit
	ground.y = minf(ground.y, size.y * 0.88)
	_puppet.position = ground
	_puppet.scale = Vector2.ONE * portrait_scale
	queue_redraw()


func _draw() -> void:
	draw_set_transform(_puppet.position, 0.0, Vector2(1.0, 0.23))
	draw_circle(Vector2.ZERO, 50.0, Color(0.05, 0.027, 0.019, 0.69), true, -1.0, true)
