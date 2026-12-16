class_name AshenGame
extends "res://scripts/session/sanctuary_flow.gd"

const MENU_SCENE := preload("res://scenes/ui/main_menu.tscn")
const LOADING_SCENE := preload("res://scenes/ui/sanctuary_loading.tscn")
const CURSORS := preload("res://scripts/ui/pixel_cursor.gd")
const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")

var _boot_host: Node
var _menu: AshenMainMenu
var _loading: SanctuaryLoading
var _launching := false
var _profile_ready := false


func enter_sanctuary(host: Node) -> void:
	if not is_instance_valid(host) or is_instance_valid(_boot_host):
		return
	_boot_host = host
	_run_context = ArenaCombat.Context.RUN
	DirAccess.make_dir_recursive_absolute(SoulContractProfile.GAME_DIRECTORY)
	(root.get_node("SettingsManager") as AshenSettings).use_game_preferences()
	CURSORS.apply()
	host.tree_exiting.connect(CURSORS.restore, CONNECT_ONE_SHOT)
	_mount_settings(host)
	_loading = LOADING_SCENE.instantiate() as SanctuaryLoading
	host.add_child(_loading)
	_loading.loaded.connect(_enter_loaded_sanctuary)
	_loading.failed.connect(_show_load_error.bind(&"MENU_LOAD_FAILED"))
	_menu = MENU_SCENE.instantiate() as AshenMainMenu
	host.add_child(_menu)
	_menu.play_requested.connect(_play)
	_menu.settings_requested.connect(_open_menu_settings)
	_menu.exit_requested.connect(quit)
	_show_main_menu()
	if "--studio-validate" in OS.get_cmdline_user_args():
		_play.call_deferred()


func _show_main_menu(problem: StringName = &"") -> void:
	if is_instance_valid(_home):
		_home.hide()
	var path := SoulContractProfile.GAME_PATH
	_menu.present(_profile_ready or FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"), problem)


func _open_menu_settings() -> void:
	_settings_return = _menu.settings_button.grab_focus
	_open_settings(false)


func _play() -> void:
	if _launching or _settings.visible:
		return
	if is_instance_valid(_home):
		_menu.hide()
		_render_shop()
		_home.reveal_entry()
		return
	_launching = true
	if not _profile_ready:
		_profile_ready = _profile.open_game()
		if not _profile_ready:
			_show_load_error(_profile.notice)
			return
	_menu.hide()
	_loading.begin(HOME_PATH)


func _show_load_error(problem: StringName) -> void:
	_launching = false
	_show_main_menu(problem)


func _enter_loaded_sanctuary(scene: PackedScene) -> void:
	_launching = false
	_mount_sanctuary(_boot_host, scene)
	_home.enable_main_menu()
	_home.menu_requested.connect(_show_main_menu)
	_home.reveal_entry()
	if "--studio-validate" in OS.get_cmdline_user_args():
		print("GODOT_SMOKE_OK")
