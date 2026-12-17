extends "res://scripts/session/ashen_game.gd"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check(SoulContractProfile.has_isolated_root(), "Perfil descartável obrigatório."):
		quit(1)
		return
	await preload("res://tests/sanctuary_test_entry.gd").play(self)
	await _settle()
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	await _settle()
	if not _check(is_instance_valid(_home), "Cena inicial abre o Santuário."):
		quit(1)
		return
	_click(_home.actions[&"P112_RELIC_TAB"])
	await _settle()
	var relics := _interface_layer.get_child(-1) as RelicView
	_check(relics._tiles.size() == 20 and relics._capacity.text == "0 / 1"
		and relics._slots[0].icon != RelicView.LOCKED_SLOT
		and relics._slots[1].icon == RelicView.LOCKED_SLOT, "Coleção vazia e capacidade inicial real.")
	_click(relics._tiles[&"ashen_chalice"])
	_check(relics._icon.texture == RelicView.UNKNOWN and not relics._action.visible and relics._effect.text.is_empty(),
		"Relíquia desconhecida protege identidade, efeito e ação.")
	await _back(&"P112_RELIC_TAB")

	_profile.cycle = 2
	var receipt := {"cycle": 1, "chest": 1, "boss": &"zyrax", "id": &"sanctuary_stone", "misses": 0}
	var relic_data := {"version": 1, "owned": [&"ashen_chalice", &"sanctuary_stone", &"astral_prism", &"eye_of_the_hunt"],
		"equipped": [&"ashen_chalice"], "misses": 0, "receipt": receipt}
	_check(_profile._relics.restore(relic_data, _profile.relic_capacity(), _profile.cycle), "Fixture de relíquias válida.")
	_bestiary_before = {"totals": {"goblin_warrior": 4980}, "unlocked": []}
	_settled = true
	var bestiary_data := {"version": 1,
		"totals": {"mushroom_monster": 217, "goblin_warrior": 5200, "varkhan": 2, "demon_lord": 1},
		"unlocked": ["goblin_warrior"]}
	_check(_profile.bestiary.restore(bestiary_data), "Fixture do catálogo de espécies válida.")
	_click(_home.actions[&"P112_RELIC_TAB"])
	await _settle()
	relics = _interface_layer.get_child(-1) as RelicView
	_click(relics._tiles[&"sanctuary_stone"])
	_check(relics._title.text == RelicCatalog.localized(&"sanctuary_stone", "name")
		and relics._effect.text == RelicCatalog.localized(&"sanctuary_stone", "description")
		and relics._action.disabled and relics._state.text.contains(relics.tr(&"CINEMATIC_NEW_DISCOVERY"))
		and _profile.equipped_relics() == [&"ashen_chalice"], "Ficha e novidade reais, seleção sem troca e limite de carga.")
	_click(relics._slots[0])
	await _settle()
	_click(relics._action)
	_check(_profile.equipped_relics().is_empty() and relics._slots[0].icon == RelicView.EMPTY_SLOT,
		"Remover atualiza a carga confirmada.")
	_click(relics._tiles[&"sanctuary_stone"])
	await _settle()
	_click(relics._action)
	_check(_profile.equipped_relics() == [&"sanctuary_stone"]
		and relics._action.text == relics.tr(&"P113_REMOVE"), "Equipar usa o serviço existente.")
	var reloaded := SoulContractProfile.new()
	_check(reloaded.open_game() and reloaded.snapshot() == _profile.snapshot(), "Carga persiste no perfil isolado.")
	relics._filter.select(3)
	relics._filter.item_selected.emit(3)
	_check(relics._tiles[&"sanctuary_stone"].visible and not relics._tiles[&"last_bastion"].visible,
		"Filtro de especialidade não revela a categoria de relíquias desconhecidas.")
	relics._filter.select(0)
	relics._filter.item_selected.emit(0)
	await _settle()
	await _capture("relics-en")
	await _back(&"P112_RELIC_TAB")
	var before := _profile.snapshot()

	_click(_home.actions[&"P12_BESTIARY"])
	await _settle()
	var bestiary := _interface_layer.get_child(-1) as BestiaryView
	_check(bestiary._entries.size() == 30, "Lista de 30 comuns.")
	_select_species(bestiary, &"goblin_warrior")
	await _settle()
	var progress := bestiary.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
	_check(progress.max_value == 5000 and progress.value == 5000
		and "5200 / 5000" in _labels(bestiary.detail), "Barra satura e histórico continua acima da meta.")
	await _capture("bestiary-en")
	_select_species(bestiary, &"mushroom_monster")
	await _settle()
	progress = bestiary.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
	_check(progress.value == 217 and "217 / 5000" in _labels(bestiary.detail), "Progresso parcial real.")
	_select_species(bestiary, &"orc_warrior")
	await _settle()
	_check(bestiary.detail.get_child_count() == 2 and bestiary._stage_sprite.texture != null,
		"Silhueta sem nome, atributos ou histórico antes da descoberta.")
	for index in bestiary._entries.size():
		_check(bestiary._tiles[index].texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
			"Miniatura de monstro com filtro linear.")
		if index > 0:
			_check(bestiary._entries[index - 1].catalog_level <= bestiary._entries[index].catalog_level,
				"Monstros ordenados por nível.")
	_check(bestiary.find_children("*", "OptionButton", true, false).is_empty()
		and bestiary._stage_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"Sem seletor de nível e retrato central nítido.")
	_click(bestiary._category_buttons[1])
	_check(bestiary._entries.size() == 9, "Oito chefes regulares e Demon Lord.")
	for index in bestiary._entries.size():
		_check(bestiary._tiles[index].texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
			"Miniatura de chefe com filtro linear.")
		if index > 0:
			_check(bestiary._rank(bestiary._entries[index - 1]) <= bestiary._rank(bestiary._entries[index]),
				"Chefes ordenados por categoria.")
	_select_species(bestiary, &"demon_lord")
	await _settle()
	_check(bestiary._entries.size() == 9 and bestiary._entries[-1].id == &"demon_lord"
		and bestiary.selected_id == &"demon_lord"
		and bestiary._stage_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and bestiary.find_children("*", "ProgressBar", true, false).is_empty()
		and bestiary._stage_sprite.texture != null, "Chefe final tem retrato próprio e ficha sem maestria.")

	_click(bestiary.settings_button)
	_check(_settings.visible, "Configurações acessíveis a partir do Bestiário.")
	var manager := root.get_node("SettingsManager") as AshenSettings
	manager.preview_locale("pt_BR")
	_settings.hide()
	_settings.closed.emit()
	await _settle()
	bestiary = _interface_layer.get_child(-1) as BestiaryView
	_check(bestiary.settings_button.has_focus() and bestiary.selected_id == &"demon_lord"
		and bestiary._bosses, "Contexto e foco restaurados.")
	await _inspect_sizes(bestiary, "bestiary-boss-pt_BR")
	_click(bestiary._category_buttons[0])
	_select_species(bestiary, &"goblin_warrior")
	await _inspect_sizes(bestiary, "bestiary-pt_BR")
	await _back(&"P12_BESTIARY")
	_click(_home.actions[&"P112_RELIC_TAB"])
	await _settle()
	relics = _interface_layer.get_child(-1) as RelicView
	_check(relics.selected == &"sanctuary_stone" and relics._title.text == "Pedra do Santuário",
		"Seleção e textos em PT-BR.")
	await _inspect_sizes(relics, "relics-pt_BR")
	await _back(&"P112_RELIC_TAB")
	_check(before == _profile.snapshot(), "Navegar, filtrar e consultar deixa o perfil intacto.")
	var slot_upgrades: Array[StringName] = [&"relic_slot_2", &"relic_slot_3", &"relic_slot_4"]
	_check(_profile.mastery.restore_isolated([], slot_upgrades), "Fixture de capacidade ampliada em memória.")
	_click(_home.actions[&"P112_RELIC_TAB"])
	await _settle()
	relics = _interface_layer.get_child(-1) as RelicView
	_check(relics._capacity.text == "1 / 4" and relics._slots[3].icon == RelicView.EMPTY_SLOT,
		"A capacidade máxima deriva das maestrias do perfil.")
	if not _failed:
		print("GODOT_CINEMATIC_COLLECTIONS_OK")
	quit(int(_failed))


