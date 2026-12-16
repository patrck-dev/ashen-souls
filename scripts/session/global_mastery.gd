extends RefCounted

const R := preload("res://scripts/combat/attribute_resolver.gd")
const RELIC_SLOTS: Array[StringName] = [&"relic_slot_2", &"relic_slot_3", &"relic_slot_4"]

# ID → preço em Cinzas, pré-requisito da mesma cadeia.
const NODES := {
	&"capacity_1": [5, &""],
	&"capacity_2": [70, &"capacity_1"],
	&"capacity_3": [130, &"capacity_2"],
	&"capacity_4": [220, &"capacity_3"],
	&"capacity_5": [350, &"capacity_4"],
	&"capacity_6": [500, &"capacity_5"],
	&"capacity_7": [750, &"capacity_6"],
	&"offer_1": [40, &""],
	&"offer_2": [80, &"offer_1"],
	&"offer_3": [150, &"offer_2"],
	&"offer_4": [250, &"offer_3"],
	&"offer_5": [350, &"offer_4"],
	&"offer_6": [500, &"offer_5"],
	&"offer_7": [700, &"offer_6"],
	&"offer_8": [1000, &"offer_7"],
	&"drag_1": [50, &""],
	&"drag_2": [100, &"drag_1"],
	&"drag_3": [180, &"drag_2"],
	&"drag_4": [300, &"drag_3"],
	&"tower_hp": [30, &""],
	&"tower_hp_2": [150, &"tower_hp"],
	&"tower_atk": [40, &""],
	&"tower_atk_2": [180, &"tower_atk"],
	&"tower_atk_spd": [40, &""],
	&"tower_atk_spd_2": [180, &"tower_atk_spd"],
	&"soul_attunement": [100, &""],
	&"soul_attunement_2": [240, &"soul_attunement"],
	&"spell_power": [100, &""],
	&"spell_power_2": [240, &"spell_power"],
	&"heroes_hp": [40, &""],
	&"heroes_atk": [60, &""],
	&"heroes_move": [45, &""],
	&"heroes_reach": [45, &""],
	&"heroes_projectile_speed": [50, &""],
	&"combat_mastery": [100, &""],
	&"arcane_knowledge": [150, &""],
	&"soul_wisdom": [120, &""],
	&"blessed_recovery": [140, &""],
	&"expanded_magic": [180, &""],
	&"relic_slot_2": [250, &""],
	&"relic_slot_3": [600, &"relic_slot_2"],
	&"relic_slot_4": [1100, &"relic_slot_3"],
}

var legacy: Array[StringName] = []
var purchases: Array[StringName] = []
var attunement_cap := 0.30
var drag_floor := 2.0


func resolve_cards(additional: Array[R.Modifier] = []) -> R.Resolution:
	var base_values: Dictionary[StringName, float] = {
		&"ATTRIBUTE.threshold": 1.0, &"ATTRIBUTE.damage": 1.0,
		&"ATTRIBUTE.healing": 1.0, &"ATTRIBUTE.radius": 1.0,
	}
	var modifiers: Array[R.Modifier] = additional.duplicate()
	for id: StringName in purchases:
		match id:
			&"soul_attunement", &"soul_attunement_2":
				modifiers.append(R.Modifier.new(id, R.Scope.ATTRIBUTE, &"threshold", R.Operation.ADD_PERCENT, -0.05))
			&"spell_power", &"spell_power_2":
				modifiers.append(R.Modifier.new(id, R.Scope.ATTRIBUTE, &"damage", R.Operation.ADD_PERCENT, 0.10))
			&"blessed_recovery":
				modifiers.append(R.Modifier.new(id, R.Scope.ATTRIBUTE, &"healing", R.Operation.ADD_PERCENT, 0.10))
			&"expanded_magic":
				modifiers.append(R.Modifier.new(id, R.Scope.ATTRIBUTE, &"radius", R.Operation.ADD_PERCENT, 0.10))
	var limits: Dictionary[StringName, R.Bounds] = {
		&"ATTRIBUTE.threshold": R.Bounds.new(1.0 - attunement_cap, 1.0),
	}
	return R.resolve(R.Reference.new(base_values), modifiers, limits)


func owns(id: StringName) -> bool:
	return id in legacy or id in purchases


func relic_capacity() -> int:
	var capacity := 1
	for id in RELIC_SLOTS:
		if not owns(id):
			break
		capacity += 1
	return capacity


func available(id: StringName) -> bool:
	if not NODES.has(id) or owns(id):
		return false
	var parent: StringName = NODES[id][1]
	return parent == &"" or owns(parent)


func bonus(id: StringName, amount: float) -> float:
	return amount if owns(id) else 0.0


func pair(id: StringName, amount: float) -> float:
	return bonus(id, amount) + bonus(StringName(String(id) + "_2"), amount)


func tower_bonus(id: StringName, base: float, rate: float, old_flat: float) -> float:
	var percent := pair(id, rate)
	if id in legacy:
		percent += maxf(0.0, old_flat / base - rate)
	return percent
