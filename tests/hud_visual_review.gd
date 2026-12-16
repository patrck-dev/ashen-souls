extends "res://scripts/session/ashen_game.gd"


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	if not SoulContractProfile.has_isolated_root() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	await preload("res://tests/sanctuary_test_entry.gd").play(self)
	_home.offers.get_child(0).pressed.emit()
	_home.acquire.pressed.emit()
	_home.actions[&"SANCTUARY_BATTLE"].pressed.emit()
	_screen.fight_button.pressed.emit()
	var failed := false
	var speed := _arena.get_node("CombatFeedback/RunSpeed") as Control
	var fps := _arena.get_node("FPSOverlay/Label") as Control
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i.ZERO
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		root.size = size
		for frame in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var directory := OS.get_environment("ASHEN_HUD_REVIEW")
		failed = failed or image.get_size() != size
		if not directory.is_empty():
			failed = failed or image.save_png(directory.path_join("hud-%dx%d.png" % [size.x, size.y])) != OK
		var bounds := root.get_visible_rect()
		var top := (_run_hud.get_node("%Top") as Control).get_global_rect()
		var soul := (_run_hud.get_node("%SoulBar") as Control).get_global_rect()
		var encounter := (_run_hud.get_node("%Encounter") as Control).get_global_rect()
		var pause_button := _run_hud.pause_button.get_global_rect()
		failed = failed or not top.encloses(soul) or absf(soul.get_center().x - bounds.get_center().x) > 1.0
		failed = failed or encounter.end.x >= soul.position.x or soul.end.x >= pause_button.position.x
		failed = failed or speed.get_global_rect().intersects(fps.get_global_rect())
		var line := "%dx%d" % [size.x, size.y]
		for control: Control in [_run_hud.get_node("%Top"), _run_hud.get_node("%SoulBar"),
				_run_hud.get_node("TowerFrame"), speed, fps]:
			var box := control.get_global_rect()
			line += " | %s %.0fx%.0f" % [control.name, box.size.x, box.size.y]
			failed = failed or not bounds.grow(0.5).encloses(box)
		print(line)
	if not failed:
		print("GODOT_HUD_VISUAL_OK")
	quit(int(failed))
