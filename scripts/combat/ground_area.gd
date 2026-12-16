class_name GroundArea
extends RefCounted

static var settings := preload("res://data/ground_area_settings.tres")


static func distance_squared(offset: Vector2) -> float:
	return offset.x * offset.x + offset.y * offset.y * settings.inverse_y_ratio_squared


static func contains(point: Vector2, center: Vector2, radius_squared: float) -> bool:
	return distance_squared(point - center) <= radius_squared


static func ellipse_distance_squared(offset: Vector2, axes: Vector2) -> float:
	return (offset / axes).length_squared()


static func outline(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var axes: Vector2 = settings.axis_scale * radius
	for index in range(64):
		points.append(center + Vector2.from_angle(TAU * index / 64.0) * axes)
	points.append(points[0])
	return points


static func draw_ring(canvas: Node2D, center: Vector2, radius: float, color: Color, width: float) -> void:
	if radius <= 0.0:
		return
	canvas.draw_set_transform(center, 0.0, settings.axis_scale)
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, color, width, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_fill(canvas: Node2D, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	canvas.draw_set_transform(center, 0.0, settings.axis_scale)
	canvas.draw_circle(Vector2.ZERO, radius, color)
	canvas.draw_set_transform(Vector2.ZERO)
