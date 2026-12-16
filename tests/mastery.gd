extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
var _path: String

func _initialize() -> void:
	_path = "user://a02-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_test")

func _test() -> void:
	var game := _new_session()
	await process_frame
	var catalog := game.mastery.catalog
	if not _check_legacy_shop(game) or not _check_write_failure(game):
		return
	if not catalog.is_valid() or catalog.upgrades.size() != 89 or game.mastery.find(&"mastery_gain"):
		_fail("O catálogo deve ter 89 posições e excluir Maestria I.")
		return
	var menu: Control = game.get_node("SessionUI/Menu")
	var tree: Control = menu.get_node("%MasteryPage")
	menu.get_node("%Tree").pressed.emit()
	await process_frame
	await process_frame
	var board: Control = tree.get_node("%Board")
	var canvas: Control = tree.get_node("%Pan")
	var pan_point := canvas.get_global_rect().position + Vector2(50, 40)
	var initial := board.position
	if _visible_nodes(board) != 1 or not game.mastery.is_revealed(&"capacity_1"):
		_fail("Somente a raiz deve estar visível.")
		return
	if not await _capture("perfil-novo"):
		return
	_mouse(pan_point, true)
	_move(pan_point + Vector2(28, 31))
	_mouse(pan_point + Vector2(28, 31), false)
	if board.position != initial + Vector2(28, 31):
		_fail("Arraste do fundo.")
		return
	var first_upgrade: Button = board.get_node("capacity_1")
	var pointer := first_upgrade.get_global_rect().get_center()
	var icon: TextureRect = first_upgrade.get_child(0)
	if icon.modulate == Color.WHITE or not icon.texture is AtlasTexture or not (initial - canvas.size * 0.5).is_zero_approx():
		_fail("A raiz deve abrir centrada e dessaturada, com uma região do atlas.")
		return
	var world_point := board.get_global_transform().affine_inverse() * pointer
	_mouse(pointer, true, MOUSE_BUTTON_WHEEL_UP)
	if board.scale.x <= 1.0 or not (board.get_global_transform() * world_point).is_equal_approx(pointer):
		_fail("Zoom ancorado no cursor.")
		return
	_move(pointer)
	if icon.modulate != Color.WHITE:
		_fail("Entrar no nó deve colorir o ícone mesmo sem saldo.")
		return
	if not await _capture("tooltip-sem-saldo"):
		return
	_mouse(pointer, true)
	_mouse(pointer, false)
	if game.shop.max_coins != 5 or not tree.get_node("%Tip").visible or tree.get_node("%Price").modulate.g >= 0.8:
		_fail("Tooltip imediato e custo em vermelho com saldo insuficiente.")
		return
	game.mastery_crystals = 5
	tree.render()
	_mouse(pointer, true)
	_move(pointer + Vector2(8, 0))
	_move(pointer)
	_mouse(pointer, false)
	if game.mastery_crystals != 5:
		_fail("Arrastar sobre o nó e voltar não pode comprar.")
		return
	_mouse(pointer, true)
	_mouse(pointer, false)
	if game.shop.max_coins != 7 or game.shop.coins != 7 or game.mastery_crystals != 0 or _visible_nodes(board) != 5:
		_fail("Compra da raiz: capacidade %s, moedas %s, cristais %s, nós %s; %s; ponto %s, raiz %s, pan %s." % [game.shop.max_coins, game.shop.coins, game.mastery_crystals, _visible_nodes(board), game.save_notice, pointer, first_upgrade.get_global_rect(), canvas.get_global_rect()])
		return
	if tree.get_node("%Price").visible or tree.get_node("%Crystal").visible or not await _capture("tooltip-adquirido"):
		_fail("O tooltip adquirido deve ocultar o preço.")
		return
	_move(pan_point)
	var option: Button = board.get_node("offer_1")
	var option_icon: TextureRect = option.get_child(0)
	if icon.modulate != Color.WHITE or option_icon.modulate == Color.WHITE or tree.get_node("%Tip").visible:
		_fail("A saída deve ocultar o tooltip e preservar a cor apenas da aquisição.")
		return
	if not await _check_pan(tree, board, canvas) or not await _capture("raiz-comprada"):
		return
	var child_point := option.get_global_rect().get_center()
	_move(child_point)
	var tip: Control = tree.get_node("%Tip")
	var tip_scale := tip.get_global_transform().get_scale()
	for step in 4:
		_mouse(child_point, true, MOUSE_BUTTON_WHEEL_UP)
	if option_icon.modulate != Color.WHITE or not tip_scale.is_equal_approx(tip.get_global_transform().get_scale()):
		_fail("Zoom no filho deve manter tooltip em escala de tela.")
		return
	if not await _capture("zoom"):
		return
	game.mastery_crystals = 1000
	tree.render()
	if game.buy_upgrade(&"capacity_1") or game.buy_upgrade(&"offer_4"):
		_fail("Compras duplicadas e pré-requisitos precisam ser bloqueados.")
		return
	if not game.buy_offer(0):
		_fail("Common inicial.")
		return
	for node in catalog.upgrades:
		if node.hero_order > 0:
			continue
		var old_slots := game.shop.offer_count()
		var old_bonus := game._tier_bonuses()
		if node.id != &"capacity_1" and not game.buy_upgrade(node.id):
			_fail("Compra da cadeia: " + String(node.id))
			return
		if String(node.id).begins_with("offer_") and game.shop.offer_count() != old_slots + 1:
			_fail("Cada compra de oferta deve acrescentar um slot.")
			return
		for kind in ShopStock.PACK_DEFINITIONS.size():
			var effects := [MasteryUpgrade.Effect.COMMON_TIER, MasteryUpgrade.Effect.RARE_TIER, MasteryUpgrade.Effect.EPIC_TIER]
			var expected: int = old_bonus[kind] + (node.amount if node.effect == effects[kind] else 0)
			if game._tier_bonuses()[kind] != expected:
				_fail("Bônus deve se restringir ao pacote correspondente.")
				return
	if game.shop.max_coins != 20 or game.shop.coins != 17 or game.shop.offer_count() != 10:
		_fail("A cadeia deve terminar em 20 moedas e dez ofertas, preservando o débito.")
		return
	if not await _check_far_pan(tree, board, canvas):
		return
	var counts := [0, 0, 0]
	for index in game.shop.offer_count():
		counts[game.shop.offer(index).type] += 1
	if counts != [4, 4, 2] or game.shop.state(0) != ShopStock.OfferState.RESERVED:
		_fail("A sequência deve preservar slots vendidos e chegar a 4/4/2.")
		return
	var weights: Dictionary[PackDefinition.Type, int] = {PackDefinition.Type.COMMON: 100}
	var pack := game.shop.offer(0)
	var order: Array[PackDefinition] = []
	order.resize(250)
	order.fill(pack)
	var draws := game.pack_pool.draw_for_packs(12, order, weights)
	for draw in draws:
		if draw.hero_class.tier != 2 or not pack.allows(draw.hero_class.id, draw.rarity):
			_fail("O peso máximo deve respeitar a fronteira e a matriz.")
			return
	if draws.size() != order.size():
		_fail("Os pesos extremos devem produzir todos os sorteios.")
		return
	for definition in ShopStock.PACK_DEFINITIONS:
		var top := 1 if definition.type == PackDefinition.Type.COMMON else 2
		for bonus in [0, 5, 15, 150]:
			var adjusted := definition.adjusted_weights(top, bonus)
			var total := 0.0
			for weight in adjusted:
				total += weight
				if weight < 0:
					_fail("Peso negativo.")
					return
			if not is_equal_approx(total, 100.0) or adjusted[top] != minf(100, definition.tier_weights[top] + bonus):
				_fail("Os pesos devem conservar a soma e saturar o maior tier elegível.")
				return
		order.resize(12000)
		order.fill(definition)
		var bonus: Dictionary[PackDefinition.Type, int] = {definition.type: 15}
		var baseline := game.pack_pool.draw_for_packs(31, order)
		var boosted := game.pack_pool.draw_for_packs(31, order, bonus)
		var target_tier := 2 if definition.type == PackDefinition.Type.COMMON else 3
		var before := 0
		var after := 0
		for setup in baseline:
			before += int(setup.hero_class.tier == target_tier)
		for setup in boosted:
			if not definition.allows(setup.hero_class.id, setup.rarity):
				_fail("O bônus não deve alterar a matriz.")
				return
			after += int(setup.hero_class.tier == target_tier)
		if boosted.size() != order.size() or absf(float(after - before) / order.size() - 0.15) > 0.02:
			_fail("O bônus deve transferir cerca de 15 p.p. na amostra.")
			return
	for step in 16:
		_mouse(pointer, true, MOUSE_BUTTON_WHEEL_DOWN)
	tree._move_board(canvas.size * 0.5 + Vector2(110, 12))
	_move(pan_point)
	if OS.get_cmdline_user_args().has("--capture-dir"):
		var previous := game._snapshot()
		var valid_path := game.save_path
		game.save_path = ""
		game.mastery_crystals = 1878
		for node in catalog.upgrades:
			if node.hero_order > 0 and not game.buy_upgrade(node.id):
				_fail("Comprar cadeia completa para a captura.")
				return
		tree._move_board(canvas.size * 0.5 + Vector2(-165, 0))
		_move(pan_point)
		if _visible_nodes(board) != 89 or not await _capture("arvore-hero-masteries"):
			_fail("Exibir o catálogo completo na captura.")
			return
		game.save_path = valid_path
		if not game._restore_snapshot(previous):
			_fail("Restaurar perfil da regressão.")
			return
	if not game.start_preparation(158) or not game.open_pack(0):
		_fail("Preparação com melhorias.")
		return
	var old_setup := game.revealed_pack(0)
	var old_balance := game.mastery_crystals
	root.remove_child(game)
	game.queue_free()
	game = _new_session()
	if game.mastery.acquired().size() != 33 or game.mastery_crystals != old_balance or game.shop.coins != 17:
		_fail("Carregar melhorias e saldo sem duplicatas.")
		return
	if game.revealed_pack(0).rarity != old_setup.rarity or not game.start_preparation() or not game.launch_combat():
		_fail("Preservar raridade e abertura no save.")
		return
	var hero: CombatHero = game.arena.combat.heroes_layer.get_child(0)
	var expected_projectile := old_setup.projectile_speed if old_setup.hero_class.attack == HeroConfig.Attack.MELEE else old_setup.projectile_speed * 1.1
	if (
		hero.health.maximum != old_setup.max_hp + 1 or hero.loadout.attack_damage != old_setup.attack_damage + 1
		or not is_equal_approx(hero.loadout.attack_reach, old_setup.attack_reach + old_setup.hero_class.attack_reach * 0.1)
		or not is_equal_approx(hero.loadout.move_speed, old_setup.move_speed + old_setup.hero_class.move_speed * 0.1)
		or not is_equal_approx(hero.loadout.projectile_speed, expected_projectile)
		or game.arena.tower.health.maximum != 35 or game.arena.tower.attack_damage != 2
		or not is_equal_approx(game.arena.tower.attack_interval, 2.0 / 1.1)
		or not is_equal_approx(game.arena.combat.reposition_interval, 3.8)
	):
		_fail("Efeitos configurados devem ser aplicados uma vez na arena.")
		return
	game.arena.combat.progress.collect_crystal(1)
	game.arena.tower.health.take_damage(35)
	await game.arena.tower.destruction_display.timeout
	if game.result.mastery_awarded != 1 or game.shop.coins != 20:
		_fail("Crédito bruto, sem Maestria I, com renovação de moedas.")
		return
	game.return_to_menu()
	if not game.restart_progress():
		_fail("Recomeçar precisa salvar o novo perfil.")
		return
	var fresh := _new_session()
	if fresh.mastery_crystals != 0 or fresh.shop.coins != 5 or not fresh.mastery.acquired().is_empty():
		_fail("O reinício deve persistir a ficha limpa.")
		return
	if not await _check_interrupted_run(fresh) or not _check_protected_backup(fresh):
		return
	print("GODOT_MASTERY_OK")
	quit()

