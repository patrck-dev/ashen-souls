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
	root.position = Vector2i(32, 32)
	root.size = Vector2i(1280, 720)
	await _settle()
	if not _check(is_instance_valid(_home) and _home.visible and TranslationServer.get_locale() == "en",
			"A cena inicial monta o Sanctuary em inglês."):
		quit(1)
		return
	var stock := _profile.shop
	var before := _profile.snapshot()
	var battle := _home.actions[&"SANCTUARY_BATTLE"]
	_check(_home.offers.get_child_count() == stock.offer_count() and battle.disabled
		and not _home.purchase_button(0).disabled and _home.get_node_or_null("%Acquire") == null
		and _home.get_node_or_null("%ContractsSlots") == null, "Estoque inicial real, sem botão global ou contratos duplicados.")
	for id: StringName in [&"P092_TREE", &"P06_HEROES", &"P112_RELIC_TAB", &"P12_BESTIARY", &"UI_SETTINGS", &"P092_LAB"]:
		var action := _home.actions[id]
		action.grab_focus()
		_key(KEY_ENTER)
		await _settle()
		_check(not _home.visible, "Abriu " + id)
		if id == &"P092_LAB":
			var lab := _flow_host.get_child(-1) as HeroLab
			for control in lab.find_children("*", "Button", true, false):
				var button := control as Button
				if button.text == "Sair":
					_click(button)
					break
		else:
			_key(KEY_ESCAPE)
		await _settle()
		_check(_home.visible and action.has_focus(), "Retorno e foco de " + id)
	_check(before == _profile.snapshot(), "Navegação sem alterar o perfil.")

	var first := _home.purchase_button(0)
	var pointer := InputEventMouseMotion.new()
	pointer.position = first.get_global_rect().get_center()
	root.push_input(pointer, true)
	await _settle()
	_check(first.is_hovered(), "A decoração conserva o hover da oferta.")
	var price := stock.price(0)
	var coins := stock.coins
	_click(first)
	await _settle()
	_check(stock.coins == coins - price and stock.reservation_count() == 1 and not battle.disabled
		and _home.purchase_button(0).disabled, "Comprar diretamente atualiza saldo, reserva e ação.")
	var purchased := _home.purchase_button(0)
	var unaffordable := _home.purchase_button(1)
	_check(purchased.disabled and purchased.text == "✓" and purchased.icon == null and (_home.offers.get_child(0).get_node("%State") as Label).text == "P04_RESERVED"
		and unaffordable.disabled and (_home.offers.get_child(1).get_node("%State") as Label).text.is_empty(),
		"Estados de oferta comprada e sem saldo, sem aviso visual redundante.")
	var price_content := unaffordable.get_node("PriceContent") as CenterContainer
	var header_coin := _home.get_node("%CoinsValue").get_parent().get_parent().get_node("Icon") as TextureRect
	_check(price_content.visible and not purchased.get_node("PriceContent").visible
		and (price_content.get_node("Row/Coin") as TextureRect).texture == header_coin.texture
		and (price_content.get_node("Row/Amount") as Label).text == str(stock.price(1)),
		"Preço e moeda da loja permanecem visíveis no botão desabilitado.")
	var after_purchase := _profile.snapshot()
	_click(purchased)
	await _settle()
	_check(_profile.snapshot() == after_purchase, "Contrato adquirido não pode ser comprado novamente.")
	var reloaded := SoulContractProfile.new()
	_check(reloaded.open_game() and reloaded.snapshot() == _profile.snapshot(), "Compra gravada no perfil descartável.")
	battle.grab_focus()
	_key(KEY_ENTER)
	await _settle()
	_check(not _home.visible and _screen.visible and is_instance_valid(_arena)
		and not _arena.combat.running and _profile.team().size() == 1, "Preparação real com confirmação separada.")
	if _screen.visible:
		_click(_screen.back_button)
	await _settle()
	_check(_home.visible and stock.reservation_count() == 1, "Volta ao Sanctuary com a reserva.")

	# Fixture de progresso para exercitar a lista completa e os slots reais em memória.
	var upgrades: Array[StringName] = [&"relic_slot_2", &"relic_slot_3"]
	for index in range(1, 9):
		upgrades.append(StringName("offer_%d" % index))
	_check(_profile.mastery.restore_isolated([], upgrades), "Cadeias válidas para a fixture de estoque.")
	stock.apply_mastery(_profile.mastery)
	_render_shop()
	for index in stock.offer_count():
		if stock.offer(index).type == PackDefinition.Type.EPIC:
			var locked := _home.purchase_button(index)
			_check(locked.disabled and (_home.offers.get_child(index).get_node("%State") as Label).text == "P04_LOCKED",
				"Um contrato acima da capacidade exibe o estado bloqueado.")
			_check(locked.tooltip_text == _home.tr(&"SANCTUARY_CONTRACT_CAPACITY") % stock.price(index),
				"A oferta explica o limite real de capacidade.")
	upgrades.append_array([&"capacity_1", &"capacity_2"])
	_check(_profile.mastery.restore_isolated([], upgrades), "Amplia capacidade para a captura.")
	stock.apply_mastery(_profile.mastery)
	var relics := {"version": 1, "owned": [&"ashen_chalice", &"sanctuary_stone"],
		"equipped": [&"ashen_chalice", &"sanctuary_stone"], "misses": 0, "receipt": {}}
	_check(_profile._relics.restore(relics, _profile.relic_capacity(), _profile.cycle, true),
		"Carga a apresentar relíquias equipadas e capacidade real.")
	_render_shop()
	await _settle()
	_check(_home.offers.get_child_count() == 10, "Lista contém todas as dez ofertas reais.")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1360, 900),
			Vector2i(960, 540), Vector2i(1600, 720)]:
		root.size = size
		await _settle()
		var bounds := root.get_visible_rect()
		var footer := _home.find_child("Footer") as Control
		var main := _home.find_child("MainContent") as HBoxContainer
		var left := main.get_child(0) as PanelContainer
		var right := main.get_child(1) as PanelContainer
		_check(bounds.encloses(footer.get_global_rect()) and bounds.encloses(main.get_global_rect())
			and absf(left.size.x / (left.size.x + right.size.x) - 0.36) < 0.05,
			"Rodapé e colunas 36/64 dentro da janela em " + str(size))
		if size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
			_check(await _capture(size), "Captura exata em " + str(size))
		var bar := _home.offer_scroll.get_v_scroll_bar()
		_home.offer_scroll.scroll_vertical = maxi(0, int(bar.max_value - bar.page))
		await _settle()
		var last := _home.purchase_button(stock.offer_count() - 1)
		_check(_home.offer_scroll.get_global_rect().encloses(last.get_global_rect()), "A última oferta está acessível.")
		_home.offer_scroll.scroll_vertical = 0
	var settings := root.get_node("SettingsManager") as AshenSettings
	settings.preview_locale("pt_BR")
	root.size = Vector2i(1280, 720)
	_render_shop()
	await _settle()
	var localized_offer := _home.purchase_button(0)
	_check(_home.tr(battle.text) == "Batalhar · Entrar na arena"
		and localized_offer.accessibility_name.contains("Contrato Comum")
		and root.get_visible_rect().encloses(battle.get_global_rect()),
		"PT-BR localiza ações e ofertas com espaço para confirmação.")
	_check(await _capture(root.size), "Captura em PT-BR.")
	settings.preview_locale("de")
	_render_shop()
	await _settle()
	_check(_home.tr(&"SANCTUARY_SHOP_HEADING") == "Soul Contract Shop"
		and root.get_visible_rect().encloses(battle.get_global_rect()), "Fallback inglês em catálogo parcial.")
	if not _failed:
		print("GODOT_SANCTUARY_HOME_OK")
	quit(1 if _failed else 0)


func _settle() -> void:
	for frame in 4:
		await process_frame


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


func _capture(size: Vector2i) -> bool:
	var dir := OS.get_environment("ASHEN_SANCTUARY_PREVIEW_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "sanctuary-%s-%dx%d.png" % [TranslationServer.get_locale(), size.x, size.y]
	return image.get_size() == size and image.save_png(dir.path_join(file)) == OK


func _check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		_failed = true
	return ok
