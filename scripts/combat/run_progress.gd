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
		return _kills.size()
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
var _finished_level: int


func record_kill(spawn_id: int) -> bool:
	if outcome != Outcome.ACTIVE or spawn_id <= 0 or _kills.has(spawn_id):
		return false
	_kills[spawn_id] = true
	boss_defeated = boss_defeated or spawn_id == boss_spawn_id
	return true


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
