extends "res://scripts/combat/minimal_enemy_field.gd"

enum Mode { STATIC, MOVEMENT, WALK, PHYSICS }

class Mover:
	var root: Node2D
	var sprite: Sprite2D
	var walk: EnemyWalkVisual
	var body: CharacterBody2D
	var origin: Vector2
	var speed: float
	var waypoint: int

var entity_count: int
var moving_count: int
var movement_calls: int
var elapsed_seconds: float
const CONFIGS: Array[EnemyConfig] = [
	preload("res://data/enemies/goblin.tres"),
	preload("res://data/enemies/skeleton.tres"),
	preload("res://data/enemies/zombie.tres"),
]
var _entities: Node2D
var _movers: Array[Mover] = []


func start(points: PackedVector2Array, mode: Mode) -> void:
	_movers.clear()
	moving_count = 0
	movement_calls = 0
	elapsed_seconds = 0.0
	if _entities != null:
		remove_child(_entities)
		_entities.queue_free()
	set_tower_collision(mode == Mode.PHYSICS)

	_entities = Node2D.new()
	_entities.y_sort_enabled = true
	add_child(_entities)
	var footprint: CircleShape2D
	if mode == Mode.PHYSICS:
		footprint = CircleShape2D.new()
		footprint.radius = 7.0
	entity_count = points.size()
	for index in entity_count:
		var config := CONFIGS[index % CONFIGS.size()]
		var sprite: Sprite2D = EnemyWalkVisual.new() if mode >= Mode.WALK else Sprite2D.new()
		sprite.texture = config.texture
		sprite.offset.y = config.sprite_offset_y
		sprite.self_modulate = config.tint
		var entity: Node2D = sprite
		var body: CharacterBody2D
		if mode == Mode.PHYSICS:
			body = CharacterBody2D.new()
			body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
			body.collision_layer = 2
			body.collision_mask = 13 # Mesmo isolamento do benchmark original.
			var shape := CollisionShape2D.new()
			shape.shape = footprint
			body.add_child(shape)
			entity = body
		elif mode == Mode.WALK:
			entity = Node2D.new()
		if entity != sprite:
			entity.add_child(sprite)
		entity.position = points[index]
		_entities.add_child(entity)
		if mode == Mode.STATIC:
			continue
		var mover := Mover.new()
		mover.root = entity
		mover.sprite = sprite
		mover.body = body
		mover.origin = points[index]
		mover.speed = config.stats.move_speed
		if sprite is EnemyWalkVisual and sprite.configure(config, index + 1):
			mover.walk = sprite
		_movers.append(mover)


func advance(delta: float) -> void:
	elapsed_seconds += delta
	moving_count = 0
	for mover: Mover in _movers:
		var origin := mover.root.global_position
		var destination: Vector2 = mover.origin + ROUTE[mover.waypoint]
		if origin.distance_squared_to(destination) <= 0.0001:
			mover.waypoint = (mover.waypoint + 1) % ROUTE.size()
			destination = mover.origin + ROUTE[mover.waypoint]
		var motion := origin.move_toward(destination, mover.speed * delta) - origin
		var travel := motion.length()
		if mover.body != null:
			travel = _move_body(mover.body, motion)
		else:
			mover.root.global_position = origin + motion
		var displacement := mover.root.global_position - origin
		if not is_zero_approx(displacement.x):
			mover.sprite.flip_h = displacement.x < 0.0
		if mover.walk != null:
			mover.walk.advance(delta, travel, mover.speed)
		if minf(travel, displacement.length()) > 0.01:
			moving_count += 1


# Mede o deslocamento real da física sem depender de combate.
func _move_body(body: CharacterBody2D, motion: Vector2) -> float:
	if motion.is_zero_approx():
		return 0.0
	movement_calls += 1
	var collision := body.move_and_collide(motion)
	var travel := motion
	if collision != null:
		var remainder := collision.get_remainder()
		var slide := remainder.slide(collision.get_normal())
		travel -= remainder
		movement_calls += 1
		var slide_collision := body.move_and_collide(slide)
		travel += slide if slide_collision == null else slide - slide_collision.get_remainder()
	return travel.length()
