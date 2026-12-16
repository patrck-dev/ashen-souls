extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const OVERLAY_PATH := "SessionUI/Screen/RunOverlay"

var _capture_dir: String
var _path: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture-dir":
		_capture_dir = args[1]
	_path = "user://sanctuary-qa-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_test")


func _test() -> void:
	if not _capture_dir.is_empty():
		var dimensions := _capture_dir.get_file().split("x")
		if dimensions.size() == 2 and dimensions[0].is_valid_int() and dimensions[1].is_valid_int():
			root.size = Vector2i(int(dimensions[0]), int(dimensions[1]))
			await _layout()
			print("CAPTURA VIEWPORT ", root.size)
	var game := _new_session()
	var menu: Control = game.get_node("SessionUI/Menu")
	var overlay: Control = game.get_node(OVERLAY_PATH)
	var offers: GridContainer = menu.get_node("%Offers")
	var inventory: GridContainer = menu.get_node("%Inventory")
	var stock: ShopStock = game.shop
	await _layout()
	if not _check(stock.coins == 5 and offers.get_child_count() == 2, "Santuário inicial"):
		return
	if not _check(not game.start_preparation() and inventory.get_child_count() == 0, "Reserva vazia"):
		return
	_click(offers.get_child(0))
	_click(offers.get_child(0))
	if not _check(stock.coins == 2 and inventory.get_child_count() == 1 and offers.get_child(1).disabled, "Compra com clique repetido"):
		return
	await _capture("00-loja-apos-compra")
	game.mastery_crystals = 5
	menu.render()
	_click(menu.get_node("%CollectionTab"))
	await _layout()
	_click(menu.get_node("%Tree"))
	await _layout()
	if not _check(stock.coins == 2 and inventory.get_child_count() == 1, "Abas preservam economia"):
		return
	if not game.buy_upgrade(&"capacity_1") or not game.buy_offer(1):
		_fail("A nova capacidade deve liberar a segunda compra.")
		return
	if not _check(menu.get_node("%MasteryPage").visible, "A aba Maestrias recebe clique"):
		return
	await _capture("01-santuario-maestrias")
	var seed := _duplicate_seed(game)
	if not game.start_preparation(seed):
		_fail("Entrada na arena.")
		return
	if not _check(game.opened_count == 0 and not game.arena.combat.running, "Arena congelada"):
		return
	game.arena.combat.advance(20.0)
	if not _check(game.arena.combat.elapsed_seconds == 0.0 and game.arena.combat.heroes_layer.get_child_count() == 0
		and not game.arena.get_node("CombatFeedback").visible, "Relógio, unidades e HUD antes do combate"):
		return
	await _capture("03-recrutamento-fechado")
	var flow: HFlowContainer = overlay.get_node("%Flow")
	var fight: Button = overlay.get_node("%Fight")
	_click(flow.get_child(0))
	_click(flow.get_child(1))
	overlay.get_node("%OpenAll").pressed.emit()
	if not _check(game.opening_index == 0 and game.opened_count == 1 and fight.disabled and not game.launch_combat(),
		"Abertura serializada bloqueia ações concorrentes"):
		return
	await create_timer(0.18).timeout
	await _capture("04-recrutamento-abrindo")
	var first := game.revealed_pack(0)
	var key := HeroCollection.key_for(first.hero_class.id, first.rarity)
	var saved := ProgressSave.read(_path)
	if not _check(saved.collection[key] == 1 and PackedInt32Array(saved.opened) == PackedInt32Array([0]), "Persistência antes da apresentação"):
		return
	game.free()
	game = _new_session()
	overlay = game.get_node(OVERLAY_PATH)
	menu = game.get_node("SessionUI/Menu")
	if not _check(game.opened_count == 1 and game.collection.counts[key] == 1, "Reinício durante apresentação"):
		return
	if not game.start_preparation(21):
		_fail("Retomada da reserva.")
		return
	await _layout()
	_click(overlay.get_node("%OpenAll"))
	await create_timer(0.95).timeout
	fight = overlay.get_node("%Fight")
	if not _check(game.opened_count == 2 and game.seed_value == seed and not fight.disabled, "Abrir todos só resolve os restantes"):
		return
	var recruited := 0
	for count in game.collection.counts.values():
		recruited += count
	if not _check(recruited == 2 and game.collection.counts.size() == 1
		and game.collection.counts[key] == 2, "Duplicatas são recrutamentos com uma descoberta"):
		return
	await _capture("05-recrutamento-pronto")
	var arena := game.arena
	_click(fight)
	if not _check(game.arena == arena and arena.combat.running and arena.combat.heroes_layer.get_child_count() == 2,
		"Mesma arena com um herói por pacote"):
		return
	var a: CombatHero = arena.combat.heroes_layer.get_child(0)
	var b: CombatHero = arena.combat.heroes_layer.get_child(1)
	if not _check(not (a.sprite.global_transform * a.get_sprite_rect()).intersects(b.sprite.global_transform * b.get_sprite_rect()), "Posições sem sobreposição"):
		return
	await create_timer(2.2).timeout
	await _capture("06-combate")
	arena.tower.health.take_damage(arena.tower.health.current)
	await arena.tower.destruction_display.timeout
	if not _check(game.result and game.result.outcome == RunProgress.Outcome.DEFEAT
		and game.result.run_id == 1 and game.result.new_record and game.result.discoveries == [key], "Resultado e recorde"):
		return
	await _capture("07-derrota")
	_click(overlay.get_node("%Back"))
	await _layout()
	if not _check(game.phase == GameSession.Phase.MENU, "Retorno ao Santuário"):
		return
	if not _check(menu.get_node("%MasteryPage").visible and game.shop.coins == 7 and game.run_id == 2, "Maestrias padrão e novo ciclo"):
		return
	_click(menu.get_node("%CollectionTab"))
	await _layout()
	var codex: HeroCodex = menu.get_node("%Codex")
	if not _check(codex.is_visible_in_tree() and codex._slots.size() == 14 and game.collection.unread.has(key), "A aba Coleção abre com 14 classes e novidades"):
		return
	var slot: InventorySlot = codex._slots[first.hero_class.id]
	_click(slot)
	await _layout()
	if not _check(game.collection.unread.is_empty() and codex._detail.visible, "Ficha consulta só heróis descobertos: seleção=%s visível=%s slot=%s notícias=%s" % [codex._selected, codex._detail.visible, slot.get_global_rect(), game.collection.unread]):
		return
	await _capture("02-santuario-colecao")
	_click(codex._shortcut)
	await _layout()
	if not _check(menu.get_node("%MasteryPage").visible and menu.get_node("%MasteryPage")._selected == &"heroes_atk",
		"Atalho centra em ancestral revelado: %s" % menu.get_node("%MasteryPage")._selected):
		return
	if not game.buy_offer(0) or not game.start_preparation(88) or not game.open_pack(0) or not game.launch_combat():
		_fail("Segunda run.")
		return
	for _index in 50:
		game.arena.combat.progress.collect_crystal(1)
	game.arena.combat.advance(0.0)
	var boss: CombatBoss = game.arena.combat._bosses[0]
	boss.health.take_damage(boss.health.current)
	await _layout()
	if not _check(game.result and game.result.new_record and game.best_level == 3
		and game.result.outcome == RunProgress.Outcome.VICTORY, "Vitória atualiza o recorde"):
		return
	await _capture("08-vitoria")
	game.free()
	game = _new_session()
	if not _check(game.best_level == 3 and game.run_id == 3 and game.shop.coins == 7
		and game.collection.counts[key] >= 2, "Recorde, moedas e coleção sobrevivem ao reinício"):
		return
	game.free()
	if not await _check_automatic_order():
		return
	print("GODOT_SANCTUARY_OK")
	quit()


