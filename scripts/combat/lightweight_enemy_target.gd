class_name LightweightEnemyTarget
extends RefCounted

## Geometria compartilhada de um aliado. O produtor atualiza a posição e o registro.
var position: Vector2
var radius: float
var active := false
var max_hp: int
var hp: float
var invulnerable: bool
var receiver: CombatHealth


func _init(point: Vector2, footprint_radius: float, initial_hp: int, protected: bool) -> void:
	position = point
	radius = footprint_radius
	max_hp = initial_hp
	hp = max_hp
	invulnerable = protected


## Um alvo invulnerável contabiliza o contato e conserva seu HP.
func receive_hit(amount: float, source: int) -> bool:
	if not active or hp <= 0 or amount <= 0:
		return false
	if receiver != null:
		if not receiver.is_alive():
			return false
		receiver.take_damage(amount, source)
		if not receiver.is_alive():
			hp = 0
		return true
	if not invulnerable:
		hp = maxf(0.0, hp - amount)
	return true