func _select_species(view: BestiaryView, id: StringName) -> void:
	var index := view._entries.find_custom(func(species: EnemySpecies) -> bool: return species.id == id)
	if _check(index >= 0, "Espécie selecionável: " + id):
		view._show(index)


func _labels(view: Control) -> PackedStringArray:
	var values := PackedStringArray()
	for label: Label in view.find_children("*", "Label", true, false):
		values.append(label.text)
	return values


func _inspect_sizes(view: CollectionView, capture: String) -> void:
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1360, 900)]:
		root.size = resolution
		await _settle()
		var bounds := root.get_visible_rect()
		var page := view.get_node("%Page") as Control
		_check(bounds.encloses(page.get_global_rect()), "Controles dentro de " + str(resolution))
		if view is BestiaryView:
			var bestiary := view as BestiaryView
			var stage := view.get_node("%Stage") as Control
			_check(stage.get_global_rect().encloses(bestiary._stage_sprite.get_global_rect()),
				"Retrato na plataforma e sem recorte em " + str(resolution))
		await _capture(capture)


func _capture(name: String) -> void:
	var target := OS.get_environment("ASHEN_SANCTUARY_PREVIEW_DIR")
	if target.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var file := "%s-%dx%d.png" % [name, root.size.x, root.size.y]
	_check(frame.get_size() == root.size and frame.save_png(target.path_join(file)) == OK, "Captura " + file)


func _back(action: StringName) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)
	await _settle()
	_check(_home.visible and _home.actions[action].has_focus(), "Retorno com foco no Santuário.")


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		root.push_input(event, true)


func _settle() -> void:
	for frame in 6:
		await process_frame


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failed = true
		push_error(message)
	return condition