func _check_automatic_order() -> bool:
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.mastery_crystals = 5
	if not game.buy_upgrade(&"capacity_1") or not game.buy_offer(0) or not game.buy_offer(1) or not game.start_preparation(21):
		return _check(false, "Reserva para abrir todos")
	await _layout()
	var overlay: Control = game.get_node(OVERLAY_PATH)
	_click(overlay.get_node("%OpenAll"))
	if not _check(game.opening_index == 0 and game.revealed_pack(1) == null, "Fila começa pelo primeiro pacote"):
		return false
	await create_timer(0.94).timeout
	if not _check(game.opening_index == 1 and game.opened_count == 2 and not game.launch_combat(),
		"A última apresentação mantém Batalhar bloqueado"):
		return false
	await create_timer(0.90).timeout
	var fight: Button = overlay.get_node("%Fight")
	return _check(game.opening_index == -1 and not fight.disabled, "Fila libera Batalhar ao concluir")


func _duplicate_seed(game: GameSession) -> int:
	for seed in 1024:
		var draws := game.pack_pool.draw_for_packs(seed, game.shop.reservations())
		if draws[0].hero_class == draws[1].hero_class and draws[0].rarity == draws[1].rarity:
			return seed
	return -1


func _new_session() -> GameSession:
	var game: GameSession = SESSION.instantiate()
	game.save_path = _path
	root.add_child(game)
	return game


func _capture(stem: String) -> void:
	await _layout()
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(_capture_dir.path_join(stem + ".png")) != OK:
		_fail("Falha na captura: " + stem)


func _layout() -> void:
	await process_frame
	await process_frame


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_fail(message)
	return ok


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
