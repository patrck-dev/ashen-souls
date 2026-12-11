class_name CombatTower
extends StaticBody2D

signal destroyed

@export_range(1, 999) var attack_damage: int = 1
@export_range(0.05, 30.0) var attack_interval: float = 2.0
@export_range(1.0, 640.0) var attack_radius: float = 160.0
@export_range(1.0, 1000.0) var arrow_speed: float = 300.0

@onready var health: CombatHealth = $Health
@onready var footprint: CollisionShape2D = $Footprint
@onready var arrow_origin: Marker2D = $ArrowOrigin
@onready var crystal_collect_point: Marker2D = $CrystalCollectPoint

var _cooldown: float


func _ready() -> void:
	health.depleted.connect(_on_depleted)


func get_footprint() -> Rect2:
	var shape: RectangleShape2D = footprint.shape as RectangleShape2D
	return Rect2(footprint.global_position - shape.size * 0.5, shape.size)


func aim_shot(delta: float, enemies: Array[CombatEnemy]) -> CombatEnemy:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not health.is_alive() or _cooldown > 0.000001:
		return null

	var target: CombatEnemy = CombatUnit.closest(enemies, global_position,
		global_position, attack_radius) as CombatEnemy
	if target != null:
		_cooldown = attack_interval
	return target


func _on_depleted() -> void:
	collision_layer = 0
	collision_mask = 0
	hide()
	destroyed.emit()
	queue_free()
