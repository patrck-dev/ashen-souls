class_name SupremeBossSpec
extends RefCounted

const IDS: Array[StringName] = [&"aureth", &"thal_zerath"]
const SHEETS: Array[Texture2D] = [
	preload("res://assets/runtime/bosses/aureth.png"),
	preload("res://assets/runtime/bosses/thalzerath.png"),
]
const Shape := LesserBossSpec.Shape


static func make(index: int, legacy: EnemyConfig) -> LesserBossSpec:
	var spec := _attack(Shape.CLEAVE, 3.5, 2.0, 11.0, 36.0) if index == 0 \
		else _attack(Shape.POOL, 1.25, 2.0, 16.0, 44.0)
	spec.special_gap = 2.0
	spec.level = 9 + index
	for item in LesserBossSpec.CATALOG.planned_bosses:
		if item.id == IDS[index]:
			spec.species = item
			break
	spec.config = legacy.duplicate() as EnemyConfig
	spec.config.texture = SHEETS[index]
	spec.config.sprite_offset_y = -51
	spec.config.tint = Color.WHITE
	var stats := EnemyStats.new()
	stats.max_hp = [600, 650][index]
	stats.attack_damage = [3.0, 3.2][index]
	stats.attack_interval = [1.30, 1.45][index]
	stats.move_speed = [45.0, 38.0][index]
	stats.attack_reach = 48.0
	spec.config.stats = stats
	if index == 0:
		spec.length = 150.0
		spec.width = 90.0
		spec.secondary = _attack(Shape.SEQUENCE, 2.0, 2.2, 16.0, 36.0)
		spec.secondary.target_count = 3
		spec.tertiary = _attack(Shape.ANNULUS, 3.0, 2.0, 13.0, 112.0)
		spec.tertiary.inner_radius = 40.0
	else:
		spec.pool_seconds = 6.0
		spec.pool_ink = Color("#fa9861")
		spec.secondary = _attack(Shape.PRIORITY, 4.0, 2.2, 11.0, 32.0)
		spec.tertiary = _attack(Shape.REINFORCEMENTS, 0.0, 2.5, 20.0, 7.0)
		spec.tertiary.spawn_outer = 110.0
		spec.tertiary.reinforcement_ids = [&"purple_insect_demon", &"undead_hound", &"undead_hound"]
	return spec


static func _attack(shape: LesserBossSpec.Shape, damage: float, warning: float,
		cooldown: float, radius: float) -> LesserBossSpec:
	var spec := LesserBossSpec.new()
	spec.shape = shape
	spec.damage = damage
	spec.warning_seconds = warning
	spec.cooldown_seconds = cooldown
	spec.radius = radius
	return spec
