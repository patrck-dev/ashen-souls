extends RefCounted

const WARMUP_SECONDS := 10.0
const MEASUREMENT_SECONDS := 60.0
const TARGET_COMMONS := 500
const MAX_FRAME_SAMPLES := 65536
const MIB := 1048576.0

var _phase := "idle"
var _reason := ""
var _configuration: Dictionary = {}
var _environment: Dictionary = {}
var _phase_start: int
var _last_tick: int
var _last_monitor: int
var _frames := PackedFloat32Array()
var _frame_count: int
var _frames_over_33_ms: int
var _peak_ms: float
var _interval_peak_ms: float
var _frames_at_target: int
var _frames_at_hero_target: int
var _target_commons := TARGET_COMMONS
var _target_heroes := 0
var _live_min := -1
var _live_max: int
var _hero_min := -1
var _hero_max: int
var _elapsed_weighted_live: float
var _elapsed_weighted_heroes: float
var _simulation_start: float
var _simulation_end: float
var _drawn_start: int
var _drawn_frames: int
var _headless: bool
var _fixed_fps_flag: bool
var _window_size: Vector2i
var _start_snapshot: Dictionary = {}
var _last_snapshot: Dictionary = {}
var _reset_snapshot: Dictionary = {}
var _monitor_series: Array[Dictionary] = []
var _activity_peaks := {"ashes": 0, "summons": 0, "projectiles": 0, "persistent_areas": 0}


func begin(configuration: Dictionary, now_usec := Time.get_ticks_usec()) -> void:
	_configuration = configuration.duplicate(true)
	_target_commons = int(configuration.get("target_common_alive", TARGET_COMMONS))
	_target_heroes = int(configuration.get("target_recruited_alive", 0))
	_headless = DisplayServer.get_name() == "headless"
	_fixed_fps_flag = "--fixed-fps" in OS.get_cmdline_args()
	_window_size = DisplayServer.window_get_size()
	_environment = _environment_snapshot()
	_phase = "warming_up"
	_reason = ""
	_phase_start = now_usec
	_last_tick = now_usec
	_last_monitor = now_usec
	_frames.clear()
	_frame_count = 0
	_frames_over_33_ms = 0
	_peak_ms = 0.0
	_interval_peak_ms = 0.0
	_frames_at_target = 0
	_frames_at_hero_target = 0
	_live_min = -1
	_live_max = 0
	_hero_min = -1
	_hero_max = 0
	_elapsed_weighted_live = 0.0
	_elapsed_weighted_heroes = 0.0
	_simulation_start = 0.0
	_simulation_end = 0.0
	_drawn_start = 0
	_drawn_frames = 0
	_start_snapshot.clear()
	_last_snapshot.clear()
	_reset_snapshot.clear()
	_monitor_series.clear()
	_activity_peaks = {"ashes": 0, "summons": 0, "projectiles": 0, "persistent_areas": 0}


func status() -> String:
	return _phase


func running() -> bool:
	return _phase in ["warming_up", "measuring"]


func elapsed_seconds() -> float:
	return float(_last_tick - _phase_start) / 1000000.0


## Records intervals between live process frames. No rendering/physics settings are changed.
func tick(combat: ArenaCombat, measuring_eligible: bool, now_usec := Time.get_ticks_usec()) -> bool:
	if not running():
		return false
	if not is_instance_valid(combat) or not combat.running:
		if is_instance_valid(combat) and not _start_snapshot.is_empty():
			_append_monitor(combat)
		interrupt("Combat stopped.")
		return true
	if not measuring_eligible or DisplayServer.window_get_size() != _window_size:
		interrupt("Window focus, playback or scenario settings changed.")
		return true
	if now_usec <= _last_tick:
		return false
	var interval := float(now_usec - _last_tick) / 1000000.0
	_last_tick = now_usec
	if _phase == "warming_up":
		if elapsed_seconds() >= WARMUP_SECONDS:
			_start_window(combat)
		return false
	_sample_frame(combat, interval)
	var window_complete := elapsed_seconds() >= MEASUREMENT_SECONDS
	if window_complete or now_usec - _last_monitor >= 1000000:
		_last_monitor = now_usec
		_append_monitor(combat)
	if not window_complete:
		return false
	_phase = "completed"
	return true


func interrupt(reason: String) -> void:
	if running():
		_reason = reason
		_phase = "interrupted"


func record_reset(combat: ArenaCombat) -> void:
	_reset_snapshot = snapshot(combat)


func _start_window(combat: ArenaCombat) -> void:
	_phase = "measuring"
	_phase_start = _last_tick
	_last_monitor = _last_tick
	_simulation_start = combat.elapsed_seconds
	_simulation_end = _simulation_start
	_drawn_start = Engine.get_frames_drawn()
	_append_monitor(combat)
	_start_snapshot = _last_snapshot


