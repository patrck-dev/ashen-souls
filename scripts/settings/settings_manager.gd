class_name AshenSettings
extends Node

signal preview_finished(message: String)
signal locale_changed

enum DisplayMode { WINDOWED, BORDERLESS, FULLSCREEN }

const SAVE_PATH := "user://ashen-souls-settings.cfg"
const GAME_SAVE_PATH := SoulContractProfile.GAME_DIRECTORY + "/settings.cfg"
const LOCALES: Array[String] = ["en", "pt_BR", "es_ES", "es_MX", "fr", "zh_Hans", "zh_Hant",
	"de", "ru", "it", "pl", "tr"]
const LANGUAGE_NAMES: Array[String] = ["English", "Português (Brasil)", "Español (España)",
	"Español (Latinoamérica)", "Français", "简体中文", "繁體中文", "Deutsch", "Русский", "Italiano", "Polski", "Türkçe"]
const MINIMUM_CLIENT_SIZE := Vector2i(960, 540)
const CONFIRM_SECONDS := 15
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160), Vector2i(2560, 1080),
	Vector2i(3440, 1440),
]

class WindowState:
	var mode: Window.Mode
	var screen: int
	var size: Vector2i
	var position: Vector2i
	var usable_area: Rect2i

var _previous: WindowState
var _shortcut_previous: WindowState
var _deadline := 0
var _requested_mode: int
var _requested_size: Vector2i
var _decorations := Vector2i.ZERO
var native_window_available := false
var _locale := "en"
var _config_path := SAVE_PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_load_preferences()


func use_game_preferences() -> void:
	_config_path = GAME_SAVE_PATH
	_load_preferences()


func uses_game_preferences() -> bool:
	return _config_path == GAME_SAVE_PATH


func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(_config_path) != OK:
		config.clear()
	_locale = supported_locale(config.get_value("language", "locale", "en"))
	_apply_locale(_locale)
	var window := get_window()
	var arguments := OS.get_cmdline_args()
	var embedded := Engine.is_embedded_in_editor() or "--wid" in arguments or "--embedded" in arguments
	if not embedded:
		window.min_size = MINIMUM_CLIENT_SIZE
	native_window_available = DisplayServer.get_name() != "headless" and not embedded
	if not native_window_available:
		return
	var area := windowed_area()
	if area.has_area():
		window.min_size = MINIMUM_CLIENT_SIZE.min(area.size)
	var mode: int = DisplayMode.BORDERLESS
	var resolution := monitor_resolution()
	if config.has_section("display"):
		var saved_mode: Variant = config.get_value("display", "mode", -1)
		var saved_resolution: Variant = config.get_value("display", "resolution", Vector2i.ZERO)
		if saved_mode is int and saved_resolution is Vector2i and _compatible(saved_mode, saved_resolution):
			mode = saved_mode
			if mode == DisplayMode.WINDOWED:
				resolution = saved_resolution
	_apply(mode, resolution)


static func supported_locale(value: Variant) -> String:
	var requested := String(value).replace("-", "_") if value is String else "en"
	if requested.to_lower() == "es_419":
		return "es_MX"
	var locale := TranslationServer.standardize_locale(requested)
	if locale in LOCALES:
		return locale
	var language := locale.get_slice("_", 0)
	match language:
		"es":
			return "es_ES" if locale == "es" or locale.ends_with("_ES") else "es_MX"
		"zh":
			return "zh_Hant" if locale.ends_with("_TW") or locale.ends_with("_HK") \
				or locale.ends_with("_MO") or locale.begins_with("zh_Hant") else "zh_Hans"
	return language if language in LOCALES else "en"


