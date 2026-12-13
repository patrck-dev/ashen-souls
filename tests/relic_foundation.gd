extends "res://tests/boss_chests.gd"

const Relics := SoulContractProfile.Relics
const RunLedger := SoulContractProfile.RelicRun
const EXPECTED: Array[StringName] = [
	&"demon_hunters_sigil", &"blade_of_the_fallen", &"eye_of_the_hunt",
	&"bloodstained_banner", &"ashen_chalice", &"heart_of_the_phoenix",
	&"black_iron_idol", &"forgotten_hourglass", &"crown_of_the_fallen",
	&"eternal_ember", &"sanctuary_stone", &"last_bastion",
	&"ancient_grimoire", &"astral_prism", &"runic_talisman",
	&"echo_of_eternity", &"soulbound_ring", &"ashen_lantern",
	&"pact_of_rebirth", &"soul_of_the_ancients",
]


func _test() -> void:
	_catalog_and_slots()
	_discovery_rules()
	_profile_transaction()
	if not _failed:
		print("GODOT_RELIC_FOUNDATION_OK 20")
	quit(int(_failed))


func _catalog_and_slots() -> void:
	var ids := Relics.Catalog.ids()
	_expect(ids == EXPECTED and Relics.valid_ids(ids, 20), "20 IDs oficiais na ordem estável")
	var specialties := {}
	for id in ids:
		var row := Relics.Catalog.metadata(id)
		_expect(not row.name.en.is_empty() and not row.name.pt_BR.is_empty()
			and not row.description.en.is_empty() and not row.description.pt_BR.is_empty()
			and row.effect.has("scope"), "metadados bilíngues " + id)
		specialties[row.specialty] = int(specialties.get(row.specialty, 0)) + 1
	_expect(specialties.size() == 5 and specialties.values().count(4) == 5, "cinco especialidades de quatro")
	var progress := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	for capacity in range(1, 5):
		var unlocks := MasteryProgress.GlobalTree.RELIC_SLOTS.slice(0, capacity - 1)
		_expect(progress.restore_isolated([], unlocks) and progress.global_tree.relic_capacity() == capacity,
			"capacidade derivada %d" % capacity)
		var relics := Relics.new()
		var snapshot := relics.snapshot()
		snapshot.owned = EXPECTED.slice(0, 5)
		_expect(relics.restore(snapshot, capacity, 1, true), "coleção sintética")
		var team := EXPECTED.slice(0, capacity)
		_expect(relics.set_equipment(team, capacity) and relics.equipment() == team, "equipamento ordenado")
		var invalid := relics.snapshot()
		invalid.owned.append(invalid.owned[0])
		_expect(not relics.restore(invalid, capacity, 1, true) and relics.equipment() == team, "coleção corrompida rejeitada")
		invalid = relics.snapshot()
		invalid.misses = 3
		_expect(not relics.restore(invalid, capacity, 1, true), "contador fora do limite rejeitado")
		_expect(not relics.set_equipment(EXPECTED.slice(0, capacity + 1), capacity)
			and not relics.set_equipment([EXPECTED[0], EXPECTED[0]], capacity)
			and not relics.set_equipment([EXPECTED[-1]], capacity) and relics.equipment() == team, "rejeita equipamento inválido")
		_expect(relics.set_equipment([], capacity) and relics.equipment().is_empty(), "slots vazios")
	_expect(progress.restore_isolated([], [&"relic_slot_2"])
		and not progress.restore_isolated([], [&"relic_slot_3"]), "slot inicial disponível e cadeia respeitada")


func _reward_fixture() -> CombatJourney:
	var journey := CombatJourney.new()
	journey.use_lesser_bosses = true
	journey.use_boss_chests = true
	journey.depth_index = 2
	journey.state = State.REWARD
	journey.boss_fallen = true
	journey.greater_index = 0
	journey.boss_id = 77
	return journey


func _rng_for(wins: bool) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	for seed_value in range(100):
		rng.seed = seed_value
		if (rng.randf() < 0.4) == wins:
			rng.seed = seed_value
			break
	return rng


