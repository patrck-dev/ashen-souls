extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const MENU_SIZE := Vector2i(1280, 720)


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var manager: AshenSettings = root.get_node("SettingsManager")
	if not _check(root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR,
			"A inicialização deve usar Linear mesmo com preferências antigas."):
		return
	if not _verify_filter(manager):
		return
	if DisplayServer.get_name() == "headless":
		_pass()
		return
	await _layout()
	var args := OS.get_cmdline_user_args()
	print("Monitores: %d | monitor atual: %s | cliente: %s" % [
		DisplayServer.get_screen_count(), manager.monitor_resolution(), root.size])
	if "--expect-saved" in args:
		if _check(root.mode == Window.MODE_WINDOWED and root.size == MENU_SIZE and not root.borderless,
				"A janela confirmada não foi carregada no reinício."):
			_pass()
		return
	if not _check(root.mode == Window.MODE_FULLSCREEN and root.size == manager.monitor_resolution(),
			"Inicialização fora do padrão Borderless na resolução do monitor."):
		return
	if "--expect-defaults" in args:
		_pass()
		return

	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	await _layout()
	var menu: Control = game.get_node("SessionUI/Menu")
	var screen: Control = game.get_node("SessionUI/Settings")
	var mode: OptionButton = screen.get_node("%DisplayMode")
	var resolution: OptionButton = screen.get_node("%Resolution")
	var apply: Button = screen.get_node("%Apply")
	var options: MenuButton = menu.get_node("%Options")
	options.get_popup().id_pressed.emit(0)
	await _layout()
	if not _check(screen.visible and resolution.disabled and apply.disabled,
			"Settings do Santuário não abriu com o modo atual."):
		return
	if not _check(screen.find_child("TextureFiltering", true, false) == null, "Seletor de filtro ainda disponível."):
		return
	_select(mode, AshenSettings.DisplayMode.WINDOWED)
	var size_index := _resolution_index(resolution, MENU_SIZE)
	if not _check(size_index >= 0 and not resolution.disabled, "1280 × 720 indisponível para o teste nativo."):
		return
	_select(resolution, size_index)
	await _layout()
	_click(apply)
	await _layout()
	if not _check(manager.preview_active() and root.mode == Window.MODE_WINDOWED
			and root.size == MENU_SIZE and not root.borderless
			and not FileAccess.file_exists(AshenSettings.SAVE_PATH), "Apply deve ser imediato e aguardar confirmação."):
		return
	await _capture("settings-confirmation.png")
	var legacy := ConfigFile.new()
	legacy.set_value("display", "texture_filtering", 0)
	legacy.set_value("display", "extra", 123)
	legacy.set_value("interface", "label", "preservado")
	if not _check(legacy.save(AshenSettings.SAVE_PATH) == OK, "Não foi possível montar a configuração legada."):
		return
	_click(screen.get_node("%Keep"))
	await _layout()
	var saved_bytes := FileAccess.get_file_as_bytes(AshenSettings.SAVE_PATH)
	if not _check(not manager.preview_active() and not saved_bytes.is_empty(), "Keep não persistiu as preferências."):
		return
	var saved := ConfigFile.new()
	if not _check(saved.load(AshenSettings.SAVE_PATH) == OK
			and not saved.has_section_key("display", "texture_filtering")
			and saved.get_value("display", "extra", 0) == 123
			and saved.get_value("interface", "label", "") == "preservado",
			"Keep deve retirar a chave legada e conservar as demais preferências."):
		return
	await _capture("settings-windowed.png")

	var larger := _resolution_index(resolution, Vector2i(1600, 900))
	if larger >= 0:
		_select(resolution, larger)
		_click(apply)
		await _layout()
		if not _check(root.size == Vector2i(1600, 900), "A nova resolução deve aplicar sem reinício."):
			return
		_click(screen.get_node("%Revert"))
		await _layout()
		if not _check(root.size == MENU_SIZE, "Revert não restaurou o tamanho anterior."):
			return

	_select(mode, AshenSettings.DisplayMode.FULLSCREEN)
	if not _check(resolution.disabled, "Fullscreen deve exibir a resolução fixa da Godot."):
		return
	_click(apply)
	await _layout()
	if not _check(root.mode == Window.MODE_EXCLUSIVE_FULLSCREEN and root.size == manager.monitor_resolution(),
			"Fullscreen exclusivo não acompanhou o monitor."):
		return
	_click(screen.get_node("%Revert"))
	await _layout()
	_click(screen.get_node("%RestoreDefaults"))
	if not _check(mode.selected == AshenSettings.DisplayMode.BORDERLESS and resolution.disabled
			and root.mode == Window.MODE_WINDOWED, "Restore Defaults deve preencher os padrões antes de Apply."):
		return
	_click(screen.get_node("%Back"))
	await _layout()
	if not _check(menu.visible and not screen.visible and root.size == MENU_SIZE, "Back não descartou a edição."):
		return

	game.buy_offer(0)
	game.start_preparation(704)
	game.open_pack(0)
	game.launch_combat()
	_key(KEY_ESCAPE)
	await _layout()
	var pause_menu: Control = game.get_node("SessionUI/Pause")
	_click(pause_menu.get_node("%PauseSettings"))
	await _layout()
	if not _check(paused and screen.visible and mode.selected == AshenSettings.DisplayMode.WINDOWED,
			"Settings não reabriu sobre a pausa com os valores atuais."):
		return
	await _capture("settings-pause.png")
	_click(screen.get_node("%RestoreDefaults"))
	await _layout()
	_click(apply)
	await _layout()
	if not _check(paused and manager.preview_active() and root.mode == Window.MODE_FULLSCREEN
			and root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR,
			"Apply de Restore Defaults deve manter Linear na pausa."):
		return
	var start := Time.get_ticks_msec()
	while manager.preview_active() and Time.get_ticks_msec() - start < 17000:
		await process_frame
	if not _check(paused and not manager.preview_active() and Time.get_ticks_msec() - start >= 14500
			and root.mode == Window.MODE_WINDOWED and root.size == MENU_SIZE
			and root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
			and saved_bytes == FileAccess.get_file_as_bytes(AshenSettings.SAVE_PATH),
			"O timeout precisa restaurar a janela em 15 s mesmo com o jogo pausado."):
		return
	_key(KEY_ESCAPE)
	if not _check(paused and pause_menu.visible and not screen.visible, "Esc em Settings deve voltar à pausa."):
		return
	_key(KEY_ESCAPE)
	if not _check(not paused and not pause_menu.visible, "Esc na pausa deve retomar a run."):
		return
	if "--measure-load" in args:
		await _measure_load(game.arena.combat, "run")
		if game.phase == GameSession.Phase.COMBAT:
			_key(KEY_ESCAPE)
			await _layout()
			_click(pause_menu.get_node("%Leave"))
		elif game.phase == GameSession.Phase.RESULTS:
			game.return_to_menu()
		game.open_hero_lab()
		var lab := game.hero_lab
		if not _check(is_instance_valid(lab), "Não foi possível abrir o Hero Lab após a medição da run."):
			return
		lab.demo()
		await _measure_load(lab.combat, "Hero Lab")
	_pass()