func _sample_frame(combat: ArenaCombat, interval: float) -> void:
	var frame_ms := interval * 1000.0
	_frame_count += 1
	if _frames.size() < MAX_FRAME_SAMPLES:
		_frames.append(frame_ms)
	_peak_ms = maxf(_peak_ms, frame_ms)
	_interval_peak_ms = maxf(_interval_peak_ms, frame_ms)
	_frames_over_33_ms += int(frame_ms > 33.3)
	_drawn_frames = Engine.get_frames_drawn() - _drawn_start
	_simulation_end = combat.elapsed_seconds
	var alive := combat.lightweight_enemies.count()
	var heroes := 0
	var summons := 0
	for hero: CombatHero in combat._heroes:
		if hero.is_targetable():
			if hero.summoner_id == 0:
				heroes += 1
			else:
				summons += 1
	_live_min = alive if _live_min < 0 else mini(_live_min, alive)
	_hero_min = heroes if _hero_min < 0 else mini(_hero_min, heroes)
	_live_max = maxi(_live_max, alive)
	_hero_max = maxi(_hero_max, heroes)
	_elapsed_weighted_live += alive * interval
	_elapsed_weighted_heroes += heroes * interval
	_frames_at_target += int(alive == _target_commons)
	_frames_at_hero_target += int(heroes == _target_heroes)
	_activity_peaks.ashes = maxi(_activity_peaks.ashes, combat.crystals.active_count())
	_activity_peaks.summons = maxi(_activity_peaks.summons, summons)
	_activity_peaks.projectiles = maxi(_activity_peaks.projectiles, combat.projectiles_layer.get_child_count())
	_activity_peaks.persistent_areas = maxi(_activity_peaks.persistent_areas, combat.skills.persistent_areas.active.size())


func _append_monitor(combat: ArenaCombat) -> void:
	_last_snapshot = snapshot(combat)
	_last_snapshot.wall_seconds = elapsed_seconds()
	_last_snapshot.process_frames_since_start = _frame_count
	_last_snapshot.rendered_frames_since_start = _drawn_frames
	_last_snapshot.process_interval_peak_ms = _nonzero(_interval_peak_ms)
	_interval_peak_ms = 0.0
	_monitor_series.append(_last_snapshot)


func report() -> Dictionary:
	var unavailable: Variant = null
	var wall := elapsed_seconds() if not _start_snapshot.is_empty() else 0.0
	var full_buffer := _frames.size() == _frame_count
	var ordered := _frames.duplicate()
	ordered.sort()
	var simulation := _simulation_end - _simulation_start
	var graphically_sampled := not _headless and not _fixed_fps_flag and _drawn_frames > 0
	var render_interval_match := graphically_sampled and absi(_drawn_frames - _frame_count) <= 1
	var full_duration := _phase == "completed" and wall >= MEASUREMENT_SECONDS
	var workload_observed := _hero_min > 0 and _activity_peaks.values().all(func(value: int) -> bool: return value > 0)
	return {
		"status": _phase, "interruption": _reason, "environment": _environment,
		"setup": _configuration, "warmup_seconds_requested": WARMUP_SECONDS,
		"window_seconds_requested": MEASUREMENT_SECONDS, "wall_seconds": wall,
		"simulation_seconds": maxf(0.0, simulation),
		"simulation_to_wall_ratio": simulation / wall if wall > 0.0 else unavailable,
		"graphical_samples": graphically_sampled, "rendered_frames": _drawn_frames,
		"process_frames": _frame_count, "frame_timer": "Monotonic intervals between process frames",
		"frame_intervals_match_render_count": render_interval_match,
		"fps_average": _drawn_frames / wall if graphically_sampled and wall > 0.0 else unavailable,
		"frame_ms_p95": _percentile(ordered, 0.95) if full_buffer and render_interval_match else unavailable,
		"frame_ms_p99": _percentile(ordered, 0.99) if full_buffer and render_interval_match else unavailable,
		"frame_ms_peak": _peak_ms if render_interval_match else unavailable,
		"frames_over_33_3_ms": _frames_over_33_ms if render_interval_match else unavailable,
		"long_stall_over_500_ms": render_interval_match and _peak_ms > 500.0,
		"frame_buffer_overflow": not full_buffer,
		"alive_common_count": _count_summary(_live_min, _live_max, _elapsed_weighted_live, wall),
		"alive_recruited_count": _count_summary(_hero_min, _hero_max, _elapsed_weighted_heroes, wall),
		"frames_at_common_target": _frames_at_target,
		"fraction_at_common_target": float(_frames_at_target) / _frame_count if _frame_count > 0 else unavailable,
		"frames_at_recruited_target": _frames_at_hero_target if _target_heroes > 0 else unavailable,
		"all_sampled_frames_at_recruited_target": _frame_count > 0 and _frames_at_hero_target == _frame_count
			if _target_heroes > 0 else unavailable,
		"observed_combat_activity_peaks": _activity_peaks,
		"full_60_second_window": full_duration,
		"all_sampled_frames_at_common_target": _frame_count > 0 and _frames_at_target == _frame_count,
		"all_sampled_workloads_seen": workload_observed,
		"snapshots": {"window_start": _start_snapshot, "window_end": _last_snapshot,
			"after_reset": _reset_snapshot, "reset_delta_from_preload": _reset_deltas()},
		"roughly_one_second_monitor_samples": _monitor_series,
	}


