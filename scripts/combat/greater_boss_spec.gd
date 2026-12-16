class_name GreaterBossSpec
extends RefCounted

const IDS: Array[StringName] = [&"zyrax", &"dolmorr", &"nethrion"]
const SHEETS: Array[Texture2D] = [
	preload("res://assets/runtime/bosses/zyrax.png"),
	preload("res://assets/runtime/bosses/dolmorr.png"),
	preload("res://assets/runtime/bosses/nethrion.png"),
]
const Shape := LesserBossSpec.Shape


static func make(index: int, legacy: EnemyConfig) -> LesserBossSpec:
	var spec := LesserBossSpec.new()
	spec.secondary = LesserBossSpec.new()
	spec.special_gap = 2.0
	spec.level = 6 + index
	for item in LesserBossSpec.CATALOG.planned_bosses:
		if item.id == IDS[index]:
			spec.species = item
			break
	spec.config = legacy.duplicate() as EnemyConfig
	spec.config.texture = SHEETS[index]
	spec.config.sprite_offset_y = -51
	spec.config.tint = Color.WHITE
	var stats := EnemyStats.new()
	stats.max_hp = [360, 375, 390][index]
	stats.attack_damage = [2.2, 2.6, 2.8][index]
	stats.attack_interval = [1.4, 1.7, 1.55][index]
	stats.move_speed = [48.0, 30.0, 34.0][index]
	stats.attack_reach = 48.0
	spec.config.stats = stats
	var other := spec.secondary
	match index:
		0:
			spec.damage = 3.0
			spec.length = 130.0
			spec.width = 36.0
			other.shape = Shape.POOL
			other.target_count = 1
			other.warning_seconds = 1.8
			other.cooldown_seconds = 14.0
			other.radius = 45.0
			other.damage = 1.0
		1:
			spec.shape = Shape.SELF_CIRCLE
			spec.damage = 2.5
			spec.radius = 90.0
			spec.warning_seconds = 2.0
			spec.cooldown_seconds = 10.0
			other.shape = Shape.ROOTS
			other.damage = 3.0
			other.warning_seconds = 2.2
			other.cooldown_seconds = 14.0
			other.target_count = 3
		2:
			spec.shape = Shape.CLUSTER_CIRCLE
			spec.damage = 2.5
			spec.radius = 55.0
			spec.warning_seconds = 1.8
			spec.cooldown_seconds = 10.0
			other.shape = Shape.REINFORCEMENTS
			other.warning_seconds = 2.0
			other.cooldown_seconds = 16.0
	return spec
