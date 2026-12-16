extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const SPECIES := preload("res://data/enemies/species_catalog.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager: AshenSettings = root.get_node("SettingsManager")
	if "--verify-reload" in OS.get_cmdline_user_args():
		if not _require(manager.current_locale() == "pt_BR", "Idioma não foi restaurado no novo processo."):
			return
		print("GODOT_LOCALE_RELOAD_OK")
		quit()
		return
	if not _require(await _check_locale(manager), "A validação de localização não terminou."):
		return
	print("GODOT_LOCALIZATION_OK")
	quit()


func _check_locale(manager: AshenSettings) -> bool:
	assert(manager.current_locale() == "en")
	assert("en" in TranslationServer.get_loaded_locales() and "pt_BR" in TranslationServer.get_loaded_locales())
	assert(TranslationServer.translate(&"UI_BATTLE") == &"Battle")
	assert(AshenSettings.supported_locale("pt-BR") == "pt_BR")
	assert(AshenSettings.supported_locale("de-DE") == "de")
	assert(AshenSettings.supported_locale("es-419") == "es_MX")
	assert(AshenSettings.supported_locale("zh-TW") == "zh_Hant")
	var config := ConfigFile.new()
	config.set_value("display", "mode", AshenSettings.DisplayMode.WINDOWED)
	config.set_value("display", "resolution", Vector2i(1280, 720))
	assert(config.save(AshenSettings.SAVE_PATH) == OK)

	var game: GameSession = SESSION.instantiate()
	game.save_path = "user://p01-4-localization-test.json"
	root.add_child(game)
	assert(game.buy_offer(0))
	var original := FileAccess.get_file_as_string(game.save_path)
	var settings: Control = game.get_node("SessionUI/Settings")
	settings.open(false)
	var screenshot_root := OS.get_environment("ASHEN_P14_SCREENSHOT_ROOT")
	if DisplayServer.get_name() != "headless" and not screenshot_root.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		await _capture(screenshot_root.path_join("settings-en.png"))
	var selector: OptionButton = settings.get_node("%Language")
	assert(selector.item_count == AshenSettings.LOCALES.size() and selector.selected == 0)
	selector.select(1)
	selector.item_selected.emit(1)
	await process_frame
	await process_frame
	assert(manager.current_locale() == "pt_BR" and TranslationServer.translate(&"UI_BATTLE") == &"Batalhar")
	assert(FileAccess.get_file_as_string(game.save_path) == original)
	assert(config.load(AshenSettings.SAVE_PATH) == OK)
	assert(config.get_value("language", "locale") == "pt_BR")
	assert(config.get_value("display", "mode") == AshenSettings.DisplayMode.WINDOWED)
	assert(config.get_value("display", "resolution") == Vector2i(1280, 720))

	var only_english := Translation.new()
	only_english.locale = "en"
	only_english.add_message(&"TEST_EN_ONLY", &"English fallback")
	TranslationServer.add_translation(only_english)
	assert(TranslationServer.translate(&"TEST_EN_ONLY") == &"English fallback")
	assert(TranslationServer.translate(&"TEST_UNKNOWN_KEY") == &"TEST_UNKNOWN_KEY")
	TranslationServer.remove_translation(only_english)
	assert(TranslationServer.translate_plural(&"UI_RESERVED_PACK", &"UI_RESERVED_PACKS", 2).format({"count": 2}) == "2 pacotes reservados")
	var panel: Control = settings.get_node("Center/Frame")
	assert(settings.get_global_rect().encloses(panel.get_global_rect()))
	var button: Button = settings.get_node("%Back")
	var button_font := button.get_theme_font("font")
	assert(button_font.has_char("ç".unicode_at(0)) and button_font.has_char("ã".unicode_at(0)))
	if DisplayServer.get_name() != "headless" and not screenshot_root.is_empty():
		await _capture(screenshot_root.path_join("settings-pt-BR.png"))

	assert(manager.select_locale("unsupported") and manager.current_locale() == "en")
	assert(FileAccess.get_file_as_string(game.save_path) == original)
	settings.hide()
	assert(game.start_preparation(704) and game.open_pack(0))
	var class_id := game.revealed_pack(0).hero_class.id
	assert(game.launch_combat())
	game.arena.combat.set_physics_process(false)
	game.arena.tower.health.take_damage(999)
	await game.arena.tower.destruction_display.timeout
	var result := game.result
	assert(result.outcome == RunProgress.Outcome.DEFEAT and not game.has_pending_terminal_save())
	var snapshot := FileAccess.get_file_as_string(game.save_path)
	var screen: Control = game.get_node("SessionUI/Screen")
	var overlay: Control = screen.overlay
	var summary: Label = overlay.get_node("%Summary")
	assert(summary.text.begins_with("Level "))
	assert(manager.select_locale("pt-BR"))
	assert(summary.text.begins_with("Nível ") and summary.text.contains(str(result.level)))
	assert(FileAccess.get_file_as_string(game.save_path) == snapshot)
	assert(ProgressSave.read(game.save_path).version == ProgressSave.VERSION)
	assert(game.arena.combat._heroes[0].loadout.hero_class.id == class_id)
	if DisplayServer.get_name() != "headless" and not screenshot_root.is_empty():
		await _capture(screenshot_root.path_join("results-pt-BR.png"))
	var ids: Dictionary[StringName, bool] = {}
	for species in SPECIES.lightweight_pool + SPECIES.planned_bosses + [SPECIES.provisional_boss]:
		ids[species.id] = true
	assert(ids.size() == 40)
	game.free()
	return true


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Falha ao capturar " + path)


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
