class_name CombatHealth
extends Node

signal changed(current: float, maximum: float)
signal depleted
signal resolved(kind: StringName, amount: float, source: int)
signal nonfatal_damage
signal fatal_damage_intercepted

@export_range(1, 999) var maximum: float = 1
var current: float
var damage_enabled := true
var diagnostic_hp_floor := 0.0
var shield := 0.0
var shield_source := 0
var residual_damage_reduction := 0.0
var guardian_reduction := 0.0
var passive_reduction := 0.0
var damage_reduction_cap := 1.0
var healing_received_bonus := 0.0
var intercept_fatal_damage: Callable


func _ready() -> void:
	current = maximum


func is_alive() -> bool:
	return current > 0.0


func resize_preserving_loss(value: float) -> void:
	if not is_alive():
		return
	current = clampf(current + value - maximum, 0.0, value)
	maximum = value
	changed.emit(current, maximum)


func heal(amount: float, source: int = 0, amplify: bool = true) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var restored := minf(amount * (1.0 + healing_received_bonus if amplify else 1.0), maximum - current)
	if restored > 0.0:
		current += restored
		changed.emit(current, maximum)
		resolved.emit(&"heal", restored, source)


func take_damage(amount: float, source: int = 0, kind: StringName = &"damage") -> bool:
	if not damage_enabled or amount <= 0.0 or not is_alive():
		return false
	var absorbed := minf(shield, amount)
	shield -= absorbed
	if absorbed > 0.0:
		resolved.emit(&"absorb", absorbed, shield_source)
	var lost := minf(maxf(0.0, current - diagnostic_hp_floor), (amount - absorbed) * (1.0 - residual_damage_reduction)
		* (1.0 - minf(damage_reduction_cap, guardian_reduction + passive_reduction)))
	current -= lost
	var fatal := current <= 0.000001
	if fatal:
		current = maximum * float(intercept_fatal_damage.call()) if intercept_fatal_damage.is_valid() else 0.0
	if lost > 0.0:
		resolved.emit(kind, lost, source)
	if current == 0.0:
		depleted.emit()
	elif fatal:
		fatal_damage_intercepted.emit()
	elif lost > 0.0:
		nonfatal_damage.emit()
	changed.emit(current, maximum)
	return true
