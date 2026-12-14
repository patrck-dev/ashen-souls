extends RefCounted

const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")
const DEFAULT_MILESTONE := 5000
const MILESTONES := {}
const REWARDS := {
	"mushroom_monster": &"tower_vitality",
	"goblin_warrior": &"tower_strength",
	"orc_warrior": &"tower_tempo",
	"goblin_archer": &"tower_reach",
	"skeleton_warrior": &"tower_resistance",
	"werewolf": &"hero_vitality",
	"goblin_assassin": &"tower_strength",
	"kobold_archer": &"tower_tempo",
	"bone_spider": &"tower_reach",
	"goblin_mage": &"tower_resistance",
	"skeleton_dagger_thrower": &"hero_vitality",
	"spiked_toad": &"tower_vitality",
	"skeleton_crawler": &"tower_tempo",
	"skull_crab": &"tower_reach",
	"cursed_scarecrow": &"tower_resistance",
	"skeleton_chain_whipper": &"hero_vitality",
	"coffin_slug": &"tower_vitality",
	"spectral_jellyfish": &"tower_strength",
	"headless_warrior": &"tower_reach",
	"branch_golem": &"tower_resistance",
	"plague_doctor": &"hero_vitality",
	"undead_hound": &"tower_vitality",
	"evil_treant": &"tower_strength",
	"sorcerer": &"tower_tempo",
	"frost_wraith": &"tower_resistance",
	"lantern_wraith": &"hero_vitality",
	"crystal_beast": &"tower_vitality",
	"skeleton_butcher": &"tower_strength",
	"purple_insect_demon": &"tower_tempo",
	"skeletal_bishop": &"tower_reach",
}
const BONUSES := {
	&"tower_vitality": 0.02, &"tower_strength": 0.02, &"tower_tempo": 0.02,
	&"tower_reach": 0.02, &"tower_resistance": 0.02, &"hero_vitality": 0.01,
}

var totals: Dictionary[String, int] = {}
var unlocked: Array[String] = []


static func milestone(id: String) -> int:
	return MILESTONES.get(id, DEFAULT_MILESTONE)


static func eligible(id: String) -> bool:
	if REWARDS.has(id):
		return true
	for species in CATALOG.planned_bosses:
		if species.id == id:
			return true
	return false


func restore(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != 1 or not data.get("totals") is Dictionary \
			or not data.get("unlocked") is Array:
		return false
	for id in data.totals:
		var count := ProgressSave.number(data.totals[id])
		if not id is String or not eligible(id) or count <= 0:
			return false
		totals[id] = count
	for id in data.unlocked:
		if not id is String or not REWARDS.has(id) or not totals.has(id) or id in unlocked:
			return false
		unlocked.append(id)
	return true


func snapshot() -> Dictionary:
	return {"version": 1, "totals": totals.duplicate(), "unlocked": unlocked.duplicate()}


func consolidate(delta: Dictionary) -> bool:
	var candidate := totals.duplicate()
	for id in delta:
		var key := String(id)
		var count := ProgressSave.number(delta[id])
		var updated := int(totals.get(key, 0)) + count
		if count <= 0 or not eligible(key) or ProgressSave.number(updated) < 0:
			return false
		candidate[key] = updated
	totals = candidate
	reconcile()
	return true


func reconcile() -> void:
	for id: String in REWARDS:
		if totals.get(id, 0) >= milestone(id) and id not in unlocked:
			unlocked.append(id)


static func bonuses_for(ids: Array) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	var applied := {}
	for id in ids:
		if not REWARDS.has(id) or applied.has(id):
			continue
		applied[id] = true
		var family: StringName = REWARDS[id]
		result[family] = result.get(family, 0.0) + BONUSES[family]
	result.make_read_only()
	return result
