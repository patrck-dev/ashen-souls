extends SceneTree

const Arena := preload("res://scenes/arena.tscn")
const Capture := preload("res://scripts/combat/lab_performance_capture.gd")


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var arena := Arena.instantiate() as AshenArena
	arena.auto_start = false
	root.add_child(arena)
	var combat := arena.combat
	combat.configure_population(PackedVector2Array([Vector2(450, 250), Vector2(474, 250)]), 2, true)
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)

	# Synthetic wall timestamps exercise the sampler without claiming real FPS.
	var capture := Capture.new()
	var initial_usec := 1000000
	capture.begin({"preload_snapshot": Capture.snapshot(combat)}, initial_usec)
	assert(capture.status() == "warming_up" and capture.running())
	assert(not capture.tick(combat, true, initial_usec + 9999999))
	assert(capture.status() == "warming_up")
	assert(not capture.tick(combat, true, initial_usec + 10000000))
	assert(capture.status() == "measuring")

	for second in range(1, 61):
		var completed := capture.tick(combat, true, initial_usec + (10 + second) * 1000000)
		assert(completed == (second == 60))
	var result := capture.report()
	assert(result.status == "completed" and result.full_60_second_window and not capture.running())
	assert(result.process_frames == 60 and result.wall_seconds == 60.0)
	assert(result.alive_common_count == {"min": 2, "mean": 2.0, "max": 2})
	assert(result.frames_at_common_target == 0 and not result.all_sampled_frames_at_common_target)
	assert(not result.graphical_samples and result.fps_average == null and result.frame_ms_p95 == null)
	assert(Capture._percentile(PackedFloat32Array([8.0, 10.0, 16.0, 33.0]), 0.95) == 33.0)

	capture.record_reset(combat)
	assert(capture.report().snapshots.reset_delta_from_preload.common_count == 0)
	capture.begin({}, initial_usec)
	assert(capture.tick(combat, false, initial_usec + 1000))
	assert(capture.status() == "interrupted" and not capture.report().full_60_second_window)
	print("GODOT_LAB_PERFORMANCE_CAPTURE_OK")
	quit()
