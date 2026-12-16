extends SceneTree

const SEED: int = 704
const SESSION: PackedScene = preload("res://scenes/session.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var session: GameSession = SESSION.instantiate()
	session.save_path = ""
	root.add_child(session)
	await process_frame
	var screen: Control = session.get_node("SessionUI/Screen")
	var menu: Control = session.get_node("SessionUI/Menu")
	var begin: Button = menu.get_node("%Begin")
	var mastery: Label = menu.get_node("%Mastery")
	var coins: Label = menu.get_node("%Coins")
	var offers: GridContainer = menu.get_node("%Offers")
	var first_offer: Button = offers.get_child(0)
	var second_offer: Button = offers.get_child(1)
	if (
		session.phase != GameSession.Phase.MENU or session.mastery_crystals != 0
		or not menu.visible or screen.visible or not first_offer.has_focus()
		or coins.text != "5 / 5" or mastery.text != "0 PM" or not begin.disabled
		or offers.get_child_count() != 2 or first_offer.disabled or second_offer.disabled
	):
		_fail("A loja deve abrir com cinco moedas, duas ofertas Common e zero de maestria.")
		return
	if (
		session.start_preparation() or session.buy_offer(-1) or session.buy_offer(4)
		or session.buy_offer(2) or session.buy_offer(3) or session.shop.price(0) != 3
		or ShopStock.PACK_DEFINITIONS[1].price != 5 or ShopStock.PACK_DEFINITIONS[2].price != 7
	):
		_fail("Índice inválido, Rare ou Epic devem ser rejeitados. Os preços devem ser 3, 5 e 7.")
		return
	first_offer.pressed.emit()
	if (
		session.shop.coins != 2 or session.shop.reservation_count() != 1
		or session.prepared_pack_count() != 0 or session.revealed_pack(0) != null
		or session.shop.state(0) != ShopStock.OfferState.RESERVED
		or session.shop.state(1) != ShopStock.OfferState.UNAFFORDABLE
		or session.buy_offer(0) or session.buy_offer(1)
		or not first_offer.disabled or not second_offer.disabled or begin.disabled
	):
		_fail("A compra deve reservar um pacote, debitar três moedas e bloquear outra compra.")
		return
	_press(menu, "%CollectionTab")
	_press(menu, "%Tree")
	if session.shop.coins != 2 or session.shop.reservation_count() != 1 or not first_offer.disabled:
		_fail("Navegar para Mastery Tree deve preservar a compra.")
		return
	begin.pressed.emit()
	if session.phase != GameSession.Phase.PREPARATION or menu.visible or not screen.visible or session.buy_offer(0):
		_fail("Preparar run deve abrir a preparação real.")
		return
	var seed := session.seed_value
	_press(screen, "RunOverlay/%Return")
	if session.seed_value != seed or session.shop.reservation_count() != 1 or session.shop.coins != 2:
		_fail("Voltar da preparação deve preservar a reserva sem renovar a loja.")
		return

	# A seed de uma preparação já montada é preservada ao reabrir.
	var first_packs := await _prepare(session, screen, [0])
	if first_packs.is_empty() or not await _test_defeat(session):
		return
	var first_arena: AshenArena = session.arena
	_press(screen, "RunOverlay/%Back")
	if (
		session.phase != GameSession.Phase.MENU or session.arena != null or session.result != null
		or first_arena.is_inside_tree() or session.mastery_crystals != 2
		or session.shop.coins != 5 or session.shop.reservation_count() != 0
		or not menu.visible or not first_offer.has_focus() or mastery.text != "2 PM"
		or not begin.disabled or first_offer.disabled or second_offer.disabled
	):
		_fail("Retornar após derrota deve renovar ofertas e moedas e manter a maestria.")
		return

	if not session.buy_offer(1):
		_fail("O segundo Common deve poder ser reservado no novo ciclo.")
		return
	var next_packs := await _prepare(session, screen, [0])
	if next_packs.is_empty() or not await _test_victory(session):
		return
	_press(screen, "RunOverlay/%Back")
	if session.shop.coins != 5 or session.shop.reservation_count() != 0 or mastery.text != "54 PM":
		_fail("Retornar após vitória deve renovar moedas e ofertas e preservar o crédito.")
		return

	if not _check_reopen(session, screen):
		return
	if not _check_legacy_reservation():
		return
	if not _check_guardian_save() or not _check_appended_reservation():
		return

	if not await _check_pause():
		return
	print("GODOT_SESSION_OK")
	quit()


func _check_pause() -> bool:
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	if not game.buy_offer(0) or not game.start_preparation(SEED) or not game.open_pack(0) or not game.launch_combat():
		return _fail("Preparar run para testar a pausa.")
	var overlay: Control = game.get_node("SessionUI/Pause")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	var elapsed := game.arena.combat.elapsed_seconds
	await physics_frame
	await physics_frame
	if not paused or not overlay.visible or game.arena.combat.elapsed_seconds != elapsed:
		return _fail("ESC deve pausar a simulação e mostrar o menu.")
	_press(overlay, "%Resume")
	await physics_frame
	await physics_frame
	if paused or overlay.visible or game.arena.combat.elapsed_seconds <= elapsed:
		return _fail("Resume deve retomar a mesma simulação.")
	root.push_input(esc)
	_press(overlay, "%Leave")
	return (not paused and not overlay.visible and game.phase == GameSession.Phase.MENU
		and game.arena == null and game.shop.coins == 5 and game.mastery_crystals == 0
		and game.prepared_pack_count() == 0 and game.shop.purchased_slots().is_empty()
		and game.buy_offer(0)) or _fail("Sair deve liberar a loja para outra run sem creditar cristais.")


func _check_legacy_reservation() -> bool:
	var path := "user://a01-legacy-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var snapshot := {"version": 2, "mastery": 27, "acquired": [], "coins": 2,
		"bought": [1], "seed": 1436325784, "drawn": ["alchemist"], "opened": [0]}
	if ProgressSave.store(path, snapshot) != OK:
		return _fail("Falha ao preparar save legado isolado.")
	var restored: GameSession = SESSION.instantiate()
	restored.save_path = path
	root.add_child(restored)
	var existing := restored.revealed_pack(0)
	if not existing or existing.hero_class.id != &"alchemist" or existing.rarity != HeroLoadout.Rarity.LEGACY:
		return _fail("O save legado deve preservar o Alchemist já revelado.")
	if restored.mastery_crystals != 27 or not restored.start_preparation() or restored.open_pack(0):
		return _fail("A abertura legada não pode ser duplicada nem perder o saldo.")
	var reopened: GameSession = SESSION.instantiate()
	reopened.save_path = path
	root.add_child(reopened)
	return (reopened.revealed_pack(0) != null and reopened.shop.coins == 2) or _fail("A abertura legada deve sobreviver ao próximo save.")


