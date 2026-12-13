class_name RunProgress
extends Node

signal finished(outcome: Outcome)

enum Outcome { ACTIVE, VICTORY, DEFEAT }

const LEVEL_TWO_THRESHOLD: int = 20
const BOSS_THRESHOLD: int = 50

var collected_crystals: int
var mastery_points: int
var enemy_kills: int:
	get:
		return _enemy_kills
var level: int:
	get:
		if outcome != Outcome.ACTIVE:
			return _finished_level
		if mastery_points >= BOSS_THRESHOLD:
			return 3
		return 2 if mastery_points >= LEVEL_TWO_THRESHOLD else 1
var boss_spawn_id: int
var boss_defeated: bool
var outcome: Outcome = Outcome.ACTIVE
var _kills: Dictionary[int, bool] = {}
var _enemy_kills: int
var _species_kills: Dictionary[StringName, int] = {}
var _finished_level: int


func record_kill(spawn_id: int, eligible_species: StringName = &"", counts_for_run := true) -> bool:
	if outcome != Outcome.ACTIVE or spawn_id <= 0 or _kills.has(spawn_id):
		return false
	_kills[spawn_id] = true
	if counts_for_run:
		_enemy_kills += 1
		boss_defeated = boss_defeated or spawn_id == boss_spawn_id
	if not eligible_species.is_empty():
		_species_kills[eligible_species] = _species_kills.get(eligible_species, 0) + 1
	return true


func species_kill_snapshot() -> Dictionary[StringName, int]:
	return _species_kills.duplicate()


func collect_crystal(value: int) -> void:
	collected_crystals += 1
	mastery_points += value


func resolve(tower_alive: bool) -> void:
	if outcome != Outcome.ACTIVE:
		return
	_finished_level = level
	if not tower_alive:
		outcome = Outcome.DEFEAT
	elif boss_defeated:
		outcome = Outcome.VICTORY
	else:
		return
	finished.emit(outcome)
