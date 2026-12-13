class_name EnemyStats
extends Resource

enum AttackType { LEGACY, MELEE, RANGED }

const MELEE_REACH := 32.0
const RANGED_REACH := 64.0

@export_range(1, 999) var max_hp: int = 2
@export_range(0.0, 999.0, 0.01) var attack_damage := 1.0
@export_range(0.05, 30.0) var attack_interval: float = 1.5
@export_range(1.0, 360.0) var attack_reach: float = 32.0
@export_range(1.0, 400.0) var move_speed: float = 40.0
@export var attack_type := AttackType.LEGACY


func effective_attack_reach() -> float:
	match attack_type:
		AttackType.MELEE: return MELEE_REACH
		AttackType.RANGED: return RANGED_REACH
	return attack_reach
