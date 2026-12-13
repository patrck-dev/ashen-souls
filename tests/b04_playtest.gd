extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const FIRST_SEED := 704
const WIN_SEED := 21
const STEP := 1.0 / 60.0
const GUARDIAN_REPOSITION_FRAME := 50 * 60


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	# As seeds de referência usam a composição 16:9 para manter as mesmas rotas de spawn.
	root.mode = Window.MODE_WINDOWED
	root.borderless = false
	root.size = Vector2i(1280, 720)
	await _layout()
	var game: GameSession = SESSION.instantiate()
	# Esta validação parte de um perfil novo em memória.
	game.save_path = ""
	root.add_child(game)
	await _layout()
	var menu: Control = game.get_node("SessionUI/Menu")
	var screen: Control = game.get_node("SessionUI/Screen")
	var offers: GridContainer = menu.get_node("%Offers")
	var common: Button = offers.get_child(0)
	_click(common)
	if not await _prepare(game, screen, FIRST_SEED, false):
		return
	if not await _run_to_result(game, RunProgress.Outcome.DEFEAT, 2):
		return
	await _layout()
	if not _check_bounds(screen) or not await _capture("ashen-souls-b04-derrota.png"):
		return
	_click(screen.get_node("RunOverlay/%Back"))
	if game.mastery_crystals < 20 or game.shop.coins != 5:
		_fail("A derrota deve financiar a primeira progressão e renovar a loja.")
		return
	for id in [&"capacity_1", &"tower_atk", &"tower_hp"]:
		if not game.buy_upgrade(id):
			_fail("A maestria da primeira run deve pagar " + String(id))
			return
	if not game.buy_offer(0) or not game.buy_offer(1):
		_fail("A nova capacidade deve pagar dois Common.")
		return
	if not await _prepare(game, screen, WIN_SEED, true):
		return
	if not await _run_to_result(game, RunProgress.Outcome.VICTORY, 3):
		return
	await _layout()
	if not _check_bounds(screen) or not await _capture("ashen-souls-b04-vitoria.png"):
		return
	_click(screen.get_node("RunOverlay/%Back"))
	for id in [&"offer_1", &"offer_2", &"offer_3", &"offer_4"]:
		if not game.buy_upgrade(id):
			_fail("A progressão das duas runs deve pagar " + String(id))
			return
	if not game.buy_offer(5) or game.shop.reservations()[0].type != PackDefinition.Type.EPIC:
		_fail("O Epic desbloqueado deve estar comprável e ser reservado.")
		return
	if not await _check_full_team(game, screen):
		return
	if DisplayServer.get_name() != "headless" and not await _check_window(menu):
		return
	print("GODOT_B04_PLAYTEST_OK")
	quit()


func _check_full_team(game: GameSession, screen: Control) -> bool:
	# Perfil isolado para alcançar o limite do protótipo sem repetir o grind.
	if not game.restart_progress():
		return _fail("Reiniciar o perfil de teste.")
	game.mastery_crystals = 1000
	for upgrade in game.mastery.catalog.upgrades:
		if upgrade.hero_order > 0:
			continue
		if not game.buy_upgrade(upgrade.id):
			return _fail("Comprar melhoria do perfil completo: " + String(upgrade.id))
	for slot in [0, 1, 2, 3, 7]:
		if not game.buy_offer(slot):
			return _fail("Reservar quatro Common e um Rare.")
	if game.shop.reservation_count() != 5 or game.shop.coins != 3:
		return _fail("A maior formação com o estoque e a capacidade atuais tem cinco heróis.")
	if not await _prepare(game, screen, 88, false):
		return false
	if game.arena.combat.heroes_layer.get_child_count() != 5:
		return _fail("Todos os heróis revelados devem entrar na arena.")
	return await _run_to_result(game, RunProgress.Outcome.VICTORY, 3)


func _prepare(game: GameSession, screen: Control, seed_value: int, capture: bool) -> bool:
	# A seed controlada substitui somente o sorteio interno inicial.
	if not game.start_preparation(seed_value):
		return _fail("A compra deve permitir preparar a run.")
	await _layout()
	var packs: HFlowContainer = screen.get_node("RunOverlay/%Flow")
	var start: Button = screen.get_node("RunOverlay/%Fight")
	if not start.disabled or game.arena.combat.running or not _check_bounds(screen):
		return _fail("A preparação deve bloquear combate antes das aberturas.")
	for card: RunPackCard in packs.get_children():
		_click(card)
		await create_timer(0.9).timeout
		await _layout()
		var setup := game.revealed_pack(card.get_index())
		if not setup or card.stats.text != "%d HP  ·  %d ATK" % [
			game.starting_hp_for(setup), game.starting_attack_for(setup),
		]:
			return _fail("O cartão deve mostrar HP e ATK com as melhorias da próxima run.")
		if not card.tooltip_text.contains(HeroSkill.for_class(setup.hero_class.id).title):
			return _fail("O cartão precisa identificar a habilidade da classe.")
	if start.disabled or not start.has_focus() or not _check_bounds(screen):
		return _fail("Ao abrir o último pacote, o foco deve passar para Iniciar combate.")
	if game.prepared_pack_count() == 5 and not await _capture("ashen-souls-a03-formacao-maxima.png"):
		return false
	if capture and not await _capture("ashen-souls-b04-preparacao.png"):
		return false
	_click(start)
	return (game.phase == GameSession.Phase.COMBAT and not screen.visible) or _fail("Entrada na arena.")