func _check_legacy_shop(game: GameSession) -> bool:
	var legacy := {"version": 2, "acquired": ["offer_1", "offer_2", "tower_hp"],
		"mastery": 12, "coins": 2, "bought": [4], "drawn": [], "opened": [], "seed": 88}
	if not game._restore_snapshot(legacy) or not game.mastery.is_revealed(&"tower_hp") or game.mastery.owns(&"capacity_1"):
		_fail("Direitos adquiridos antes da nova raiz devem continuar visíveis.")
		return false
	var converted := game._snapshot()
	if converted.bought != [3] or game.shop.reservations()[0].type != PackDefinition.Type.COMMON:
		_fail("O antigo índice 4 deve continuar sendo o Common pago.")
		return false
	if not game._restore_snapshot(converted) or game._snapshot() != converted:
		_fail("Recarregar a conversão deve ser idempotente.")
		return false
	legacy.acquired = ["capacity_1", "offer_1", "offer_2", "offer_3", "offer_4"]
	legacy.bought = [3]
	legacy.coins = 0
	if not game._restore_snapshot(legacy) or game.shop.reservations()[0].type != PackDefinition.Type.EPIC or game.shop.purchased_slots() != [5]:
		_fail("Epic pago no antigo índice 3 deve continuar reservado.")
		return false
	return game.restart_progress()

