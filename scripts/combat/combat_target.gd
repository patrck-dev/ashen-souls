class_name CombatTarget
extends CharacterBody2D

var spawn_id: int


func is_targetable() -> bool:
	return false


func impact_position() -> Vector2:
	return global_position


func get_sprite_rect() -> Rect2:
	return Rect2()


func receive_damage(_amount: float, _source: int = 0, _kind: StringName = &"damage") -> void:
	pass


func within_reach(point: Vector2, reach: float) -> bool:
	return global_position.distance_squared_to(point) <= reach * reach


static func closest(candidates: Array, origin: Vector2, center: Vector2, radius: float) -> CombatTarget:
	var result: CombatTarget = null
	var nearest_distance := INF
	for candidate: CombatTarget in candidates:
		if not is_instance_valid(candidate) or not candidate.is_targetable():
			continue
		if not candidate.within_reach(center, radius):
			continue
		var distance := origin.distance_squared_to(candidate.global_position)
		if distance > nearest_distance:
			continue
		if result == null or distance < nearest_distance or candidate.spawn_id < result.spawn_id:
			result = candidate
			nearest_distance = distance
	return result
