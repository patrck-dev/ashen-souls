class_name CrystalDropConfig
extends Resource

enum Kind { WHITE, BLUE, PINK, YELLOW }

@export var values: PackedInt32Array
## Blue, pink and yellow probabilities by spawn level. White uses the remainder.
@export var color_chances: PackedVector3Array
@export_range(0.25, 0.35, 0.01) var drop_seconds: float = 0.30
@export_range(1.0, 40.0) var hop_height: float = 14.0
@export_range(8.0, 40.0) var spread: float = 10.0
@export_range(0.05, 2.0) var min_travel_seconds: float = 0.18
@export_range(0.05, 2.0) var max_travel_seconds: float = 0.65
@export_range(1.0, 2000.0) var travel_speed: float = 650.0
@export_range(0, 100) var max_trails: int = 24

const COLLECT_DELAY: float = 1.0


func kind_for(spawn_level: int, roll: float) -> Kind:
	var chances := color_chances[clampi(spawn_level, 1, color_chances.size()) - 1]
	if roll < chances.x:
		return Kind.BLUE
	if roll < chances.x + chances.y:
		return Kind.PINK
	if roll < chances.x + chances.y + chances.z:
		return Kind.YELLOW
	return Kind.WHITE


func travel_time(distance: float) -> float:
	return clampf(distance / travel_speed, min_travel_seconds,
		maxf(min_travel_seconds, max_travel_seconds))