func _check_guardian_save() -> bool:
	var path := "user://guardian-migration-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var snapshot := {"version": 2, "shop_layout": 1, "mastery": 27,
		"acquired": ["capacity_1"], "coins": 1, "bought": [0, 1], "seed": 704,
		"drawn": ["tank", "tank"], "opened": [0], "rarities": [1, 0]}
	if ProgressSave.store(path, snapshot) != OK:
		return _fail("Gravar fixture de migração de Guardian.")
	var restored: GameSession = SESSION.instantiate()
	restored.save_path = path
	root.add_child(restored)
	var revealed := restored.revealed_pack(0)
	if not revealed or revealed.hero_class.id != &"guardian" \
		or revealed.rarity != HeroLoadout.Rarity.RARE or restored.revealed_pack(1) != null \
		or restored.mastery_crystals != 27 or restored.shop.coins != 1 or restored.seed_value != 704 \
		or not restored.mastery.owns(&"capacity_1") or restored.shop.purchased_slots() != [0, 1]:
		return _fail("Guardian precisa preservar slot, raridade, reservas, maestria, seed e saldo.")
	if not restored.start_preparation() or restored.open_pack(0) or not restored.open_pack(1):
		return _fail("A migração deve preservar quais pacotes ainda podem ser abertos.")
	var saved := ProgressSave.read(path)
	var second := restored.revealed_pack(1)
	return (ProgressSave.read(path + ".pre-v3").get("version") == 2
		and saved.drawn == ["guardian", "guardian"] \
		and PackedInt32Array(saved.opened) == PackedInt32Array([0, 1]) \
		and second.hero_class.id == &"guardian" and second.rarity == HeroLoadout.Rarity.COMMON) \
		or _fail("A gravação deve usar somente o ID canônico, preservando as duas reservas legítimas.")


