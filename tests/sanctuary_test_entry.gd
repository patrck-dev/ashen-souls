extends RefCounted


static func play(game: AshenGame) -> void:
	game.change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	while not is_instance_valid(game._menu):
		await game.process_frame
	game._menu.play_button.pressed.emit()
	while not is_instance_valid(game._home) and not game._menu.visible:
		await game.process_frame
