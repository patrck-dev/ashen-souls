extends Node2D

const ROUTE := [Vector2(12, 0), Vector2(12, 12), Vector2(0, 12), Vector2.ZERO]

var bounds: Rect2
var tower_footprint: Rect2
var _tower: Node2D
var _tower_shape: Shape2D
var _tower_shape_transform: Transform2D
var _tower_layer: int
var _tower_mask: int
var _obstacle: StaticBody2D


func setup_field(arena: Node2D, field: Rect2, footprint: Rect2) -> void:
	bounds = field
	tower_footprint = footprint
	y_sort_enabled = true
	add_child(arena.get_node("Ground").duplicate(0))
	add_child(arena.get_node("FixedCamera").duplicate(0))
	var fps_overlay := arena.get_node("FPSOverlay").duplicate(Node.DUPLICATE_SCRIPTS)
	add_child(fps_overlay)
	var fps_label: Label = fps_overlay.get_node("Label")
	fps_label.offset_top = 5.0
	fps_label.offset_bottom = 29.0

	var tower: StaticBody2D = arena.get_node("Tower")
	var shape: CollisionShape2D = tower.get_node("Footprint")
	_tower_shape = shape.shape
	_tower_shape_transform = shape.transform
	_tower_layer = tower.collision_layer
	_tower_mask = tower.collision_mask
	_tower = Node2D.new()
	_tower.transform = tower.transform
	_tower.add_child(tower.get_node("Shadow").duplicate(0))
	_tower.add_child(tower.get_node("Sprite2D").duplicate(0))
	add_child(_tower)


func set_tower_collision(enabled: bool) -> void:
	if _obstacle != null:
		_tower.remove_child(_obstacle)
		_obstacle.queue_free()
		_obstacle = null
	if enabled:
		_obstacle = StaticBody2D.new()
		_obstacle.collision_layer = _tower_layer
		_obstacle.collision_mask = _tower_mask
		var shape := CollisionShape2D.new()
		shape.shape = _tower_shape
		shape.transform = _tower_shape_transform
		_obstacle.add_child(shape)
		_tower.add_child(_obstacle)

