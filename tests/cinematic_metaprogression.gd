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
	if not _check(is_instance_valid(_home), "Santuário aberto pela cena inicial."):
		quit(1)
		return
	var view := await _open(&"P06_HEROES")
	_check(view._roster.get_children().filter(func(node: Node) -> bool: return node is Button).size() == 14,
		"As 14 classes estão na galeria.")
	_check(view._hero_chain.get_child_count() == 0 and not view._portrait_stage.is_processing(),
		"Classe desconhecida exibe silhueta, sem ficha e sem animar.")
	await _return(&"P06_HEROES")

	_profile.ashes = 70
	_profile.hero_souls = 10
	_profile.awakened_classes.append(&"knight")
	_profile._history["archer"] = 1
	view = await _open(&"P06_HEROES")
	view._select_class(&"archer")
	_check(view._portrait_stage.is_processing() and (view._hero_chain.get_node("Upgrade") as Button).disabled,
		"Classe descoberta e adormecida exibe Idle e mantém compra bloqueada.")
	view._filter_tier(2)
	_check(view._roster.get_children().filter(func(node: Node) -> bool: return node is Button).size() == 5,
		"Filtro de Tier 2 usa as classes do catálogo.")
	view._filter_tier(0)
	var search := view.find_children("*", "LineEdit", true, false)[0] as LineEdit
	search.text = "Knight"
	search.text_changed.emit(search.text)
	_check(view._roster.get_children().filter(func(node: Node) -> bool: return node is Button).size() == 1,
		"Busca pelo nome da classe.")
	search.text = ""
	search.text_changed.emit("")
	view._select_class(&"knight")
	await _settle()
	_check(view._rank_buttons.size() == 5 and view._portrait_stage.is_processing(), "Idle e cinco etapas.")
	var snapshot := _profile.snapshot()
	_click(view._rank_buttons[4])
	_check((view._hero_chain.get_node("Upgrade") as Button).disabled and _profile.snapshot() == snapshot,
		"Selecionar a etapa V antecipa a consulta e mantém a compra bloqueada.")
	_click(view._rank_buttons[0])
	_click(view._hero_chain.get_node("Upgrade") as Button)
	_check(view._dialog.visible and _profile.snapshot() == snapshot, "Confirmação de Heróis sem débito antecipado.")
	view._dialog.get_ok_button().pressed.emit()
	await _settle()
	_check(_profile.hero_souls == 8 and _profile.mastery.hero_purchases.size() == 1
		and view._rank_buttons[1].button_pressed, "Uma compra individual e próxima etapa disponível.")
	await _capture("heroes-en-1280x720")
	await _return(&"P06_HEROES")

	view = await _open(&"P092_TREE")
	var canvas := view._canvas
	_check(view._mastery_tabs.size() == 6 and canvas.centers.size() == 42 and canvas.edges.size() == 23,
		"Seis abas, 42 nós compráveis e 23 dependências reais, sem raízes decorativas.")
	_check(canvas.filter == 0 and canvas.focus_id == &"capacity_1", "Economia inicial selecionada.")
	var anchor := canvas.size * 0.5 + Vector2(33, 18)
	var before := (anchor - canvas.board.position) / canvas.board.scale
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = anchor
	canvas._gui_input(wheel)
	_check(before.is_equal_approx((anchor - canvas.board.position) / canvas.board.scale),
		"Zoom mantém o ponto ancorado ao cursor.")
	_click(view._mastery_tabs[2])
	await _settle()
	var hero_node := canvas.buttons[&"heroes_hp"] as Button
	_check(hero_node.position.x >= 0 and hero_node.position.x < canvas.PAGE_SIZE.x
		and hero_node.get_theme_stylebox("normal") is StyleBoxTexture
		and (hero_node.get_theme_stylebox("normal") as StyleBoxTexture).texture != null,
		"Nós de outras categorias usam coordenadas locais e moldura própria.")
	_check((canvas.buttons[&"heroes_hp"] as Button).visible and not (canvas.buttons[&"capacity_1"] as Button).visible,
		"A aba Heróis mostra apenas suas oito melhorias.")
	for category in range(1, canvas.SECTORS.size()):
		_click(view._mastery_tabs[category])
		await _settle()
		var visible_count := 0
		for id: StringName in canvas.buttons:
			var node: Button = canvas.buttons[id]
			if not node.visible:
				continue
			visible_count += 1
			_check(canvas.groups[id] == category and Rect2(Vector2.ZERO, canvas.PAGE_SIZE).encloses(node.get_rect()),
				"Nó visível dentro da página local.")
			var frame := node.get_theme_stylebox("normal") as StyleBoxTexture
			_check(frame != null and frame.texture != null, "Moldura renderizável em todas as abas.")
		_check(visible_count == canvas.region_progress(category).y, "Todos e somente os nós da aba.")
	_click(view._mastery_tabs[0])
	_check((canvas.buttons[&"capacity_1"] as Button).visible and not (canvas.buttons[&"heroes_hp"] as Button).visible,
		"A aba Economia restaura a sua própria árvore.")
	canvas._select(&"capacity_2")
	_check((view._details.get_child(-1) as Button).disabled, "Etapa futura mantém compra bloqueada.")
	canvas.reset_view()
	snapshot = _profile.snapshot()
	canvas._select(&"capacity_1")
	var buy := view._details.get_child(-1) as Button
	_click(buy)
	_check(view._dialog.visible and _profile.snapshot() == snapshot, "Confirmação da árvore sem débito antecipado.")
	view._dialog.get_ok_button().pressed.emit()
	await _settle()
	_check(_profile.ashes == 65 and _profile.mastery.global_tree.owns(&"capacity_1")
		and canvas.purchase_state(&"capacity_1") == canvas.Purchase.COMPLETE
		and canvas.purchase_state(&"capacity_2") == canvas.Purchase.NO_FUNDS
		and view.tree_focus == &"capacity_2",
		"Compra global atualiza saldo, próxima etapa e estado sem saldo.")
	await _capture("mastery-en-1280x720")
	_click(view.settings_button)
	_check(_settings.visible, "Configurações acessíveis a partir da árvore.")
	var manager := root.get_node("SettingsManager") as AshenSettings
	manager.preview_locale("pt_BR")
	_settings.hide()
	_settings.closed.emit()
	await _settle()
	view = _interface_layer.get_child(-1) as MetaView
	_check(view.tree_focus == &"capacity_2" and view.settings_button.has_focus()
		and view.tr(&"CINEMATIC_UNLOCK") == "Desbloquear", "Retorno, foco e strings PT-BR.")
	await _sizes(view, "mastery-pt_BR")
	await _return(&"P092_TREE")
	view = await _open(&"P06_HEROES")
	await _sizes(view, "heroes-pt_BR")
	await _return(&"P06_HEROES")
	var reloaded := SoulContractProfile.new()
	_check(reloaded.open_game() and reloaded.snapshot() == _profile.snapshot(),
		"Compras persistidas uma vez no perfil descartável.")
	if not _failed:
		print("GODOT_CINEMATIC_METAPROGRESSION_OK")
	quit(int(_failed))