func _check_write_failure(game: GameSession) -> bool:
	game.mastery_crystals = 5
	var previous := game._snapshot()
	var path := game.save_path
	game.save_path = path.path_join("diretorio-inexistente/save.json")
	var purchased := game.buy_upgrade(&"capacity_1")
	game.save_path = path
	if purchased or game.save_notice.is_empty() or game._snapshot() != previous:
		_fail("Falha de gravação deve cancelar o débito e os efeitos.")
		return false
	return game.restart_progress()

func _check_interrupted_run(game: GameSession) -> bool:
	if not game.buy_offer(0) or not game.start_preparation(88) or not game.open_pack(0) or not game.launch_combat():
		_fail("Preparar interrupção imediatamente após o início.")
		return false
	var resumed := _new_session()
	if resumed.mastery_crystals != 0 or resumed.shop.reservation_count() != 1 or resumed.opened_count != 1:
		_fail("Sair da run antes de baixas deve recuperar a reserva sem pagar cristais.")
		return false
	game.arena.tower.health.take_damage(game.arena.tower.health.maximum)
	await game.arena.tower.destruction_display.timeout
	if game.result.mastery_awarded != 0 or game.mastery_crystals != 0:
		_fail("Derrota imediata sem participação deve render zero.")
		return false
	return true

