extends "res://scripts/session/ashen_game.gd"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check(SoulContractProfile.has_isolated_root(), "Perfil descartável obrigatório"):
		quit(1)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await _settle()
	if not _check(is_instance_valid(_menu) and _menu.visible, "A cena do F5 abre o menu principal"):
		quit(1)
		return
	_check(_menu.play_button.has_focus() and _menu.play_button.text == "MENU_PLAY"
		and not FileAccess.file_exists(SoulContractProfile.GAME_PATH), "Jogar recebe foco antes de abrir o perfil")
	var manager := root.get_node("SettingsManager") as AshenSettings
	if manager.native_window_available:
		root.mode = Window.MODE_WINDOWED
		for size: Vector2i in [Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1600, 720)]:
			root.size = size
			await _settle()
			_check(root.size == size and root.get_visible_rect().encloses(_menu.exit_button.get_global_rect()),
				"Menu responsivo em " + str(size))
		root.size = Vector2i(1280, 720)
		await _settle()
		await _capture("menu-en")
	_press(KEY_TAB)
	_check(_menu.settings_button.has_focus(), "Tab do menu chega a Configurações")
	_press(KEY_ENTER)
	_check(_settings.visible and not is_instance_valid(_home), "Configurações acessível antes de Jogar")
	if manager.native_window_available:
		await _verify_display(manager)
	var language := _settings.get_node("%Language") as OptionButton
	_check(language.item_count == 12, "Catálogo real de idiomas")
	for index in language.item_count:
		language.select(index)
		language.item_selected.emit(index)
		await process_frame
		_check(manager.current_locale() == AshenSettings.LOCALES[index]
			and root.get_visible_rect().encloses((_settings.get_node("Center/Frame") as Control).get_global_rect()),
			"Localização e limites de Configurações em " + AshenSettings.LOCALES[index])
	language.select(1)
	language.item_selected.emit(1)
	_check(_menu.tr(_menu.play_button.text) == "Jogar", "Menu adota o idioma em tempo real")
	await _capture("settings-pt")
	_press(KEY_ESCAPE)
	_check(not _settings.visible and _menu.settings_button.has_focus(), "Esc volta ao botão de Configurações")
	var preferences := ConfigFile.new()
	_check(preferences.load(AshenSettings.GAME_SAVE_PATH) == OK
		and preferences.get_value("language", "locale") == "pt_BR", "Idioma persistido antes de abrir o perfil")
	_click(_menu.play_button)
	while not is_instance_valid(_home) and not _menu.visible:
		await process_frame
	if not _check(is_instance_valid(_home) and _home.visible and not _loading.visible, "Jogar conclui o carregamento"):
		quit(1)
		return
	for id: StringName in [&"P092_TREE", &"P06_HEROES", &"P112_RELIC_TAB", &"P12_BESTIARY", &"UI_SETTINGS"]:
		var action := _home.actions[id]
		action.grab_focus()
		_press(KEY_ENTER)
		await _settle()
		_check(not _home.visible, "Abriu " + id)
		_press(KEY_ESCAPE)
		await _settle()
		_check(_home.visible and action.has_focus(), "Voltou ao Santuário com foco em " + id)
	var profile_before := _profile.snapshot()
	_click(_home.get_node("%MainMenu") as Button)
	_check(_menu.visible and not _home.visible and _menu.play_button.text == "MENU_CONTINUE",
		"Menu após abertura do perfil oferece Continuar")
	_press(KEY_ENTER)
	_check(_home.visible and _profile.snapshot() == profile_before, "Continuar reutiliza o perfil aberto")
	_click(_home.offers.get_child(0) as Button)
	_click(_home.acquire)
	_click(_home.actions[&"SANCTUARY_BATTLE"])
	await _settle()
	_check(_screen.visible and not _arena.combat.running, "Preparação ainda exige confirmação")
	_click(_screen.fight_button)
	await _settle()
	_press(KEY_ESCAPE)
	_check(_journey.paused and _pause_view.visible and _pause_view.resume.has_focus(), "Esc pausa e foca Retomar")
	var clock := _arena.combat.elapsed_seconds
	await _capture("pause-pt")
	_press(KEY_TAB)
	_press(KEY_ENTER)
	_check(_settings.visible and not _pause_view.visible and _journey.paused, "Configurações mantém a pausa")
	for index in 6:
		_press(KEY_TAB)
		_check(_settings.is_ancestor_of(root.gui_get_focus_owner()), "O foco permanece no modal")
	await _settle()
	_check(is_equal_approx(_arena.combat.elapsed_seconds, clock), "Relógio da arena parado")
	_press(KEY_ESCAPE)
	_check(_pause_view.visible and _pause_settings.has_focus() and _journey.paused, "Esc volta à pausa e restaura foco")
	_press(KEY_ESCAPE)
	await _settle()
	_check(not _journey.paused and not _pause_view.visible and _arena.combat.elapsed_seconds > clock, "Esc retoma o combate")
	_press(KEY_ESCAPE)
	_click(_pause_view.abandon)
	await _settle()
	_check(_home.visible and not is_instance_valid(_arena), "A ação existente de abandono retorna ao Santuário")
	if not _failed:
		print("GODOT_CINEMATIC_NAVIGATION_OK")
	quit(1 if _failed else 0)


func _verify_display(manager: AshenSettings) -> void:
	var mode := _settings.get_node("%DisplayMode") as OptionButton
	var apply := _settings.get_node("%Apply") as Button
	var config := ConfigFile.new()
	var windowed_size := Vector2i(1280, 720)
	_select_option(mode, AshenSettings.DisplayMode.BORDERLESS)
	_click(apply)
	await _settle()
	_check(manager.preview_active() and manager.seconds_left() in [14, 15]
		and (_settings.get_node("%Revert") as Button).has_focus(), "Prévia, contagem de 15 s e foco em Reverter")
	_press(KEY_ESCAPE)
	await _settle()
	_check(_settings.visible and not manager.preview_active() and root.mode == Window.MODE_WINDOWED, "Esc reverte a prévia")
	_select_option(mode, AshenSettings.DisplayMode.BORDERLESS)
	_click(apply)
	await _settle()
	_click(_settings.get_node("%Keep") as Button)
	_check(config.load(AshenSettings.GAME_SAVE_PATH) == OK and config.get_value("display", "mode") ==
		AshenSettings.DisplayMode.BORDERLESS, "Confirmação persiste o modo escolhido")
	root.mode = Window.MODE_WINDOWED
	root.size = windowed_size
	await _settle()


func _select_option(button: OptionButton, id: int) -> void:
	var index := button.get_item_index(id)
	button.select(index)
	button.item_selected.emit(index)


func _capture(name: String) -> void:
	var path := OS.get_environment("ASHEN_R06_PREVIEW_DIR")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path.path_join(name + ".png")) == OK, "Captura " + name)


func _settle() -> void:
	for frame in 4:
		await process_frame


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		root.push_input(event, true)


func _check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		_failed = true
	return ok
