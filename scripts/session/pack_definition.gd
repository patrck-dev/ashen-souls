class_name PackDefinition
extends Resource

enum Type { COMMON, RARE, EPIC }

@export var type: Type
@export var display_name: String
@export_range(1, 99) var price: int = 3
@export_range(0, 5) var initial_offers: int
@export var texture: Texture2D
@export var color: Color
@export var tier_weights: PackedFloat32Array
## Máscara Common=1, Rare=2, Epic=4 para cada classe autorizada.
@export var eligibility: Dictionary[StringName, int] = {}


func allows(id: StringName, rarity: int) -> bool:
	return rarity >= 0 and rarity < 3 and (eligibility.get(id, 0) & (1 << rarity)) != 0


func is_valid() -> bool:
	if type < Type.COMMON or type > Type.EPIC or display_name.is_empty() or price <= 0 or not texture:
		return false
	if initial_offers < 0 or tier_weights.size() != HeroConfig.TIER_HP.size():
		return false
	var total := 0.0
	for weight in tier_weights:
		if not is_finite(weight) or weight < 0.0:
			return false
		total += weight
	return is_equal_approx(total, 100.0)


func adjusted_weights(highest_eligible: int, bonus: int) -> PackedFloat32Array:
	var weights := tier_weights.duplicate()
	var remaining := float(maxi(0, bonus))
	for index in range(highest_eligible):
		var moved := minf(weights[index], remaining)
		weights[index] -= moved
		weights[highest_eligible] += moved
		remaining -= moved
	return weights


func draw_rules() -> Dictionary:
	var entries: Array[Array] = []
	for id: StringName in eligibility:
		entries.append([String(id), eligibility[id]])
	return {"weights": Array(tier_weights), "entries": entries}


func with_draw_rules(rules: Variant) -> PackDefinition:
	if not rules is Dictionary or not rules.get("weights") is Array or not rules.get("entries") is Array:
		return null
	var copy := duplicate() as PackDefinition
	copy.eligibility = {}
	var weights := PackedFloat32Array()
	for value in rules.weights:
		if not (value is float or value is int) or not is_finite(value) or value < 0.0:
			return null
		weights.append(value)
	for entry in rules.entries:
		if not entry is Array or entry.size() != 2 or not entry[0] is String or copy.eligibility.has(entry[0]):
			return null
		var mask := ProgressSave.number(entry[1], 7)
		if mask < 1:
			return null
		copy.eligibility[entry[0]] = mask
	copy.tier_weights = weights
	return copy if copy.is_valid() and not copy.eligibility.is_empty() else null
