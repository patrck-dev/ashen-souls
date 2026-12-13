class_name LabMetrics
extends RefCounted

const LOG_LIMIT := 180
const FIELDS := ["direct", "periodic", "received", "kills", "attacks", "skills",
	"basic_damage", "skill_damage", "summon_damage", "hits", "healing", "absorbed", "summons",
	"survival_seconds", "hit_seconds"]

var combat: ArenaCombat
var units: Dictionary[int, Dictionary] = {}
var events: Array[Dictionary] = []
func _init(arena_combat: ArenaCombat) -> void:
	combat = arena_combat
	combat.unit_added.connect(_register)
	combat.skills.action.connect(_action)
	combat.skills.hit.connect(_hit)


func _register(unit: CombatUnit) -> void:
	var hero := unit as CombatHero
	var key := unit.spawn_id if hero else -unit.spawn_id
	var label := String(hero.loadout.hero_class.id) if hero else "Boss"
	var row := _blank()
	row.merge({"id": key, "class": label, "spawned": combat.elapsed_seconds,
		"owner": hero.summoner_id if hero else 0, "ended": -1.0})
	units[key] = row
	unit.health.resolved.connect(_resolved.bind(unit, key))
	unit.died.connect(func(_unit: CombatUnit) -> void:
		row.ended = combat.elapsed_seconds
		if hero:
			row.hit_seconds = hero.hit_seconds
		_log("removed", key, key, 0.0))


func _blank() -> Dictionary:
	var row := {}
	for field: String in FIELDS:
		row[field] = 0.0
	return row


func _resolved(kind: StringName, amount: float, source: int, unit: CombatUnit, target: int) -> void:
	combat.visuals.number(unit, kind, amount)
	var row := units[target]
	if kind == &"heal":
		_add(source, "healing", amount)
	elif kind == &"absorb":
		_add(source, "absorbed", amount)
	else:
		row.received += amount
		_add(source, "periodic" if kind == &"dot" else "direct", amount)
		if kind == &"basic_damage":
			_add(source, "basic_damage", amount)
			if units.has(source) and units[source].owner != 0:
				_add(int(units[source].owner), "summon_damage", amount)
		elif kind in [&"skill_damage", &"dot"]:
			_add(source, "skill_damage", amount)
		if target < 0 and not unit.health.is_alive():
			_add(source, "kills", 1)
	_log(String(kind), source, target, amount)


func _action(hero: CombatHero, kind: StringName) -> void:
	if kind == &"attack":
		_add(hero.spawn_id, "attacks", 1)
	if kind == &"skill":
		_add(hero.spawn_id, "skills", 1)
	if kind == &"summon":
		_add(hero.spawn_id, "summons", 1)
	_log(String(kind), hero.spawn_id, 0, 0.0)


func _hit(source: int, target: CombatTarget, kind: StringName, amount: float) -> void:
	_add(source, "hits", 1)
	if amount <= 0.0:
		return
	_add(source, "periodic" if kind == &"dot" else "direct", amount)
	_add(source, "basic_damage" if kind == &"basic_damage" else "skill_damage", amount)
	if kind == &"basic_damage" and units.has(source) and units[source].owner != 0:
		_add(int(units[source].owner), "summon_damage", amount)
	if not target.is_targetable():
		_add(source, "kills", 1)
	combat.visuals.number(target, kind, amount)


func _add(key: int, field: String, amount: float) -> void:
	if units.has(key):
		units[key][field] += amount


func _log(kind: String, source: int, target: int, amount: float) -> void:
	if events.size() == LOG_LIMIT:
		events.pop_front()
	events.append({"seconds": combat.elapsed_seconds, "event": kind, "source": source,
		"target": target, "amount": amount})


func report() -> Dictionary:
	var individuals: Dictionary[int, Dictionary] = {}
	var classes: Dictionary[String, Dictionary] = {}
	for key: int in units:
		var row := units[key].duplicate()
		row.survival_seconds = (combat.elapsed_seconds if row.ended < 0.0 else float(row.ended)) - row.spawned
		_damage_rates(row, float(row.survival_seconds))
		individuals[key] = row
	for hero: CombatHero in combat._heroes:
		individuals[hero.spawn_id].hit_seconds = hero.hit_seconds
	for key: int in individuals:
		var row := individuals[key]
		if row.owner != 0:
			continue
		var label: String = row["class"]
		if not classes.has(label):
			classes[label] = _blank()
		for field: String in FIELDS:
			classes[label][field] += row[field]
	for key: int in individuals:
		var row := individuals[key]
		if row.owner == 0 or not individuals.has(row.owner):
			continue
		var owner := individuals[int(row.owner)]
		var summary := classes[String(owner["class"])]
		for field: String in ["direct", "periodic", "kills", "hits"]:
			summary[field] += row[field]
	for row: Dictionary in classes.values():
		_damage_rates(row, combat.elapsed_seconds)
	return {"seed": combat.spawn_seed, "seconds": combat.elapsed_seconds,
		"stagger_protection_damage_reduction": combat.stagger_protection_damage_reduction, "units": individuals,
		"classes": classes, "events": events.duplicate()}



func _damage_rates(row: Dictionary, duration: float) -> void:
	var elapsed := maxf(0.001, duration)
	row.basic_dps = row.basic_damage / elapsed
	row.skill_dps = (row.skill_damage + row.summon_damage) / elapsed
	row.total_damage = row.basic_damage + row.skill_damage + row.summon_damage
	row.total_dps = row.basic_dps + row.skill_dps
	row.dps = row.total_dps