func _check_appended_reservation() -> bool:
	var path := "user://appended-pack-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var game: GameSession = SESSION.instantiate()
	game.save_path = path
	root.add_child(game)
	game.mastery_crystals = 5
	if not game.buy_upgrade(&"capacity_1") or not game.buy_offer(0) or not game.start_preparation(SEED) or not game.open_pack(0):
		return _fail("Preparar a primeira reserva independente.")
	var expected := game.pack_pool.draw_for_packs(SEED, [game.shop.offer(0), game.shop.offer(1)])
	game.free()

	game = SESSION.instantiate()
	game.save_path = path
	root.add_child(game)
	if game.opened_count != 1 or not game.buy_offer(1) or not game.start_preparation(SEED + 1) or not game.open_pack(1):
		return _fail("Acrescentar um pacote após recarregar a reserva.")
	for index in expected.size():
		var actual := game.revealed_pack(index)
		if actual.hero_class != expected[index].hero_class or actual.rarity != expected[index].rarity:
			return _fail("Continuar o sorteio sem gerar novo resultado para o pacote anterior.")
	return true


func _prepare(session: GameSession, screen: Control, order: Array[int]) -> PackedStringArray:
	if not session.start_preparation(SEED) or session.phase != GameSession.Phase.PREPARATION:
		_fail("O teste deve conseguir repetir a preparação usando uma seed interna.")
		return []

	var combat: ArenaCombat = session.arena.combat
	combat.set_physics_process(false)
	var overlay: Control = screen.get_node("RunOverlay")
	var fight: Button = overlay.get_node("%Fight")
	var cards: HFlowContainer = overlay.get_node("%Flow")
	for index: int in order:
		if not fight.disabled or session.launch_combat():
			_fail("A preparação deve exigir todos os pacotes.")
			return []
		combat.advance(10.0)
		if combat.running or combat.elapsed_seconds != 0.0 or combat.enemy_targets().size() != 0:
			_fail("Durante os pacotes, o combate não deve atualizar ou gerar inimigos.")
			return []
		var card: RunPackCard = cards.get_child(index)
		card.pressed.emit()
		await create_timer(0.9).timeout
		var revealed: HeroLoadout = session.revealed_pack(index)
		var open_count: int = session.opened_count
		if revealed == null or revealed.hero_class == null or revealed.hero_class.tier not in [1, 2, 3] or not card.disabled:
			_fail("Cada pacote deve revelar uma classe com tier válido.")
			return []
		if session.open_pack(index) or session.opened_count != open_count:
			_fail("Abrir o mesmo pacote duas vezes precisa falhar.")
			return []

	var signatures: PackedStringArray = []
	for index: int in range(cards.get_child_count()):
		var loadout: HeroLoadout = session.revealed_pack(index)
		signatures.append("%s/%d" % [loadout.hero_class.id, loadout.hero_class.tier])
	fight.pressed.emit()
	if (
		session.phase != GameSession.Phase.COMBAT or not combat.running or screen.visible
		or combat.heroes_layer.get_child_count() != order.size() or combat.progress.collected_crystals != 0
		or combat.reposition_remaining != 0.0 or session.arena.tower.health.current != 120
		or session.shop.reservation_count() != 0
	):
		_fail("Iniciar o combate deve criar um time, esconder a preparação e resetar o estado da run.")
		return []
	for index: int in range(combat.heroes_layer.get_child_count()):
		var hero: CombatHero = combat.heroes_layer.get_child(index)
		var revealed := session.revealed_pack(index)
		if hero.loadout.hero_class != revealed.hero_class or hero.loadout.rarity != revealed.rarity:
			_fail("O time na arena precisa vir dos pacotes revelados.")
			return []
	return signatures


