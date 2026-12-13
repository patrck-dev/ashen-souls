class_name JourneyDepth
extends Resource

## Parâmetros de emissão do diagnóstico. A ficha da espécie pertence ao catálogo.
@export_range(1.0, 600.0) var horde_seconds := 240.0
@export var initial_interval := 6.0
@export var final_interval := 4.75
@export var initial_budget := 1
@export var final_budget := 4
@export var initial_group_limit := 1
@export var final_group_limit := 2
@export var common_capacity := 16
@export var lower_new_level := 1
@export var pool: Array[EnemySpecies]
## Pesos interpolados em marcos uniformes. X = secundários, Y = nível novo baixo, Z = novo alto.
@export var weights := PackedVector3Array([
	Vector3(3, 2, 0), Vector3(2, 5, 1), Vector3(1, 4, 4), Vector3(1, 2, 6),
])
## Índices dos lados em AshenArena.SPAWN_DIRECTIONS.
@export var spawn_sides := PackedInt32Array([0, 1, 2, 3])


func interval_at(horde_elapsed: float) -> float:
	return maxf(0.1, lerpf(initial_interval, final_interval, _fraction(horde_elapsed)))


func emit_group(horde_elapsed: float, live_count: int, rng: RandomNumberGenerator,
		spawn_common: Callable) -> void:
	var fraction := _fraction(horde_elapsed)
	var budget := roundi(lerpf(initial_budget, final_budget, fraction))
	var slots := mini(roundi(lerpf(initial_group_limit, final_group_limit, fraction)),
		common_capacity - live_count)
	if slots <= 0 or spawn_sides.is_empty() or weights.is_empty():
		return
	var phase := fraction * (weights.size() - 1)
	var lower := floori(phase)
	var selected_weights := weights[lower].lerp(weights[mini(lower + 1, weights.size() - 1)], phase - lower)
	for slot in slots:
		var candidates: Array[EnemySpecies] = []
		var cumulative := PackedFloat32Array()
		var total := 0.0
		for species in pool:
			if species.threat_cost <= 0 or species.threat_cost > budget:
				continue
			var bucket := clampi(species.catalog_level - lower_new_level + 1, 0, 2)
			var weight := selected_weights[bucket]
			if weight > 0.0:
				total += weight
				candidates.append(species)
				cumulative.append(total)
		if candidates.is_empty():
			return
		var roll := rng.randf() * total
		var choice := candidates[mini(cumulative.bsearch(roll, false), candidates.size() - 1)]
		if spawn_common.call(choice, spawn_sides):
			budget -= choice.threat_cost


func _fraction(horde_elapsed: float) -> float:
	return clampf(horde_elapsed / horde_seconds, 0.0, 1.0)
