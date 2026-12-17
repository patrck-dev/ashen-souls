class_name AshenGame
extends "res://scripts/session/sanctuary_flow.gd"

const MENU_SCENE := preload("res://scenes/ui/main_menu.tscn")
const LOADING_SCENE := preload("res://scenes/ui/sanctuary_loading.tscn")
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
	_mount_settings(host)
	_settings.progress_reset_requested.connect(_reset_game_progress)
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



func _open_settings(from_pause: bool) -> void:
	_settings.progress_reset_enabled = not from_pause and not _launching \
		and not is_instance_valid(_arena) and not _profile.in_combat
	super(from_pause)


func _reset_game_progress() -> void:
	# Recheck the guard at confirmation; no reset from a live or diagnostic run.
	if _launching or is_instance_valid(_arena) or _profile.in_combat \
			or not _settings.visible or not _settings.progress_reset_enabled:
		_settings.finish_progress_reset(false)
		return
	if SoulContractProfile.reset_game_save() != OK:
		_settings.finish_progress_reset(false)
		return
	# Drop the old profile and views before anything can write the old progress.
	_profile = SoulContractProfile.new()
	_profile_ready = false
	_settings_return = Callable()
	if is_instance_valid(_interface_layer):
		_interface_layer.get_parent().remove_child(_interface_layer)
		_interface_layer.queue_free()
	_interface_layer = null
	_home = null
	_screen = null
	_selected = -1
	_shop_focus = &""
	_hero_class = &"knight"
	_heroes_tier = 0
	_heroes_query = ""
	_tree_focus = &"sanctuary"
	_tree_filter = -1
	_tree_pan = Vector2.ZERO
	_tree_zoom = 1.0
	_relic_selection = &""
	_relic_filter = 0
	_bestiary_selection = &""
	_bestiary_filter = 0
	_bestiary_bosses = false
	_bestiary_before = {}
	_settled = false
	_terminal_attempted = false
	_terminal_cycle = 0
	_settings.finish_progress_reset(true)
	_show_main_menu(&"UI_RESET_PROGRESS_DONE")