func _check_protected_backup(game: GameSession) -> bool:
	var saved := game._snapshot()
	saved.mastery = 5
	var path := _path + ".recuperacao"
	if ProgressSave.store(path, saved) != OK:
		_fail("Preparar backup de teste.")
		return false
	var unsupported := saved.duplicate(true)
	unsupported.shop_layout = 99
	if ProgressSave.store(path, unsupported) != OK:
		_fail("Preparar marcador incompatível.")
		return false
	var recovered: GameSession = SESSION.instantiate()
	recovered.save_path = path
	root.add_child(recovered)
	if recovered.mastery_crystals != 5 or recovered.save_notice.is_empty() or recovered.buy_upgrade(&"capacity_1"):
		_fail("O backup deve proteger o perfil e bloquear débito permanente.")
		return false
	if ProgressSave.read(path).shop_layout != 99:
		_fail("O arquivo incompatível deve permanecer intacto.")
		return false
	return true

func _new_session() -> GameSession:
	var game: GameSession = SESSION.instantiate()
	game.save_path = _path
	root.add_child(game)
	return game

func _check_pan(tree: Control, board: Control, canvas: Control) -> bool:
	var start := canvas.get_global_rect().position + Vector2(50, 40)
	for shift in [Vector2.ZERO, Vector2(31, 23), Vector2(-39, -30)]:
		_drag(start, start + shift)
		if DisplayServer.get_name() != "headless" and not await _link_drawn(board.get_node("capacity_1"), board.get_node("capacity_2"), Color("#9999a0")):
			_fail("A conexão entre Reservas I e II sumiu após deslocamento %s." % [shift])
			return false
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.ONE, -Vector2.ONE]:
		_drag(start, start + direction * 5000.0)
		if not _has_fully_visible_node(board, canvas):
			_fail("O arraste até %s tirou todos os nós da tela." % [direction])
			return false
	var middle := canvas.get_global_rect().get_center()
	for index in 18:
		_mouse(middle, true, MOUSE_BUTTON_WHEEL_UP)
	_drag(start, start + Vector2(5000, -5000))
	if not _has_fully_visible_node(board, canvas):
		_fail("O limite falhou no zoom máximo.")
		return false
	tree.reset_view()
	_move(start)
	return true


func _drag(from: Vector2, to: Vector2) -> void:
	if from == to:
		return
	_mouse(from, true)
	_move(to)
	_mouse(to, false)


func _has_fully_visible_node(board: Control, canvas: Control) -> bool:
	var bounds := canvas.get_global_rect().grow(0.01)
	for button: Control in board.get_children():
		if button.visible and bounds.encloses(button.get_global_rect()):
			return true
	return false


func _check_far_pan(tree: Control, board: Control, canvas: Control) -> bool:
	tree.reset_view()
	var start := canvas.get_global_rect().get_center()
	_drag(start, start + Vector2(maxf(650.0, canvas.size.x * 0.5 + 30.0), 0))
	if canvas.get_global_rect().has_point(board.global_position) or not _has_fully_visible_node(board, canvas):
		_fail("O ramo externo deve continuar acessível com a origem fora do painel.")
		return false
	if DisplayServer.get_name() != "headless":
		if not await _link_drawn(board.get_node("offer_7"), board.get_node("offer_8"), Color("#6cc28a")):
			_fail("A conexão externa deve permanecer visível com a origem fora do painel.")
			return false
	if not await _capture("arraste-ramo-externo"):
		return false
	tree.reset_view()
	return true


func _link_drawn(first: Control, second: Control, color: Color) -> bool:
	var middle := first.get_global_rect().get_center().lerp(second.get_global_rect().get_center(), 0.5)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var pixel := Vector2i(middle * Vector2(frame.get_size()) / root.get_visible_rect().size)
	for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var sample := frame.get_pixelv(pixel + offset)
		if sample.is_equal_approx(color):
			return true
	return false


func _mouse(point: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func _visible_nodes(board: Control) -> int:
	var total := 0
	for button: Control in board.get_children():
		total += int(button.visible)
	return total

func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event, true)

func _capture(label: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-dir":
		return true
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(args[1].path_join(label + ".png")) != OK:
		_fail("Falha na captura.")
		return false
	return true

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
