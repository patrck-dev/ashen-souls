class_name LesserBossSpec
extends Resource

enum Shape { CLEAVE, CHARGE, ROOTS, POOL, SELF_CIRCLE, CLUSTER_CIRCLE, REINFORCEMENTS,
	SEQUENCE, ANNULUS, PRIORITY, RANDOM_CIRCLE }

const IDS: Array[StringName] = [&"varkhan", &"ghorvak", &"morghast"]
const SHEETS: Array[Texture2D] = [
	preload("res://assets/runtime/bosses/varkhan.png"),
	preload("res://assets/runtime/bosses/ghorvak.png"),
	preload("res://assets/runtime/bosses/morghast.png"),
]
const CATALOG := preload("res://data/enemies/species_catalog.tres")

@export var shape: Shape
@export var damage := 2.0
@export var warning_seconds := 1.5
@export var recovery_seconds := 0.75
@export var cooldown_seconds := 9.0
@export var length := 100.0
@export var width := 80.0
@export var charge_speed := 160.0
@export var charge_seconds := 0.75
@export var radius := 36.0
@export var target_count := 2
var level: int
var species: EnemySpecies
var config: EnemyConfig
var secondary: LesserBossSpec
var tertiary: LesserBossSpec
var special_gap := 0.0
var summon_limit := 2
var spawn_inner := 48.0
var spawn_outer := 96.0
var pool_seconds := 5.0
var pool_interval := 1.0
var pool_ink := Color("#a2da60")
var sequence_interval := 1.5
var inner_radius: float
var reinforcement_ids: Array[StringName] = [&"skeleton_warrior", &"skeleton_crawler"]


static func make(index: int, legacy: EnemyConfig) -> LesserBossSpec:
	var spec := LesserBossSpec.new()
	spec.shape = index as Shape
	spec.level = 3 + index
	for item in CATALOG.planned_bosses:
		if item.id == IDS[index]:
			spec.species = item
			break
	spec.config = legacy.duplicate() as EnemyConfig
	spec.config.texture = SHEETS[index]
	spec.config.sprite_offset_y = -51
	spec.config.tint = Color.WHITE
	var stats := EnemyStats.new()
	stats.max_hp = [150, 165, 180][index]
	stats.attack_damage = [1.5, 1.8, 2.0][index]
	stats.attack_interval = [1.5, 1.45, 1.6][index]
	stats.move_speed = [35.0, 40.0, 30.0][index]
	stats.attack_reach = 48.0
	spec.config.stats = stats
	match spec.shape:
		Shape.CHARGE:
			spec.warning_seconds = 1.8
			spec.cooldown_seconds = 10.0
			spec.length = 120.0
			spec.width = 40.0
		Shape.ROOTS:
			spec.warning_seconds = 2.0
			spec.cooldown_seconds = 10.0
	return spec
