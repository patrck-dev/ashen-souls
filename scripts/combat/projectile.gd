class_name CombatProjectile
extends Node2D

var source: Node2D:
	set(value):
		source = value
		source_is_hero = is_instance_valid(value) and value is CombatHero
var source_is_hero: bool
var target: CombatTarget
var speed: float
var damage: float
var magic: bool
var skill: HeroSkill
var fixed: bool
var destination: Vector2
var launch_origin: Vector2
var impact: Callable
var effects_visible := true
var sprite_effect := false
var arc_height := 0.0
var visual_offset := Vector2.ZERO
var _active := true


func advance(delta: float) -> void:
	if not _active:
		return
	if not fixed:
		if not is_instance_valid(target) or not target.is_targetable():
			cancel()
			return
		destination = target.impact_position()
	var step := speed * delta
	if global_position.distance_squared_to(destination) <= step * step:
		cancel()
		if impact.is_valid():
			impact.call(target if is_instance_valid(target) else null, destination)
		elif is_instance_valid(target):
			target.receive_damage(damage)
		return
	look_at(destination)
	global_position = global_position.move_toward(destination, step)
	queue_redraw()


func visual_position() -> Vector2:
	if not fixed or arc_height <= 0.0:
		return global_position + visual_offset
	var length := maxf(1.0, launch_origin.distance_to(destination))
	var ratio := clampf(1.0 - global_position.distance_to(destination) / length, 0.0, 1.0)
	return global_position + visual_offset + Vector2.UP * sin(ratio * PI) * minf(arc_height, length * 0.4)


func cancel() -> void:
	_active = false
	hide()
	queue_free()


func _draw() -> void:
	if not effects_visible or sprite_effect:
		return
	if visual_offset != Vector2.ZERO:
		draw_set_transform(to_local(global_position + visual_offset))
	var ink := skill.color if skill else (Color("#9de8ed") if magic else Color("#f4ca77"))
	var accent := 1.35 if skill and skill.cooldown > 0.0 else 0.8
	if fixed and skill != null:
		var length := maxf(1.0, launch_origin.distance_to(destination))
		var t := clampf(1.0 - global_position.distance_to(destination) / length, 0.0, 1.0)
		var point := to_local(global_position + Vector2.UP * sin(t * PI) * minf(48.0, length * 0.4))
		draw_dashed_line(Vector2.ZERO, point, Color(ink, 0.28), 1.0, 3.0)
		var shape := PackedVector2Array([point + Vector2(-2, -6), point + Vector2(2, -6),
			point + Vector2(2, -2), point + Vector2(5, 4), point + Vector2(-5, 4),
			point + Vector2(-2, -2)])
		for index in shape.size():
			shape[index] = point + (shape[index] - point) * accent
		draw_colored_polygon(shape, ink)
	elif magic:
		draw_line(Vector2(-13 * accent, 0), Vector2.ZERO, Color(ink, 0.5), 2.0 * accent)
		draw_circle(Vector2.ZERO, (5.0 if skill and skill.radius > 0.0 else 3.0) * accent, ink)
		draw_circle(Vector2(1, -1), 1.0, Color.WHITE)
	else:
		draw_line(Vector2(-10, 0) * accent, Vector2(3, 0) * accent, ink, accent)
		draw_colored_polygon(PackedVector2Array([Vector2(5, 0) * accent, Vector2(0, -2) * accent, Vector2(0, 2) * accent]), ink)