func _open(action: StringName) -> MetaView:
	_click(_home.actions[action])
	await _settle()
	return _interface_layer.get_child(-1) as MetaView


func _return(action: StringName) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)
	await _settle()
	_check(_home.visible and _home.actions[action].has_focus(), "Santuário e foco restaurados pelo Esc.")


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		root.push_input(event, true)


func _sizes(view: MetaView, name: String) -> void:
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1360, 900)]:
		root.size = resolution
		await _settle()
		var bounds := root.get_visible_rect()
		var page := view.get_node("%Page") as Control
		var split := view.get_node("%Split") as Control
		_check(bounds.encloses(page.get_global_rect()) and bounds.encloses(split.get_global_rect()),
			"Controles contidos em " + str(resolution))
		if view.show_heroes:
			var table := view._details.get_node("PermanentAttributes") as GridContainer
			var column := table.get_child(2) as Control
			_check(table.size.y < 190.0 and column.size.x > 36.0,
				"A tabela mantém as colunas de atributos legíveis.")
		else:
			_check(view._canvas.size.y >= split.size.y * 0.8,
				"A legenda preserva a altura útil do canvas.")
		await _capture("%s-%dx%d" % [name, resolution.x, resolution.y])


func _capture(name: String) -> void:
	var target := OS.get_environment("ASHEN_SANCTUARY_PREVIEW_DIR")
	if target.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size and image.save_png(target.path_join(name + ".png")) == OK, "Captura " + name)


func _settle() -> void:
	for frame in 6:
		await process_frame


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failed = true
		push_error(message)
	return condition
