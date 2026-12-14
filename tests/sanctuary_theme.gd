extends "res://tools/playtest_p04.gd"

var _failed := false


func _open_slice() -> void:
	super()
	if not is_instance_valid(_screen):
		return
	_check(SoulContractProfile.has_isolated_root(), "fixture isolada")
	var before := _profile.snapshot()
	for mode in [["pt_BR", Vector2i(1280, 720)], ["en", Vector2i(1600, 900)]]:
		TranslationServer.set_locale(mode[0])
		root.size = mode[1]
		_render_shop()
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(_screen.get_global_rect()), "loja dentro da janela")
		await _capture("shop-" + str(mode[0]))
		for page in ["P092_TREE", "P06_HEROES", "P112_RELIC_TAB", "P12_BESTIARY"]:
			var button := _nav(page)
			if page == "P092_TREE":
				button.grab_focus()
				_key(KEY_ENTER)
			else:
				_click(button)
			if not _check(not _screen.visible, "navegação: " + page):
				continue
			var view := _interface_layer.get_child(-1) as Control
			await process_frame
			await process_frame
			_check(view.theme == SANCTUARY_THEME and view.size.is_equal_approx(root.get_visible_rect().size), page)
			await _capture(page + "-" + str(mode[0]))
			if page == "P092_TREE":
				var tree := view as MetaView
				var node_point: Vector2 = tree._canvas.board.position + tree._canvas.centers[&"relic_slot_2"] * tree._canvas.board.scale
				_check(not tree._canvas._get_tooltip(node_point).is_empty(), "tooltip do nó")
				tree._canvas._select(&"relic_slot_2")
				tree._canvas.zoom = 1.2
				tree._canvas.pan = Vector2(8, 12)
				tree._confirm(&"relic_slot_2", "Slot", "250")
				_check(tree._dialog.visible and _profile.snapshot() == before, "confirmação sem compra antecipada")
				tree._dialog.hide()
			elif page == "P06_HEROES":
				var heroes := view as MetaView
				if mode[0] == "pt_BR":
					var entries := heroes._roster.get_children().filter(func(child: Node) -> bool: return child is Button)
					_check(entries.size() == 14, "a busca vazia exibe todas as classes")
				heroes._filter_tier(2)
				heroes._query = "guardian"
			elif page == "P112_RELIC_TAB":
				var relics := view as RelicView
				_check(relics._slots[1].disabled and relics._tiles.size() == 20, "slot bloqueado e coleção")
				relics._select(&"ashen_chalice")
			else:
				var bestiary := view as BestiaryView
				bestiary._category(true)
				bestiary._filter.select(2)
				bestiary._filter.item_selected.emit(2)
			if mode[1].x == 1600:
				root.size = Vector2i(1280, 720)
				await process_frame
				await process_frame
				_check(view.size.is_equal_approx(root.get_visible_rect().size), "resize com tela aberta")
				root.size = mode[1]
				await process_frame
			_key(KEY_ESCAPE)
			_check(_screen.visible and _nav(page).has_focus(), "ESC e foco restaurado: " + page)
			await process_frame
	_check(_tree_focus == &"relic_slot_2" and _tree_zoom == 1.2 and _tree_pan == Vector2(8, 12)
		and _heroes_tier == 2 and _heroes_query == "guardian" and _relic_selection == &"ashen_chalice"
		and _bestiary_bosses and _bestiary_filter == 2 and _profile.snapshot() == before,
		"estado das telas preservado sem alterar o perfil")
	if not _failed:
		print("GODOT_SANCTUARY_THEME_OK 5 telas EN/PT-BR, teclado, mouse, resize")
	quit(1 if _failed else 0)


func _nav(id: String) -> Button:
	for child in _body.get_children():
		if child is Button and child.get_meta(&"shop_action", "") == id:
			return child
	return null


func _key(code: Key) -> void:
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


func _capture(filename: String) -> void:
	var directory := OS.get_environment("ASHEN_SANCTUARY_PREVIEW_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(filename + ".png"))


func _check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		_failed = true
	return condition
