class_name HeroActionArea
extends RefCounted
## Geometria em coordenadas de mundo usada pelos hits, pulsos e pelo Hero Lab.

var shape: HeroSkill.Action
var origin: Vector2
var direction: Vector2
var radius_squared: float
var radius: float:
	set(value):
		radius = value
		radius_squared = value * value
var size: Vector2
var angle: float
var uses_impact_point := false


func is_ellipse() -> bool:
	return shape != HeroSkill.Action.LINE and shape != HeroSkill.Action.RECTANGLE and shape != HeroSkill.Action.CONE


static func from_skill(skill: HeroSkill, center: Vector2, forward: Vector2, reach: float) -> HeroActionArea:
	var area := HeroActionArea.new()
	area.shape = skill.action
	area.direction = forward
	if skill.action == HeroSkill.Action.TARGET_AREA and skill.area_size.x > 0.0 and skill.area_size.y > 0.0:
		area.shape = HeroSkill.Action.RECTANGLE
		area.direction = Vector2.RIGHT
	area.origin = center + skill.area_offset.rotated(area.direction.angle()) + skill.area_world_offset
	area.uses_impact_point = skill.area_uses_impact_point
	area.radius = reach if skill.action == HeroSkill.Action.CONE and skill.radius <= 0.0 else skill.radius
	area.angle = deg_to_rad(skill.angle) * 0.5
	area.size = skill.area_size
	if skill.action == HeroSkill.Action.LINE:
		area.size = Vector2(skill.area_size.x if skill.area_size.x > 0.0 else reach, skill.width)
	return area


func contains(point: Vector2) -> bool:
	var offset := point - origin
	match shape:
		HeroSkill.Action.LINE, HeroSkill.Action.RECTANGLE:
			var local := offset.rotated(-direction.angle())
			var left := 0.0 if shape == HeroSkill.Action.LINE else -size.x * 0.5
			return local.x >= left and local.x <= left + size.x and absf(local.y) <= size.y * 0.5
		HeroSkill.Action.CONE:
			return offset.length_squared() <= radius_squared and (
				offset == Vector2.ZERO or absf(direction.angle_to(offset)) <= angle)
		_:
			return GroundArea.contains(point, origin, radius_squared)


func targets(units: Array, limit: int) -> Array[CombatTarget]:
	var result: Array[CombatTarget] = []
	for unit: CombatTarget in units:
		if is_instance_valid(unit) and unit.is_targetable() and contains(_target_point(unit)):
			result.append(unit)
	result.sort_custom(func(a: CombatTarget, b: CombatTarget) -> bool:
		var a_offset := _target_point(a) - origin
		var b_offset := _target_point(b) - origin
		var da := a_offset.dot(direction) if shape == HeroSkill.Action.LINE else a_offset.length_squared()
		var db := b_offset.dot(direction) if shape == HeroSkill.Action.LINE else b_offset.length_squared()
		return a.spawn_id < b.spawn_id if da == db else da < db)
	if limit > 0 and result.size() > limit:
		result.resize(limit)
	return result


func count_targets(units: Array, limit: int) -> int:
	var count := 0
	for unit: CombatTarget in units:
		if is_instance_valid(unit) and unit.is_targetable() and contains(_target_point(unit)):
			count += 1
			if count == limit:
				break
	return count


func _target_point(unit: CombatTarget) -> Vector2:
	return unit.impact_position() if uses_impact_point else unit.global_position


func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape:
		HeroSkill.Action.LINE, HeroSkill.Action.RECTANGLE:
			var left := 0.0 if shape == HeroSkill.Action.LINE else -size.x * 0.5
			var side := size.y * 0.5
			points = PackedVector2Array([Vector2(left, -side), Vector2(left + size.x, -side),
				Vector2(left + size.x, side), Vector2(left, side)])
		HeroSkill.Action.CONE:
			points.append(Vector2.ZERO)
			for index in range(25):
				points.append(Vector2.from_angle(lerpf(-angle, angle, index / 24.0)) * radius)
		_:
			return GroundArea.outline(origin, radius)
	points.append(points[0])
	for index in points.size():
		points[index] = origin + points[index].rotated(direction.angle())
	return points
