extends RefCounted

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const Progress := preload("res://scripts/session/relic_progress.gd")
const R := preload("res://scripts/combat/attribute_resolver.gd")

var _equipment: Array[StringName] = []
var _phoenix_spent := false


func _init(ids: Array) -> void:
	if Progress.valid_ids(ids, 4):
		_equipment.assign(ids)
	else:
		push_error("Invalid diagnostic relic loadout.")
	_equipment.make_read_only()


func amount(id: StringName, field: String) -> float:
	return float(Catalog.ENTRIES[id]["effect"].get(field, 0.0)) if id in _equipment else 0.0


func intercept_fatal_damage() -> float:
	var fraction := amount(&"heart_of_the_phoenix", "heal_to")
	if _phoenix_spent or fraction == 0.0:
		return 0.0
	_phoenix_spent = true
	return fraction


func reposition_interval(seconds: float) -> float:
	var reduction := amount(&"forgotten_hourglass", "cooldown_reduction")
	if reduction == 0.0:
		return seconds
	var base_values: Dictionary[StringName, float] = {&"ATTRIBUTE.reposition_interval": seconds}
	var limits: Dictionary[StringName, R.Bounds] = {&"ATTRIBUTE.reposition_interval": R.Bounds.new(2.0)}
	var modifiers: Array[R.Modifier] = [
		R.Modifier.new(&"forgotten_hourglass", R.Scope.ATTRIBUTE, &"reposition_interval",
			R.Operation.MULTIPLY, 1.0 - reduction),
	]
	var resolved := R.resolve(R.Reference.new(base_values), modifiers, limits)
	if not resolved.errors.is_empty():
		push_error(str(resolved.errors))
		return seconds
	return resolved.value(R.Scope.ATTRIBUTE, &"reposition_interval")


func card_modifiers() -> Array[R.Modifier]:
	return [
		R.Modifier.new(&"ancient_grimoire", R.Scope.ATTRIBUTE, &"damage", R.Operation.ADD_PERCENT,
			amount(&"ancient_grimoire", "damage")),
		R.Modifier.new(&"astral_prism", R.Scope.ATTRIBUTE, &"radius", R.Operation.ADD_PERCENT,
			amount(&"astral_prism", "radius")),
		R.Modifier.new(&"ashen_lantern", R.Scope.ATTRIBUTE, &"threshold", R.Operation.ADD_PERCENT,
			-amount(&"ashen_lantern", "threshold_reduction")),
	]
