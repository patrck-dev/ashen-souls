class_name CombatHealth
extends Node

signal changed(current: float, maximum: float)
signal depleted
signal resolved(kind: StringName, amount: float, source: int)
signal nonfatal_damage

@export_range(1, 999) var maximum: float = 1
var current: float
var damage_enabled := true
var shield := 0.0
var shield_source := 0
var vulnerability := 0.0
var residual_damage_reduction := 0.0


func _ready() -> void:
	current = maximum


func is_alive() -> bool:
	return current > 0.0


func heal(amount: float, source: int = 0) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var restored := minf(amount, maximum - current)
	if restored > 0.0:
		current += restored
		changed.emit(current, maximum)
		resolved.emit(&"heal", restored, source)


func take_damage(amount: float, source: int = 0, kind: StringName = &"damage") -> bool:
	if not damage_enabled or amount <= 0.0 or not is_alive():
		return false
	if kind != &"corrosion" and kind != &"corrosion_tick":
		amount *= 1.0 + vulnerability
	var absorbed := minf(shield, amount)
	shield -= absorbed
	if absorbed > 0.0:
		resolved.emit(&"absorb", absorbed, shield_source)
	var lost := minf(current, (amount - absorbed) * (1.0 - residual_damage_reduction))
	current -= lost
	if current <= 0.000001:
		current = 0.0
	if lost > 0.0:
		resolved.emit(kind, lost, source)
	if current == 0.0:
		depleted.emit()
	elif lost > 0.0:
		nonfatal_damage.emit()
	changed.emit(current, maximum)
	return true