func _reset_deltas() -> Dictionary:
	var preload_snapshot: Dictionary = _configuration.get("preload_snapshot", {})
	var differences := {}
	for key in ["common_count", "recruited_count", "ashes", "summons", "projectiles", "persistent_areas",
			"enemy_fades", "combat_cues",
			"objects", "nodes", "orphan_nodes", "static_memory_mib"]:
		var before: Variant = preload_snapshot.get(key)
		var after: Variant = _reset_snapshot.get(key)
		if before != null and after != null:
			differences[key] = after - before
	return differences


static func _count_summary(low: int, high: int, weighted: float, seconds: float) -> Dictionary:
	if low < 0 or seconds <= 0.0:
		return {"min": null, "mean": null, "max": null}
	return {"min": low, "mean": weighted / seconds, "max": high}


static func _percentile(sorted: PackedFloat32Array, quantile: float) -> Variant:
	if sorted.is_empty():
		return null
	return sorted[clampi(ceili(sorted.size() * quantile) - 1, 0, sorted.size() - 1)]


static func _nonzero(value: float) -> Variant:
	if value > 0.0:
		return value
	return null


static func snapshot(combat: ArenaCombat) -> Dictionary:
	var result := {
		"static_memory_mib": _nonzero(Performance.get_monitor(Performance.MEMORY_STATIC) / MIB),
		"video_memory_mib": _nonzero(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MIB),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"last_process_ms": _nonzero(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"last_physics_ms": _nonzero(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0),
		"last_draw_calls": _nonzero(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"collision_pairs_2d": int(Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS)),
	}
	if not is_instance_valid(combat) or combat.lightweight_enemies == null:
		return result
	var group := combat.lightweight_enemies
	var tower := combat.arena.tower
	var recruited := combat.living_heroes().size()
	result.merge({
		"combat_seconds": combat.elapsed_seconds, "common_count": group.count(),
		"common_deaths": group.deaths, "common_hits_caused": group.hits_caused,
		"common_hits_received": group.hits_received,
		"recruited_count": recruited, "recruited_deaths": combat._hero_deaths,
		"summons": combat._heroes.size() - recruited, "ashes": combat.crystals.active_count(),
		"projectiles": combat.projectiles_layer.get_child_count(),
		"persistent_areas": combat.skills.persistent_areas.active.size(),
		"enemy_fades": combat.death_effects.active_enemy_fades(),
		"combat_cues": combat.visuals._cues.size() if is_instance_valid(combat.visuals) else 0,
		"tower_hp": tower.health.current if is_instance_valid(tower) else 0.0,
		"viewport_logical": str(combat.get_viewport().get_visible_rect().size),
	})
	return result


func _environment_snapshot() -> Dictionary:
	var unavailable: Variant = null
	return {
		"godot": Engine.get_version_info().get("string", ""), "debug_build": OS.is_debug_build(),
		"os": OS.get_name(), "os_version": OS.get_version(), "cpu": OS.get_processor_name(),
		"logical_cores": OS.get_processor_count(), "physical_memory_mib": _nonzero(float(OS.get_memory_info().get("physical", -1)) / MIB),
		"gpu": RenderingServer.get_video_adapter_name(),
		"graphics_api": RenderingServer.get_video_adapter_api_version(),
		"display_server": DisplayServer.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"graphics_driver": RenderingServer.get_current_rendering_driver_name(),
		"window_px": [_window_size.x, _window_size.y],
		"screen_hz": DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()) if not _headless else unavailable,
		"vsync_mode": DisplayServer.window_get_vsync_mode() if not _headless else unavailable,
		"max_fps_setting": Engine.max_fps, "time_scale": Engine.time_scale,
		"physics_hz": Engine.physics_ticks_per_second, "fixed_fps_argument_detected": _fixed_fps_flag,
	}
