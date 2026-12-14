extends "res://tools/playtest_p04.gd"

var _failed := false


func _open_slice() -> void:
	super()
	if not is_instance_valid(_settings):
		return
	var manager: AshenSettings = root.get_node("SettingsManager")
	var progress := _profile.snapshot()
	var loaded := TranslationServer.get_loaded_locales()
	_check(loaded.size() == 12, "12 locales carregados")
	var output := OS.get_environment("ASHEN_LOCALE_PREVIEW_DIR")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	if manager.native_window_available:
		await _check_monitors(manager)
	_open_settings(false)
	var picker: OptionButton = _settings.get_node("%Language")
	_check(picker.item_count == 12 and _settings.visible, "Settings do Santuário")
	for index in AshenSettings.LOCALES.size():
		var locale := AshenSettings.LOCALES[index]
		picker.select(index)
		picker.item_selected.emit(index)
		await process_frame
		await process_frame
		_check(locale == TranslationServer.get_locale() and locale in loaded, "runtime " + locale)
		_check(tr("UI_SETTINGS") != "UI_SETTINGS" and tr("UI_DISPLAY_COUNTDOWN").contains("{seconds}"),
			"chaves e placeholder " + locale)
		_check(not tr_n("UI_RESERVED_PACK", "UI_RESERVED_PACKS", 22).contains("UI_RESERVED"),
			"forma plural " + locale)
		var frame: Control = _settings.get_node("Center/Frame")
		_check(root.get_visible_rect().encloses(frame.get_global_rect()), "layout " + locale)
		var font := picker.get_theme_font(&"font")
		for character in tr("UI_SETTINGS"):
			if character != " ":
				_check(font.has_char(character.unicode_at(0)), "glifo em " + locale)
		if not output.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("settings-" + locale + ".png"))
			_settings._back()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("sanctuary-" + locale + ".png"))
			_open_settings(false)
	_check(_profile.snapshot() == progress, "idioma fora do perfil de jogo")
	_settings._back()
	_check(_screen.visible and not _settings.visible, "retorno ao Santuário")
	manager.select_locale("pt-BR")
	_check(_profile.buy(0), "reserva para teste de pausa")
	_prepare_team()
	_battle()
	_arena.combat.set_physics_process(false)
	_toggle_pause()
	_open_settings(true)
	_check(_journey.paused and _settings.visible, "Settings na pausa da jornada isolada")
	_settings._back()
	_check(_journey.paused and not _settings.visible and _pause_settings.has_focus(),
		"retorno ao foco e à pausa")
	_return_to_shop()
	var config := ConfigFile.new()
	_check(config.load(AshenSettings.SAVE_PATH) == OK and config.get_value("language", "locale") == "pt_BR",
		"idioma persistido")
	if not _failed:
		print("GODOT_PLAYTEST_SETTINGS_OK 12 locales")
	quit(1 if _failed else 0)


func _check_monitors(manager: AshenSettings) -> void:
	var original := root.current_screen
	for screen in DisplayServer.get_screen_count():
		root.current_screen = screen
		await process_frame
		await process_frame
		if root.current_screen != screen:
			print("Monitor indisponível para troca programática: ", screen)
			continue
		var monitor := manager.monitor_resolution()
		_check(monitor == DisplayServer.screen_get_size(screen), "resolução nativa por monitor")
		var area := manager.windowed_area()
		for size in manager.windowed_resolutions(area, monitor, root.size):
			_check(size == size.min(area.size), "opções cabem na área útil")
		print("Monitor verificado: ", screen, " ", monitor, " área útil ", area.size)
	root.current_screen = original
	root.mode = Window.MODE_MAXIMIZED
	await process_frame
	_check(manager.current_mode() == AshenSettings.DisplayMode.WINDOWED, "maximizado continua em modo janela")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failed = true