func _check_reopen(session: GameSession, screen: Control) -> bool:
	if not session.buy_offer(0) or not session.start_preparation(SEED):
		return _fail("O próximo ciclo deve aceitar uma compra e uma seed de teste.")
	var expected := session.pack_pool.draw_for_packs(SEED, [session.shop.offer(0)])[0]
	if not session.open_pack(0):
		return _fail("A reserva deve abrir na preparação.")
	var revealed := session.revealed_pack(0)
	if revealed.hero_class != expected.hero_class:
		return _fail("O sorteio por tier deve reproduzir a seed.")
	_press(screen, "RunOverlay/%Return")
	if not session.start_preparation(SEED + 1):
		return _fail("A reserva deve continuar disponível ao voltar à preparação.")
	return (
		session.revealed_pack(0) == revealed and session.opened_count == 1 and session.seed_value == SEED
		and not session.open_pack(0) and session.shop.coins == 2 and session.mastery_crystals == 54
	) or _fail("Voltar não pode ressorteiar, duplicar abertura ou alterar os saldos.")


func _test_defeat(session: GameSession) -> bool:
	var combat: ArenaCombat = session.arena.combat
	_force_blue_drop(combat)
	combat.advance(combat.spawn_interval - 0.01)
	if combat.enemy_targets().size() != 0:
		return _fail("A contagem para o primeiro spawn começa após a confirmação de combate.")
	combat.advance(0.01)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	enemy.approaching = false
	enemy.take_damage(enemy.current_hp())
	var hero: CombatHero = combat.heroes_layer.get_child(0)
	hero.health.take_damage(hero.health.current)
	if session.mastery_crystals != 0:
		return _fail("Cristais de run não devem entrar no saldo durante o combate.")
	session.arena.tower.health.take_damage(session.arena.tower.health.current)
	await session.arena.tower.destruction_display.timeout
	var snapshot: RunResult = session.result
	if (
		session.phase != GameSession.Phase.RESULTS or session.mastery_crystals != 2 or session.shop.coins != session.shop.max_coins
		or snapshot.outcome != RunProgress.Outcome.DEFEAT or snapshot.tower_hp != 0
		or snapshot.enemy_kills != 1 or snapshot.crystals != 1 or snapshot.mastery_points != 2 or snapshot.level != 1
		or snapshot.hero_deaths != 1 or snapshot.hero_survivors != 0 or snapshot.boss_defeated
		or not is_equal_approx(snapshot.elapsed_seconds, combat.spawn_interval)
	):
		return _fail("Resultado de derrota precisa registrar as estatísticas e creditar os cristais.")
	combat.run_finished.emit(snapshot)
	combat.progress.resolve(false)
	return session.mastery_crystals == 2 or _fail("A derrota não pode ser creditada duas vezes.")


func _test_victory(session: GameSession) -> bool:
	var combat: ArenaCombat = session.arena.combat
	_force_blue_drop(combat)
	for _index in range(50):
		combat.progress.collect_crystal(1)
	combat.advance(0.0)
	var boss: CombatBoss = combat._bosses[0]
	boss.health.take_damage(boss.health.current)
	await process_frame
	var snapshot: RunResult = session.result
	if (
		session.phase != GameSession.Phase.RESULTS or session.mastery_crystals != 54
		or snapshot.outcome != RunProgress.Outcome.VICTORY or snapshot.crystals != 51
		or snapshot.mastery_points != 52
		or not snapshot.boss_defeated or snapshot.tower_hp != 120 or snapshot.level != 3
	):
		return _fail("A vitória da nova run deve creditar apenas seus cristais e mostrar o chefe derrotado.")
	return true


func _force_blue_drop(combat: ArenaCombat) -> void:
	var config: CrystalDropConfig = combat.crystals.config.duplicate()
	var chances := config.color_chances.duplicate()
	chances.fill(Vector3(1.0, 0.0, 0.0))
	config.color_chances = chances
	combat.crystals.config = config


func _press(screen: Control, path: String) -> void:
	var button: Button = screen.get_node(path)
	button.pressed.emit()


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false

