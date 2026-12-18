extends SceneTree

const JOURNEY := preload("res://tools/playtest_p03_1.gd")
const SESSION := preload("res://scenes/session.tscn")
const LEGACY_FIXTURE := "user://p04-legacy-compatibility.json"

var _failed := false
var _reject_write := false
var _ambiguous_write := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	# Os arquivos gravados pelo teste ficam na árvore de dados descartável do validador.
	var profile := SoulContractProfile.new()
	if not profile.open("stock", _write):
		_fail("perfil de estoque isolado")
		quit(1)
		return
	_check_tiers(profile.recruitment)
	_expect(profile.shop.coins == 5 and profile.shop.offer_count() == 2
		and not profile.prepare(704) and not profile.buy(2), "loja inicial, bloqueio e zero heróis")
	_force_knight(profile.recruitment)
	_reject_write = true
	var before_rejected := profile.snapshot()
	_expect(not profile.buy(1) and profile.shop.coins == 5 and profile.shop.reservation_count() == 0 and profile.snapshot() == before_rejected,
		"compra reverte se a escrita falhar")
	_reject_write = false
	_ambiguous_write = true
	_expect(profile.buy(1) and not profile.buy(1) and not profile.buy(0) and profile.shop.coins == 2,
		"compra confirmada em disco, estoque único e saldo insuficiente")
	_ambiguous_write = false
	for index in range(1, 8):
		var old_capacity := profile.shop.max_coins
		var old_balance := profile.shop.coins
		_expect(profile.buy_upgrade(StringName("capacity_%d" % index)), "desbloqueio de capacidade")
		_expect(profile.shop.max_coins == [7, 9, 11, 13, 15, 17, 20][index - 1]
			and profile.shop.coins - old_balance == profile.shop.max_coins - old_capacity
			and profile.shop.purchased_slots() == [1], "capacidade soma só o delta e preserva a reserva")
	for index in range(1, 9):
		_expect(profile.buy_upgrade(StringName("offer_%d" % index))
			and profile.shop.offer_count() == 2 + index, "um slot por melhoria")
	var distribution := PackedInt32Array([0, 0, 0])
	for slot in profile.shop.offer_count():
		distribution[profile.shop.offer(slot).type] += 1
		_expect(profile.shop.price(slot) == [3, 5, 7][profile.shop.offer(slot).type], "preços exatos")
	_expect(distribution == PackedInt32Array([4, 4, 2]) and profile.shop.purchased_slots() == [1],
		"estoque 4/4/2 sem renovação")
	_expect(profile.buy_upgrade(&"heroes_atk") and not profile.buy_upgrade(&"common_tier_5"),
		"maestria compatível e bônus de chance não comercializado na fixture")
	var prepared := profile.snapshot()
	_expect(prepared.prepared == [&"knight"] and prepared.history.get("knight") == 1,
		"compra registra imediatamente a classe e o histórico")
	_expect(profile.prepare(704) and profile.snapshot() == prepared, "preparação mantém equipe revelada")
	_expect(profile.prepare(1) and profile.snapshot() == prepared, "retomar não sorteia novamente")
	_expect(profile.buy(0) and profile.buy(2) and profile.buy(5), "anexa contratos após retornar à loja")

	var resumed := SoulContractProfile.new()
	_expect(resumed.open("stock", _write), "recarga da reserva paga")
	_expect(resumed.shop.purchased_slots() == [1, 0, 2, 5] and resumed.team().size() == 4
		and resumed.snapshot() == profile.snapshot(), "preserva ordem, saldo, RNG e toda a equipe")
	_force_knight(resumed.recruitment)
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = int(prepared.seed)
	expected_rng.state = int(prepared.draw_state)
	var expected_ids: Array[StringName] = [&"knight"]
	for tier in [1, 2, 3]:
		expected_ids.append(resumed.recruitment.draw(tier, expected_rng).hero_class.id)
	_expect(resumed.prepare(1234) and resumed.snapshot().prepared == expected_ids
		and resumed.snapshot().draw_state == str(expected_rng.state), "continuação exata do sorteio e dos tiers")
	if _failed:
		quit(1)
		return

	var arena: AshenArena = (load(JOURNEY.ARENA_PATH) as PackedScene).instantiate()
	var journey := JOURNEY.prepare(arena)
	root.add_child(arena)
	_expect(not arena.combat.running and resumed.configure_arena(arena), "preparação aguarda Batalhar")
	_expect(not resumed.finish(resumed.cycle, journey), "estoque não renova durante preparação")
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	journey.begin()
	arena.combat.set_physics_process(false)
	_check_spawn(arena, resumed)
	var current_cycle := resumed.cycle
	var interrupted := SoulContractProfile.new()
	_expect(interrupted.open("stock") and interrupted.snapshot() == resumed.snapshot(),
		"interrupção em combate restaura equipe e reservas")
	arena.tower.health.take_damage(arena.tower.health.current)
	_reject_write = true
	_expect(not resumed.finish(current_cycle, journey) and resumed.cycle == current_cycle
		and resumed.team().size() == 4, "falha terminal preserva reserva")
	_reject_write = false
	_expect(resumed.finish(current_cycle, journey) and not resumed.finish(current_cycle, journey)
		and resumed.shop.coins == 20 and resumed.shop.reservation_count() == 0
		and resumed.shop.offer_count() == 10 and resumed.snapshot().history.get("knight") == 2,
		"encerramento renova uma vez e preserva histórico")
	var settled := SoulContractProfile.new()
	_expect(settled.open("stock") and settled.snapshot() == resumed.snapshot(), "recarga do próximo ciclo")
	_expect(not interrupted.finish(current_cycle, journey) and interrupted.cycle == current_cycle,
		"uma sessão desatualizada não sobrescreve o ciclo encerrado")
	_check_backup()
	_check_legacy()
	if not _failed:
		print("GODOT_SOUL_CONTRACTS_OK")
	quit(1 if _failed else 0)