func _verify_filter(manager: AshenSettings) -> bool:
	var area := Rect2i(0, 0, 1900, 1010)
	var modes := manager.windowed_resolutions(area, Vector2i(1920, 1080), Vector2i(1920, 1010))
	if not _check(modes == [Vector2i(1280, 720), Vector2i(1600, 900)], "Filtro deve respeitar a área útil."):
		return false
	area.size = Vector2i(4000, 2300)
	var custom := Vector2i(1800, 1000)
	modes = manager.windowed_resolutions(area, custom, Vector2i.ZERO)
	return _check(modes.size() == 8 and custom in modes and Vector2i(3440, 1440) in modes,
			"O catálogo deve incluir os sete presets e a resolução compatível do monitor.")


func _resolution_index(selector: OptionButton, size: Vector2i) -> int:
	for index in selector.item_count:
		if selector.get_item_text(index) == "%d × %d" % [size.x, size.y]:
			return index
	return -1


func _measure_load(combat: ArenaCombat, label: String) -> void:
	var enemies := combat.lightweight_enemies
	var center := combat.arena.combat_bounds.get_center()
	for index in 200 - enemies.count():
		var offset := Vector2(43 * (index % 20) - 410, 28 * floori(index / 20.0) - 280)
		combat.lightweight_enemies.spawn_diagnostic(center + offset, null, combat._next_spawn_id)
	var samples: Array[float] = []
	var min_enemies := enemies.count()
	var start := Time.get_ticks_usec()
	for index in 120:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if index > 0:
			samples.append((now - start) / 1000.0)
			min_enemies = mini(min_enemies, enemies.count())
		start = now
	samples.sort()
	var total := 0.0
	for sample in samples:
		total += sample
	print("CARGA %s %s: %d–200 inimigos, média %.2f ms, P95 %.2f ms, pico %.2f ms" % [
		label, root.size, min_enemies, total / samples.size(), samples[floori(samples.size() * 0.95)],
		samples[-1]])


func _select(selector: OptionButton, index: int) -> void:
	selector.select(index)
	selector.item_selected.emit(index)


func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event)


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		root.push_input(event)


func _layout() -> void:
	await process_frame
	await process_frame


func _capture(filename: String) -> void:
	var directory := OS.get_environment("ASHEN_DISPLAY_CAPTURES")
	if not directory.is_empty():
		await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_png(directory.path_join(filename))
		if error != OK:
			push_error("Falha ao capturar " + filename)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition


func _pass() -> void:
	print("GODOT_DISPLAY_SETTINGS_OK")
	quit()
