extends "res://scripts/ui/journey_presentation.gd"

var _sample_depth := -1
var _sample_phase := -1
var _next_sample := 60
var _common_kills: int
var _peak_commons: int


func _initialize() -> void:
	_open_slice.call_deferred()


func _open_slice() -> void:
	var arena: AshenArena = (load(ARENA_PATH) as PackedScene).instantiate()
	var start_depth := 1
	var arguments := OS.get_cmdline_user_args()
	for argument in arguments:
		if argument.begins_with("--depth="):
			var value := argument.trim_prefix("--depth=")
			if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > CombatJourney.DEPTH_COUNT:
				push_error("P03.2: --depth=1..5")
				arena.free()
				quit(1)
				return
			start_depth = value.to_int()
		elif argument.begins_with("--seed=") and argument.trim_prefix("--seed=").is_valid_int():
			arena.get_node("Combat").spawn_seed = argument.trim_prefix("--seed=").to_int()
	_journey = prepare(arena, start_depth)
	_journey.use_lesser_bosses = true
	root.add_child(arena)
	current_scene = arena
	arena.get_node("CombatFeedback/RunProgress").hide()
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	for argument in OS.get_cmdline_user_args():
		if argument in ["--locale=en", "--locale=pt_BR"]:
			TranslationServer.set_locale(argument.trim_prefix("--locale="))

	_attach_journey_hud(arena)
	if "--sample" in arguments:
		arena.combat.enemy_died.connect(_count_sample_kill)
		arena.combat.lightweight_enemies.enemy_added.connect(_track_sample_peak.bind(arena.combat))
		process_frame.connect(_sample.bind(arena.combat))


func _count_sample_kill(_id: int, _species: StringName, kind: EnemySpecies.Kind,
		_context: ArenaCombat.Context) -> void:
	if kind == EnemySpecies.Kind.COMMON:
		_common_kills += 1


func _track_sample_peak(_enemy: Node, combat: ArenaCombat) -> void:
	_peak_commons = maxi(_peak_commons, combat.lightweight_enemies.count())


func _sample(combat: ArenaCombat) -> void:
	var current_count := combat.lightweight_enemies.count()
	if _sample_depth != _journey.depth_index:
		_sample_depth = _journey.depth_index
		_next_sample = 60
		_common_kills = 0
		_peak_commons = current_count
	var phase := _journey.state
	var reached_mark := _journey.horde_seconds >= _next_sample - 0.000001
	if reached_mark or phase != _sample_phase:
		var tower_hp := combat.arena.tower.health.current if is_instance_valid(combat.arena.tower) else 0.0
		print("P03_SAMPLE seed=%d depth=%d phase=%s horde=%.2f combat=%.2f alive=%d peak=%d kills=%d tower=%.2f hero_losses=%d" % [
			combat.spawn_seed, _sample_depth + 1, CombatJourney.State.keys()[phase],
			_journey.horde_seconds, _journey.combat_seconds, current_count, _peak_commons,
			_common_kills, tower_hp, combat._hero_deaths])
		if reached_mark:
			_next_sample += 60
	_sample_phase = phase
