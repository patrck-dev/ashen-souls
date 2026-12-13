extends SceneTree

const SESSION := preload("res://scenes/session.tscn")


func _initialize() -> void:
	_open_fixture.call_deferred()


func _open_fixture() -> void:
	var fixture_id := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--fixture-id="):
			fixture_id = argument.trim_prefix("--fixture-id=")
	var profile_root := OS.get_environment("ASHEN_FIXTURE_ROOT").replace("\\", "/").simplify_path()
	var data_path := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path()
	if not profile_root.is_absolute_path() or not data_path.begins_with(profile_root.trim_suffix("/") + "/"):
		push_error("Use um ASHEN_FIXTURE_ROOT temporário e direcione os dados da Godot para dentro dele.")
		quit(1)
		return
	var game: GameSession = SESSION.instantiate()
	if not game.enable_transaction_test_profile(fixture_id):
		game.free()
		push_error("Passe --p01-3-test e --fixture-id com 32 caracteres hexadecimais em uma build debug.")
		quit(1)
		return
	print("P01 v4 fixture: ", ProjectSettings.globalize_path(game.save_path))
	print("Settings: ", ProjectSettings.globalize_path(AshenSettings.SAVE_PATH))
	root.add_child(game)
	current_scene = game

