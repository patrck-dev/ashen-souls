class_name CombatUnit
extends CharacterBody2D

signal died(unit: CombatUnit)

@onready var health: CombatHealth = $Health
@onready var sprite: Sprite2D = $Sprite2D
@onready var hit_point: Marker2D = $HitPoint

var spawn_id: int
var statuses: Dictionary[StringName, SkillStatus] = {}


func _ready() -> void:
	health.depleted.connect(_on_depleted)


func get_sprite_rect() -> Rect2:
	var visual: Sprite2D = $Sprite2D
	return visual.get_rect()


func move_on_ground(destination: Vector2, distance: float) -> void:
	var motion: Vector2 = global_position.move_toward(destination, distance) - global_position
	if motion.is_zero_approx():
		return
	var previous_x: float = global_position.x
	var collision: KinematicCollision2D = move_and_collide(motion)
	if collision != null:
		move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	_face_motion(global_position.x - previous_x)


func _face_motion(displacement_x: float) -> void:
	if not is_zero_approx(displacement_x):
		sprite.flip_h = displacement_x < 0.0


func _body_radius() -> float:
	var shape: CircleShape2D = $Footprint.shape
	return shape.radius


## A torre é o único obstáculo estático. Em uma rota bloqueada, contorne os vértices da sua base.
func _route_to(destination: Vector2, footprint: Rect2) -> Vector2:
	var clearance: Rect2 = footprint.grow(_body_radius() + 1.0)
	var edges: PackedVector2Array = _corners(clearance.grow(-0.5))
	if not _crosses_base(global_position, destination, edges):
		return destination

	var route: AStar2D = AStar2D.new()
	var corners: PackedVector2Array = _corners(clearance)
	for index: int in range(corners.size()):
		route.add_point(index, corners[index])
	for index: int in range(corners.size()):
		route.connect_points(index, (index + 1) % corners.size())
	route.add_point(4, global_position)
	route.add_point(5, destination)
	for index: int in range(corners.size()):
		if not _crosses_base(global_position, corners[index], edges):
			route.connect_points(4, index)
		if not _crosses_base(corners[index], destination, edges):
			route.connect_points(index, 5)
	var path: PackedVector2Array = route.get_point_path(4, 5)
	for point: Vector2 in path:
		if not point.is_equal_approx(global_position):
			return point
	return destination


func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])


func _crosses_base(from: Vector2, to: Vector2, edges: PackedVector2Array) -> bool:
	for index: int in range(edges.size()):
		if Geometry2D.segment_intersects_segment(from, to, edges[index],
			edges[(index + 1) % edges.size()]) != null:
			return true
	return false


func is_targetable() -> bool:
	return health.is_alive()


static func closest(candidates: Array, origin: Vector2, center: Vector2, radius: float) -> CombatUnit:
	var result: CombatUnit = null
	var nearest_distance: float = INF
	var radius_squared: float = radius * radius
	for candidate: CombatUnit in candidates:
		if not is_instance_valid(candidate) or not candidate.is_targetable():
			continue
		if center.distance_squared_to(candidate.global_position) > radius_squared:
			continue
		var distance: float = origin.distance_squared_to(candidate.global_position)
		if distance > nearest_distance:
			continue
		if result == null or distance < nearest_distance or candidate.spawn_id < result.spawn_id:
			result = candidate
			nearest_distance = distance
	return result


func _on_depleted() -> void:
	if is_queued_for_deletion():
		return
	velocity = Vector2.ZERO
	health.damage_enabled = false
	collision_layer = 0
	collision_mask = 0
	$Footprint.set_deferred(&"disabled", true)
	hide()
	queue_free()
	died.emit(self)
