extends RefCounted

const ID := &"demon_lord"
const NAME_KEY := &"P142_DEMON_LORD"
# Fit the official 256 px frame inside the existing 96 px boss entry envelope.
const ART_SCALE := 96.0 / 256.0
const IDLE: Array[Texture2D] = [
	preload("res://assets/runtime/bosses/demon-lord/demonlord_idle_01.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_idle_02.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_idle_03.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_idle_04.png"),
]
const ATTACK: Array[Texture2D] = [
	preload("res://assets/runtime/bosses/demon-lord/demonlord_attack_01.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_attack_02.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_attack_03.png"),
	preload("res://assets/runtime/bosses/demon-lord/demonlord_attack_04.png"),
]


static func make(legacy: EnemyConfig) -> LesserBossSpec:
	var spec := LesserBossSpec.new()
	spec.shape = LesserBossSpec.Shape.RANDOM_CIRCLE
	spec.cooldown_seconds = 10.0
	spec.damage = 3.5
	spec.radius = 128.0
	spec.special_gap = 2.0
	for species in LesserBossSpec.CATALOG.planned_bosses:
		if species.id == ID:
			spec.species = species
			break
	spec.config = legacy.duplicate() as EnemyConfig
	spec.config.texture = IDLE[0]
	spec.config.tint = Color.WHITE
	spec.config.sprite_offset_y = -112
	var stats := EnemyStats.new()
	stats.max_hp = 1200
	stats.attack_damage = 3.5
	stats.move_speed = 35.0
	stats.attack_interval = 1.5
	stats.attack_reach = 56.0
	spec.config.stats = stats
	spec.secondary = LesserBossSpec.new()
	spec.secondary.shape = LesserBossSpec.Shape.SELF_CIRCLE
	spec.secondary.cooldown_seconds = 12.0
	spec.secondary.damage = 3.0
	spec.secondary.radius = 112.0
	return spec