func _discovery_rules() -> void:
	var relics := Relics.new()
	var context := ArenaCombat.Context.DIAGNOSTIC
	var journey := _reward_fixture()
	var chance_fail := _rng_for(false)
	var cancelled := RunLedger.new(relics, 1, 704)
	var rng_state := chance_fail.state
	_expect(cancelled.stage(journey, ArenaCombat.Context.HERO_LAB, chance_fail).is_empty(), "Lab inelegível")
	for depth in [0, 1, 3, 4]:
		journey.depth_index = depth
		_expect(cancelled.stage(journey, context, chance_fail).is_empty(), "profundidade não elegível")
	journey.depth_index = 2
	journey.boss_fallen = false
	_expect(cancelled.stage(journey, context, chance_fail).is_empty() and chance_fail.state == rng_state, "sem baixa")
	journey.boss_fallen = true
	_expect(not cancelled.stage(journey, context, chance_fail).is_empty(), "resultado antes de confirmar")
	cancelled.cancel(journey.boss_id)
	journey.state = State.TRANSITION
	_expect(not cancelled.confirm(journey, context) and cancelled.confirmed_receipt().is_empty()
		and relics.collection().is_empty(), "cancelamento não conta")

	for cycle in range(1, 23):
		journey.state = State.REWARD
		var ledger := RunLedger.new(relics, cycle, 704)
		var streak := int(relics.snapshot().misses)
		var rng := _rng_for(cycle > 4)
		var staged := ledger.stage(journey, context, rng)
		var held_state := rng.state
		_expect(not staged.is_empty() and ledger.stage(journey, context, rng) == staged
			and rng.state == held_state, "resultado fixo por baú")
		_expect(not ledger.confirm(journey, context), "confirmação exige resolução do baú")
		var won := cycle not in [2, 3]
		_expect((staged.get("id", &"") != &"") == won and staged.get("misses") == (0 if won else streak + 1),
			"primeira garantia, chance e proteção " + str(cycle))
		journey.state = State.REWARD_CHOICES
		_expect(ledger.confirm(journey, context) and not ledger.confirm(journey, context), "ledger único")
		var confirmed := ledger.confirmed_receipt()
		var repeated := relics.apply_confirmed(confirmed, cycle)
		_expect(repeated and relics.apply_confirmed(confirmed, cycle), "recebimento idempotente")
	_expect(relics.collection().size() == 20 and Relics.valid_ids(relics.collection(), 20), "coleção completa sem duplicata")
	var full := RunLedger.new(relics, 23, 704)
	journey.state = State.REWARD
	rng_state = chance_fail.state
	_expect(full.stage(journey, context, chance_fail).is_empty() and chance_fail.state == rng_state
		and relics.snapshot().misses == 0, "coleção completa não sorteia substituição")


func _greater_run(profile: SoulContractProfile) -> AshenArena:
	if profile.shop.reservation_count() == 0:
		_expect(profile.buy(0), "reserva da fixture")
	_expect(profile.prepare(704), "preparação descartável")
	var arena := _make_chest_arena(profile)
	var combat := arena.combat
	combat.journey.depth_index = 2
	var boss := _encounter(combat)
	if boss != null:
		boss.health.take_damage(boss.health.current)
		combat.advance(0)
	return arena


