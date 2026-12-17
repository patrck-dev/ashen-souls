class_name AshenGame
extends "res://scripts/session/sanctuary_flow.gd"

const COVER_COLOR := Color(0.067, 0.063, 0.061, 1.0)
const MIN_LOADING_MS := 1500
const FADE_SECONDS := 0.24

var _boot_host: Node
var _menu: AshenMainMenu
var _launching := false
var _profile_ready := false
var _cover_layer: CanvasLayer
var _cover: ColorRect


func enter_sanctuary(host: Node) -> void:
	if not is_instance_valid(host) or is_instance_valid(_boot_host):
		return
	_boot_host = host
	_run_context = ArenaCombat.Context.RUN
	_make_cover(true)
	DirAccess.make_dir_recursive_absolute(SoulContractProfile.GAME_DIRECTORY)
	(root.get_node("SettingsManager") as AshenSettings).use_game_preferences()
	_mount_settings(host)
	_settings.progress_reset_requested.connect(_reset_game_progress)
	_rebuild_lobby()


func _make_cover(splash: bool) -> void:
	_cover_layer = CanvasLayer.new()
	_cover_layer.layer = 20
	_cover_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_boot_host.add_child(_cover_layer)
	_cover = ColorRect.new()
	_cover.color = COVER_COLOR
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover_layer.add_child(_cover)
	if splash:
		var logo := TextureRect.new()
		logo.texture = load(ProjectSettings.get_setting("application/boot_splash/image")) as Texture2D
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_cover.add_child(logo)


func _rebuild_lobby() -> void:
	if _launching:
		return
	_launching = true
	if not is_instance_valid(_cover_layer):
		_make_cover(false)
	if is_instance_valid(_menu):
		_menu.queue_free()
		_menu = null
	if not _profile_ready:
		_profile_ready = _profile.open_game()
		if not _profile_ready:
			_show_load_error(_profile.notice)
			return

	var loading := (load("res://scenes/ui/sanctuary_loading.tscn") as PackedScene).instantiate() as SanctuaryLoading
	_cover_layer.add_child(loading)
	_cover_layer.move_child(_cover, _cover_layer.get_child_count() - 1)
	loading.begin(LOBBY_PATHS)
	var state := loading.poll()
	var loading_started := -1
	var rendered := DisplayServer.get_name() != "headless"
	if rendered and state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		loading.show()
		loading_started = Time.get_ticks_msec()
		_fade_out(_cover)
	while state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
		state = loading.poll()
	if state != ResourceLoader.THREAD_LOAD_LOADED:
		_show_load_error(&"MENU_LOAD_FAILED")
		return

	_mount_sanctuary(_boot_host, loading.take_resources())
	_interface_layer.process_mode = Node.PROCESS_MODE_DISABLED
	_home.hide()
	_tab_header.hide()
	# Submit each full tab behind the cover before exposing navigation.
	if rendered:
		for view: Control in _tabs.values():
			view.show()
			await process_frame
			view.hide()
	_home.show()
	_tab_header.show()
	loading.finish()
	while loading_started >= 0 and Time.get_ticks_msec() - loading_started < MIN_LOADING_MS:
		await process_frame
	if loading_started >= 0:
		await _fade_out(loading).finished
	elif rendered:
		await _fade_out(_cover).finished
	_clear_cover()
	_interface_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_home.focus_action(_shop_focus)
	if root.gui_get_focus_owner() == null:
		(_tab_buttons[_tab_id] as Button).grab_focus()
	_launching = false
	if "--studio-validate" in OS.get_cmdline_user_args():
		print("GODOT_SMOKE_OK")


func _fade_out(surface: Control) -> Tween:
	var fade := surface.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(surface, "modulate:a", 0.0, FADE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return fade


func _clear_cover() -> void:
	_cover_layer.queue_free()
	_cover_layer = null
	_cover = null


func _show_load_error(problem: StringName) -> void:
	_menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as AshenMainMenu
	_boot_host.add_child(_menu)
	_menu.play_requested.connect(_rebuild_lobby)
	_menu.settings_requested.connect(_open_menu_settings)
	_menu.exit_requested.connect(quit)
	var path := SoulContractProfile.GAME_PATH
	_menu.present(_profile_ready or FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"), problem)
	_clear_cover()
	_launching = false


func _open_menu_settings() -> void:
	_settings_return = _menu.settings_button.grab_focus
	_open_settings(false)


func _open_settings(from_pause: bool) -> void:
	_settings.progress_reset_enabled = not from_pause and not _launching \
		and not is_instance_valid(_arena) and not _profile.in_combat
	super(from_pause)


func _reset_game_progress() -> void:
	if _launching or is_instance_valid(_arena) or _profile.in_combat \
			or not _settings.visible or not _settings.progress_reset_enabled:
		_settings.finish_progress_reset(false)
		return
	if SoulContractProfile.reset_game_save() != OK:
		_settings.finish_progress_reset(false)
		return
	if is_instance_valid(_interface_layer):
		_unmount_lobby()
	_profile = SoulContractProfile.new()
	_profile_ready = false
	_settings_return = Callable()
	_selected = -1
	_shop_focus = &""
	_hero_class = &"knight"
	_heroes_tier = 0
	_heroes_query = ""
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
	_rebuild_lobby.call_deferred()