func _apply_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)
	var system := SystemFont.new()
	if locale == "zh_Hant":
		system.font_names = PackedStringArray(["Noto Sans CJK TC", "Microsoft JhengHei", "PingFang TC", "MingLiU"])
	elif locale == "zh_Hans":
		system.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC", "SimSun", "Microsoft JhengHei"])
	else:
		system.font_names = PackedStringArray(["Noto Sans", "Segoe UI", "Arial", "DejaVu Sans"])
	var body := preload("res://assets/runtime/ui/fonts/Alegreya.ttf")
	var heading := preload("res://assets/runtime/ui/fonts/Cinzel.ttf")
	body.fallbacks = [system]
	heading.fallbacks = [body]



func current_locale() -> String:
	return _locale


func select_locale(value: String) -> bool:
	var locale := supported_locale(value)
	if locale == _locale and TranslationServer.get_locale() == locale:
		return true
	var config := ConfigFile.new()
	var error := config.load(_config_path)
	if error != OK:
		config.clear()
	config.set_value("language", "locale", locale)
	if _store_config(config) != OK:
		return false
	_locale = locale
	_apply_locale(locale)
	locale_changed.emit()
	return true


func preview_locale(value: String) -> void:
	_apply_locale(supported_locale(value))


func exclusive_available() -> bool:
	return native_window_available and DisplayServer.get_name().to_lower() in ["windows", "macos", "x11"]


func current_mode() -> DisplayMode:
	match get_window().mode:
		Window.MODE_FULLSCREEN: return DisplayMode.BORDERLESS
		Window.MODE_EXCLUSIVE_FULLSCREEN: return DisplayMode.FULLSCREEN
		_: return DisplayMode.WINDOWED


func monitor_resolution() -> Vector2i:
	var native_size := DisplayServer.screen_get_size(_screen())
	return native_size if native_size.x > 0 and native_size.y > 0 else get_window().size


func windowed_area() -> Rect2i:
	var window := get_window()
	if window.mode == Window.MODE_WINDOWED and not window.borderless:
		_decorations = (window.get_size_with_decorations() - window.size).max(Vector2i.ZERO)
	var area := DisplayServer.screen_get_usable_rect(_screen())
	area.size = (area.size - _decorations).max(Vector2i.ZERO)
	return area


func windowed_resolutions(area: Rect2i, native_size: Vector2i, current_size: Vector2i) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	for candidate in RESOLUTIONS + [native_size]:
		if _fits(candidate, area) and candidate not in options:
			options.append(candidate)
	if _fits(current_size, area) and current_size not in options:
		options.append(current_size)
	# Smaller monitors can have room for a window without fitting any preset.
	if options.is_empty() and area.has_area():
		options.append(area.size)
	return options


func preview_active() -> bool:
	return _previous != null


func seconds_left() -> int:
	return maxi(0, ceili((_deadline - Time.get_ticks_msec()) / 1000.0))


func window_change_pending(mode: int, resolution: Vector2i) -> bool:
	return mode != current_mode() or (mode == DisplayMode.WINDOWED and resolution != get_window().size)


func begin_preview(mode: int, resolution: Vector2i) -> bool:
	if not native_window_available or preview_active() or not _compatible(mode, resolution):
		return false
	_previous = _snapshot()
	_requested_mode = mode
	_requested_size = resolution
	_deadline = Time.get_ticks_msec() + CONFIRM_SECONDS * 1000
	_apply(mode, resolution)
	set_process(true)
	return true


func confirm_preview() -> void:
	if not preview_active() or seconds_left() == 0:
		revert_preview()
		return
	var mode := current_mode()
	var resolution := get_window().size if mode == DisplayMode.WINDOWED else monitor_resolution()
	if mode != _requested_mode or (mode == DisplayMode.WINDOWED and resolution != _requested_size) \
			or not _compatible(mode, resolution):
		revert_preview("UI_DISPLAY_MODE_LOST")
		return
	var config := ConfigFile.new()
	if config.load(_config_path) != OK:
		config.clear()
	if config.has_section_key("display", "texture_filtering"):
		config.erase_section_key("display", "texture_filtering")
	config.set_value("display", "mode", mode)
	config.set_value("display", "resolution", resolution)
	if _store_config(config) != OK:
		revert_preview("UI_SETTINGS_SAVE_FAILED")
		return
	_shortcut_previous = null
	_finish_preview("")