func _profile_transaction() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("relics", _store_profile):
		_expect(false, "raiz descartável")
		return
	_expect(profile.relic_capacity() == 1 and profile.relic_collection().is_empty()
		and profile.snapshot().relics.misses == 0 and not profile.buy_upgrade(&"relic_slot_2"), "perfil vazio e saldo insuficiente para slot")
	var arena := _greater_run(profile)
	var combat := arena.combat
	var context := combat.session_context()
	var journey := combat.journey
	var before := profile.snapshot()
	var drawn := profile.stage_relic_fixture_chest(journey, context, _rng_for(false))
	_expect(drawn.get("id", &"") != &"" and combat.soul_choices.claim_boss_chest(combat)
		and profile.confirm_relic_fixture_chest(journey, context)
		and not profile.confirm_relic_fixture_chest(journey, context), "Greater real da fixture, ledger único")
	_expect(profile.snapshot() == before and profile.prepared_relics().is_empty()
		and not profile.set_relic_equipment([drawn.id]), "pendência não altera perfil ou equipamento")
	arena.tower.health.take_damage(arena.tower.health.current)
	var cycle := profile.cycle
	_block_save = true
	_expect(not profile.finish(cycle, journey, combat.soul_choices, combat.hero_progression)
		and profile.snapshot() == before, "falha de gravação reverte todos os deltas")
	_block_save = false
	_expect(profile.finish(cycle, journey, combat.soul_choices, combat.hero_progression)
		and not profile.finish(cycle, journey, combat.soul_choices, combat.hero_progression), "terminal idempotente na derrota")
	arena.free()
	_expect(profile.relic_collection() == [drawn.id] and profile.ashes == 10 and profile.hero_souls == 10
		and profile.snapshot().relics.receipt == drawn and profile.shop.reservation_count() == 0, "coleção, recibo, moedas e recursos no mesmo commit")
	_block_save = true
	_expect(not profile.set_relic_equipment([drawn.id]) and profile.equipped_relics().is_empty(), "rollback de equipamento")
	_block_save = false
	_expect(profile.set_relic_equipment([drawn.id]), "equipamento confirmado")
	var reopened := SoulContractProfile.new()
	_expect(reopened.open("relics", _store_profile) and reopened.snapshot() == profile.snapshot(), "recarga")
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = reopened.mastery
	root.add_child(lab)
	var untouched := reopened.snapshot()
	_expect(lab.set_diagnostic_relics(EXPECTED.slice(15, 19)) and lab.diagnostic_relics().size() == 4
		and not lab.set_diagnostic_relics(EXPECTED.slice(0, 5)) and reopened.snapshot() == untouched,
		"Lab usa seleção própria sem descoberta ou custo")
	_expect(lab.set_diagnostic_relics([]) and lab.diagnostic_relics().is_empty(), "reset de diagnóstico")
	lab.free()

	arena = _greater_run(reopened)
	combat = arena.combat
	journey = combat.journey
	context = combat.session_context()
	_expect(reopened.prepared_relics() == [drawn.id] and reopened.prepared_relics().is_read_only()
		and not reopened.set_relic_equipment([]), "snapshot imutável e bloqueio durante preparação")
	var crash_before := reopened.snapshot()
	var pending := reopened.stage_relic_fixture_chest(journey, context, _rng_for(false))
	_expect(pending.get("id", &"invalid") == &"" and pending.get("misses") == 1
		and combat.soul_choices.claim_boss_chest(combat) and reopened.confirm_relic_fixture_chest(journey, context), "falha elegível pendente")
	var crash_reload := SoulContractProfile.new()
	_expect(crash_reload.open("relics") and crash_reload.snapshot() == crash_before, "crash pré-terminal mantém pity e reservas")
	reopened.leave_run()
	_expect(reopened.snapshot() == crash_before and reopened.prepared_relics().is_empty(), "abandono descarta ledger")
	arena.free()

	arena = _greater_run(reopened)
	combat = arena.combat
	journey = combat.journey
	context = combat.session_context()
	_expect(reopened.stage_relic_fixture_chest(journey, context, _rng_for(false)) == pending,
		"pity inalterado ao recomeçar a fixture")
	_expect(combat.soul_choices.claim_boss_chest(combat) and reopened.confirm_relic_fixture_chest(journey, context), "confirma falha")
	arena.tower.health.take_damage(arena.tower.health.current)
	_expect(reopened.finish(reopened.cycle, journey, combat.soul_choices), "terminal consolida contador")
	arena.free()
	var pity_reload := SoulContractProfile.new()
	_expect(pity_reload.open("relics") and pity_reload.snapshot().relics.misses == 1
		and pity_reload.relic_collection() == [drawn.id] and pity_reload.equipped_relics() == [drawn.id],
		"pity e equipamento recarregados sem novo item")
	var before_backup := pity_reload.snapshot()
	_expect(pity_reload.buy(0), "gravação seguinte rota o backup")
	var damaged := FileAccess.open(pity_reload._path, FileAccess.WRITE)
	if damaged == null:
		_expect(false, "simulação de perda do primário descartável")
		return
	damaged.store_string("{")
	damaged.close()
	var backup := SoulContractProfile.new()
	_expect(backup.open("relics") and backup.notice == "SAVE_BACKUP_RESTORED"
		and backup.snapshot() == before_backup, "backup preserva equipamento, coleção, recibo e pity")
