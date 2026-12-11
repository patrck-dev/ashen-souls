class_name EnemyStats
extends Resource

@export_range(1, 999) var max_hp: int = 2
@export_range(1, 999) var attack_damage: int = 1
@export_range(0.05, 30.0) var attack_interval: float = 1.5
@export_range(1.0, 360.0) var attack_reach: float = 32.0
@export_range(1.0, 400.0) var move_speed: float = 40.0