func _run_to_result(game: GameSession, expected: RunProgress.Outcome, max_level: int) -> bool:
	var combat := game.arena.combat
	combat.set_physics_process(false)
	var bosses: Dictionary[int, bool] = {}
	var peak_enemies := 0
	var team := PackedStringArray()
	for setup in combat.starting_team:
		team.append("%s T%d" % [setup.hero_class.id, setup.hero_class.tier])
	for frame in 60 * 200:
		if game.phase != GameSession.Phase.COMBAT:
			break
		if game.seed_value == WIN_SEED and frame == GUARDIAN_REPOSITION_FRAME:
			if not _reposition_guardian(combat):
				return false
		combat.advance(STEP)
		peak_enemies = maxi(peak_enemies, combat.enemy_targets().size())
		if combat.progress.boss_spawn_id > 0:
			bosses[combat.progress.boss_spawn_id] = true
		if frame % 60 == 0:
			await process_frame
		if game.seed_value == WIN_SEED and frame == 720:
			if not await _capture("ashen-souls-b04-arena.png"):
				return false
	if not game.result:
		return _fail("A run não terminou na seed %d." % game.seed_value)
	print("B04 seed=%d equipe=%s desfecho=%s tempo=%.2f nivel=%d cristais=%d torre=%d inimigos_pico=%d" % [
		game.seed_value, ", ".join(team), RunProgress.Outcome.keys()[game.result.outcome],
		game.result.elapsed_seconds, game.result.level, game.result.crystals, game.result.tower_hp, peak_enemies])
	if game.result.outcome != expected or game.result.level != max_level or game.shop.coins != game.shop.max_coins:
		return _fail("Desfecho inesperado na seed %d." % game.seed_value)
	if expected == RunProgress.Outcome.VICTORY and (bosses.size() != 1 or not game.result.boss_defeated):
		return _fail("A vitória deve resolver a run após exatamente um chefe.")
	return true


func _reposition_guardian(combat: ArenaCombat) -> bool:
	# Traga o Guardian de volta à defesa antes que a perseguição o deixe isolado.
	for hero: CombatHero in combat.heroes_layer.get_children():
		if hero.loadout.hero_class.id == &"guardian":
			var destination := combat.arena.tower.global_position + Vector2(-110, 70)
			return combat.try_reposition(hero, destination) == ArenaCombat.Drop.READY \
				or _fail("A defesa da seed 21 exige reposicionar o Guardian com sucesso.")
	return _fail("O Guardian precisa estar vivo no momento do reposicionamento.")


func _check_window(menu: Control) -> bool:
	root.size = Vector2i(1500, 850)
	await _layout()
	if root.size != Vector2i(1500, 850) or menu.get_viewport_rect().size.y <= 720:
		return _fail("O redimensionamento deve expandir o viewport lógico em altura.")
	_send_f11()
	await _layout()
	if root.mode != Window.MODE_EXCLUSIVE_FULLSCREEN or not menu.get_global_rect().is_equal_approx(root.get_visible_rect()):
		return _fail("F11 deve manter os controles no viewport em tela cheia.")
	_send_f11()
	await _layout()
	return root.mode == Window.MODE_WINDOWED or _fail("F11 deve restaurar a janela.")


func _check_bounds(screen: Control) -> bool:
	var usable := screen.get_viewport_rect()
	for widget: Control in screen.find_children("*", "Control", true, false):
		if widget.is_visible_in_tree() and (widget is Button or widget is Label):
			if not usable.encloses(widget.get_global_rect()):
				return _fail("Controle recortado: " + str(widget.name))
	return true


func _send_f11() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F11
		event.pressed = down
		root.push_input(event)


func _click(button: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _layout() -> void:
	await process_frame
	await process_frame


func _capture(filename: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-dir":
		return true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return image.save_png(args[1].path_join(filename)) == OK or _fail("Falha na captura.")


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
