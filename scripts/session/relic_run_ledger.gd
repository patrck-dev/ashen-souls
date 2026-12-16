extends RefCounted

const Relics := preload("res://scripts/session/relic_progress.gd")
const CHANCE := 0.40

var _cycle: int
var _seed: int
var _equipment: Array[StringName]
var _owned: Array[StringName]
var _misses: int
var _planned: Dictionary = {}
var _confirmed: Dictionary = {}
var _cancelled := false


func _init(progress: Relics, run_cycle: int, seed_value: int) -> void:
	_cycle = run_cycle
	_seed = seed_value
	_equipment = progress.equipment()
	_equipment.make_read_only()
	_owned = progress.collection()
	_misses = int(progress.snapshot().misses)


func equipment() -> Array[StringName]:
	return _equipment


func confirmed_receipt() -> Dictionary:
	return _confirmed.duplicate(true)


func stage(journey: CombatJourney, context: ArenaCombat.Context, rng: RandomNumberGenerator = null) -> Dictionary:
	if context not in [ArenaCombat.Context.RUN, ArenaCombat.Context.DIAGNOSTIC] or journey.state != CombatJourney.State.REWARD \
			or journey.paused or not _eligible_encounter(journey) or _cancelled:
		return {}
	if not _planned.is_empty():
		return _planned.duplicate(true) if _matches(journey) else {}
	var pool := Relics.Catalog.ids()
	for id in _owned:
		pool.erase(id)
	if pool.is_empty():
		return {}
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = hash([_seed, _cycle, journey.boss_id, "relic"])
	var won := _owned.is_empty() or _misses >= Relics.MAX_MISSES or rng.randf() < CHANCE
	var id: StringName = pool[rng.randi_range(0, pool.size() - 1)] if won else &""
	_planned = {"cycle": _cycle, "chest": journey.boss_id, "boss": GreaterBossSpec.IDS[journey.greater_index],
		"id": id, "misses": 0 if won else _misses + 1}
	return _planned.duplicate(true)


func confirm(journey: CombatJourney, context: ArenaCombat.Context) -> bool:
	if context not in [ArenaCombat.Context.RUN, ArenaCombat.Context.DIAGNOSTIC] or _cancelled or not _confirmed.is_empty() \
			or journey.paused or not _matches(journey) \
			or journey.state not in [CombatJourney.State.REWARD_CHOICES, CombatJourney.State.TRANSITION]:
		return false
	_confirmed = _planned.duplicate(true)
	return true


func cancel(chest_id: int) -> void:
	if _confirmed.is_empty() and _planned.get("chest", 0) == chest_id:
		_cancelled = true


static func _eligible_encounter(journey: CombatJourney) -> bool:
	return journey.depth_index == 2 and journey.has_boss_chest() and journey.boss_fallen \
		and journey.boss_id > 0 and journey.greater_index >= 0 and journey.greater_index < GreaterBossSpec.IDS.size()


func _matches(journey: CombatJourney) -> bool:
	return not _planned.is_empty() and _eligible_encounter(journey) \
		and _planned.chest == journey.boss_id and _planned.boss == GreaterBossSpec.IDS[journey.greater_index]
