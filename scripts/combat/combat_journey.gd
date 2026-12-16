class_name CombatJourney
extends RefCounted

signal depth_changed(previous_index: int)

enum State { PREPARATION, HORDE, BOSS, REWARD, TRANSITION, ENDED, REWARD_CHOICES }
enum Ending { NONE, DEFEAT, SLICE_COMPLETE, VICTORY }

const DEPTH_COUNT := 5
const BOSS_RETRY_INTERVAL := 0.25

var state := State.PREPARATION
var ending := Ending.NONE
var depth_index := 0
var combat_seconds := 0.0
var horde_seconds := 0.0
var has_emitted_horde := false
var transition_seconds := 10.0
var ranged_projectile_speed := 180.0
var boss_id := 0
var boss_fallen := false
var use_lesser_bosses := false
var use_boss_chests := false
var use_demon_lord := false
var lesser_index := -1
var greater_index := -1
var supreme_index := -1
var boss_arrival_seconds := 2.0
var _lesser_remaining: Array[int] = [0, 1, 2]
var _lesser_rng := RandomNumberGenerator.new()
var paused := false
var choice_blocked := false
var depths: Array[JourneyDepth]
var _remaining := 0.0


func current_depth() -> JourneyDepth:
	return depths[depth_index]


func seed_boss_selection(seed_value: int) -> void:
	_lesser_rng.seed = seed_value ^ 0x4c455353


func begin() -> void:
	if state == State.PREPARATION:
		_enter_horde()


func active() -> bool:
	return not choice_blocked and state != State.REWARD_CHOICES and can_offer_choice()


func can_offer_choice() -> bool:
	return not paused and state in [State.HORDE, State.BOSS, State.TRANSITION, State.REWARD_CHOICES]


func confirm_reward() -> void:
	if not paused and state == State.REWARD and not has_boss_chest():
		_begin_transition()


func begin_reward_choices() -> void:
	if not paused and state == State.REWARD and has_boss_chest():
		state = State.REWARD_CHOICES


func has_boss_chest() -> bool:
	return use_boss_chests and use_lesser_bosses and depth_index < DEPTH_COUNT - 1


func is_final_encounter() -> bool:
	return use_demon_lord and depth_index == DEPTH_COUNT - 1


func final_boss_fallen() -> bool:
	return state == State.BOSS and is_final_encounter() and boss_fallen


func finish_reward_choices() -> void:
	if state == State.REWARD_CHOICES and not choice_blocked:
		_begin_transition()


func _begin_transition() -> void:
	state = State.TRANSITION
	_remaining = transition_seconds


func defeat() -> void:
	if state != State.ENDED:
		state = State.ENDED
		ending = Ending.DEFEAT


func advance(delta: float, emit_group: Callable, spawn_boss: Callable) -> void:
	if not active():
		return
	combat_seconds += delta
	if state == State.BOSS and boss_fallen:
		if is_final_encounter():
			state = State.ENDED
			ending = Ending.VICTORY
		else:
			state = State.REWARD
		return
	_remaining -= delta
	match state:
		State.HORDE:
			var config := current_depth()
			horde_seconds = minf(config.horde_seconds, horde_seconds + delta)
			if horde_seconds >= config.horde_seconds - 0.000001:
				horde_seconds = config.horde_seconds
				state = State.BOSS
				_remaining = 0.0
				if use_lesser_bosses and depth_index < 2 and not _lesser_remaining.is_empty():
					var index := _lesser_rng.randi_range(0, _lesser_remaining.size() - 1)
					lesser_index = _lesser_remaining.pop_at(index)
					_remaining = boss_arrival_seconds
				elif use_lesser_bosses and depth_index == 2:
					greater_index = _lesser_rng.randi_range(0, GreaterBossSpec.IDS.size() - 1)
					_remaining = boss_arrival_seconds
				elif use_lesser_bosses and depth_index == 3:
					supreme_index = _lesser_rng.randi_range(0, SupremeBossSpec.IDS.size() - 1)
					_remaining = boss_arrival_seconds
				elif is_final_encounter():
					_remaining = boss_arrival_seconds
				_try_spawn_boss(spawn_boss)
			elif _remaining <= 0.000001:
				_remaining = config.interval_at(horde_seconds)
				emit_group.call(config, horde_seconds)
		State.BOSS:
			_try_spawn_boss(spawn_boss)
		State.TRANSITION:
			if _remaining <= 0.000001:
				if depth_index + 1 < depths.size() and depths[depth_index + 1] != null:
					depth_index += 1
					_enter_horde()
					depth_changed.emit(depth_index - 1)
				else:
					_complete_slice()


func _try_spawn_boss(spawn_boss: Callable) -> void:
	if boss_id == 0 and _remaining <= 0.000001:
		boss_id = spawn_boss.call()
		_remaining = BOSS_RETRY_INTERVAL


func _enter_horde() -> void:
	state = State.HORDE
	horde_seconds = 0.0
	boss_id = 0
	lesser_index = -1
	greater_index = -1
	supreme_index = -1
	boss_fallen = false
	_remaining = current_depth().interval_at(0.0)


func _complete_slice() -> void:
	state = State.ENDED
	ending = Ending.SLICE_COMPLETE