func _check_tiers(recruiter: SoulRecruitment) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	for tier in [1, 2, 3]:
		var ids: Dictionary[StringName, bool] = {}
		for sample in 80:
			var setup := recruiter.draw(tier, rng)
			_expect(setup.hero_class.tier == tier and setup.rarity == HeroLoadout.Rarity.LEGACY
				and setup.attack_damage == HeroConfig.TIER_ATK[tier - 1] + setup.hero_class.attack_points
				and setup.max_hp == HeroConfig.TIER_HP[tier - 1] + setup.hero_class.hp_points,
				"tier fixo e sem bônus individual")
			ids[setup.hero_class.id] = true
		_expect(ids.size() == [4, 5, 5][tier - 1], "pool uniforme cobre as classes do tier")


func _force_knight(recruiter: SoulRecruitment) -> void:
	for id in [&"archer", &"mage", &"assassin"]:
		recruiter.class_weights[id] = 0.0


func _check_spawn(arena: AshenArena, profile: SoulContractProfile) -> void:
	var combat := arena.combat
	_expect(combat.heroes_layer.get_child_count() == 4 and not combat.allows_profile_progress(),
		"quatro unidades na jornada isolada")
	var first := combat.heroes_layer.get_child(0) as CombatHero
	var second := combat.heroes_layer.get_child(1) as CombatHero
	for hero: CombatHero in combat.heroes_layer.get_children():
		_expect(combat._check_hero_position(hero, hero.global_position) == ArenaCombat.Drop.READY,
			"marcador inicial válido para %s" % hero.loadout.hero_class.id)
	_expect(first.loadout.hero_class.id == &"knight" and second.loadout.hero_class.id == &"knight"
		and first.spawn_id != second.spawn_id and first.loadout != second.loadout
		and first.global_position != second.global_position and first.loadout.attack_damage == 3.0,
		"duplicatas independentes, posições válidas e ATK resolvido com maestria")
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var before := rng.state
	var balance := profile.shop.coins
	_expect(profile.recruitment.recruit(combat, 3, arena.tower.global_position, rng, profile.mastery) == null
		and rng.state == before, "recrutamento sem loja rejeita posição inválida sem consumir RNG")
	var recruit := profile.recruitment.recruit(combat, 3, arena.tower.global_position + Vector2(170, 125),
		rng, profile.mastery)
	_expect(recruit != null and recruit.loadout.hero_class.tier == 3 and profile.shop.coins == balance,
		"entrada Epic sem cobrança nem desbloqueio da loja")


func _check_legacy() -> void:
	var legacy: GameSession = SESSION.instantiate()
	legacy.save_path = LEGACY_FIXTURE
	root.add_child(legacy)
	legacy.mastery_crystals = 1000
	_expect(legacy.buy_upgrade(&"capacity_1") and legacy.buy_upgrade(&"offer_1")
		and legacy.buy_upgrade(&"common_tier_5") and legacy.buy_offer(1)
		and legacy.start_preparation(704) and legacy.open_pack(0), "cria reserva legada revelada")
	legacy.return_to_menu()
	_expect(legacy.buy_offer(0), "reserva legada paga ainda sem resultado")
	var source := FileAccess.get_file_as_string(LEGACY_FIXTURE)
	var payload := ProgressSave.read(LEGACY_FIXTURE)
	var contracts := SoulContractProfile.new()
	_expect(not contracts._restore(payload), "perfil de contratos rejeita save de pacotes")
	var reopened: GameSession = SESSION.instantiate()
	reopened.save_path = LEGACY_FIXTURE
	root.add_child(reopened)
	_expect(reopened.shop.purchased_slots() == [1, 0] and reopened.shop.coins == legacy.shop.coins
		and reopened.mastery.owns(&"common_tier_5") and reopened.seed_value == 704
		and reopened.revealed_pack(0).rarity == legacy.revealed_pack(0).rarity
		and reopened.revealed_pack(0).hero_class.id == legacy.revealed_pack(0).hero_class.id
		and reopened.collection.counts == legacy.collection.counts
		and payload.draw_state == reopened._snapshot().draw_state
		and FileAccess.get_file_as_string(LEGACY_FIXTURE) == source, "direitos e histórico legado preservados")


func _check_backup() -> void:
	var profile := SoulContractProfile.new()
	_expect(profile.open("test") and profile.buy(0) and profile.reroll(), "grava backup do contrato pago")
	var path := SoulContractProfile.DIRECTORY.path_join("test/profile.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var resumed := SoulContractProfile.new()
	_expect(resumed.open("test") and resumed.shop.purchased_slots() == [0] and resumed.shop.coins == 2
		and resumed.snapshot().prepared.size() == 1 and resumed.rerolls_remaining() == 1,
		"recupera reserva revelada no backup válido")


func _write(path: String, payload: Dictionary, validate: Callable) -> Error:
	if _reject_write:
		return ERR_CANT_CREATE
	var result := ProgressSave.store(path, payload, true, validate)
	return ERR_FILE_CANT_WRITE if result == OK and _ambiguous_write else result


func _expect(value: bool, message: String) -> void:
	if not value:
		_fail(message)


func _fail(message: String) -> void:
	_failed = true
	push_error("P04: " + message)