func _store_config(config: ConfigFile) -> Error:
	var temporary := "%s.%d.tmp" % [_config_path, OS.get_process_id()]
	var error := config.save(temporary)
	return DirAccess.rename_absolute(temporary, _config_path) if error == OK else error


func revert_preview(message: String = "UI_DISPLAY_RESTORED") -> void:
	if _previous == null:
		return
	_restore(_previous)
	_finish_preview(message)


func _process(_delta: float) -> void:
	if seconds_left() == 0:
		revert_preview()


func _finish_preview(message: String) -> void:
	_previous = null
	set_process(false)
	preview_finished.emit(message)


func _screen() -> int:
	var screen := get_window().current_screen
	return screen if screen >= 0 else DisplayServer.get_primary_screen()


func _fits(resolution: Vector2i, area: Rect2i) -> bool:
	var minimum := MINIMUM_CLIENT_SIZE.min(area.size).max(Vector2i.ONE)
	return resolution == resolution.clamp(minimum, area.size.max(Vector2i.ONE)) and area.has_area()


func _compatible(mode: int, resolution: Vector2i) -> bool:
	match mode:
		DisplayMode.WINDOWED: return _fits(resolution, windowed_area())
		DisplayMode.BORDERLESS:
			return resolution.x > 0 and resolution.y > 0 and monitor_resolution().x > 0
		DisplayMode.FULLSCREEN:
			return exclusive_available() and resolution == monitor_resolution()
		_: return false


func _apply(mode: int, resolution: Vector2i) -> void:
	var window := get_window()
	match mode:
		DisplayMode.WINDOWED:
			var screen := _screen()
			window.mode = Window.MODE_WINDOWED
			window.borderless = false
			if _screen() != screen:
				window.current_screen = screen
			var area := windowed_area()
			if area.has_area():
				window.min_size = MINIMUM_CLIENT_SIZE.min(area.size)
				window.size = resolution.clamp(window.min_size, area.size)
				var offset := window.position - DisplayServer.window_get_position_with_decorations()
				var center_offset := Vector2i(Vector2(area.size - window.size) * 0.5)
				window.position = area.position + offset + center_offset
		DisplayMode.BORDERLESS:
			window.mode = Window.MODE_FULLSCREEN
		DisplayMode.FULLSCREEN:
			# Godot's exclusive mode also uses the desktop video mode.
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN


func _snapshot() -> WindowState:
	var window := get_window()
	var state := WindowState.new()
	state.mode = window.mode
	state.screen = _screen()
	state.size = window.size
	state.position = window.position
	state.usable_area = windowed_area()
	return state


func _restore(state: WindowState) -> void:
	var window := get_window()
	if state.screen >= 0 and state.screen < DisplayServer.get_screen_count() and state.screen != _screen():
		window.current_screen = state.screen
	window.mode = state.mode
	if state.mode == Window.MODE_WINDOWED:
		window.borderless = false
		var area := windowed_area()
		if area.has_area():
			window.min_size = MINIMUM_CLIENT_SIZE.min(area.size)
			if area == state.usable_area:
				window.size = state.size
				window.position = state.position
				return
			window.size = state.size.clamp(window.min_size, area.size)
			var offset := window.position - DisplayServer.window_get_position_with_decorations()
			var minimum := area.position + offset
			window.position = state.position.clamp(minimum, minimum + area.size - window.size)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or event.keycode != KEY_F11 or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if not native_window_available or preview_active():
		return
	var window := get_window()
	if _shortcut_previous != null:
		_restore(_shortcut_previous)
		_shortcut_previous = null
	elif window.mode in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED, Window.MODE_MINIMIZED]:
		_shortcut_previous = _snapshot()
		window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if exclusive_available() else Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_FULLSCREEN
