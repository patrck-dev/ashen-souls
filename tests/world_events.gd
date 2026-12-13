extends "res://tests/soul_choices.gd"

const Events := ArenaCombat.WorldEvents


func _test() -> void:
	var mastery := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	_check_altar(mastery)
	_check_treasure(mastery)
	_check_treasure_settlement(mastery)
	_check_natural(mastery)
	_check_cards(mastery)
	_check_lab_events(mastery)
	if not _failed:
		print("GODOT_WORLD_EVENTS_OK")
	quit(int(_failed))


func _events_arena(mastery: MasteryProgress) -> AshenArena:
	var arena: AshenArena = JOURNEY.ARENA.instantiate()
	var journey := JOURNEY.prepare(arena)
	root.add_child(arena)
	var combat := arena.combat
	combat.soul_choices = SoulChoices.new(mastery, 704)
	combat.enable_world_events = true
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	combat.enable_hero_progression()
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	return arena


func _check_altar(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	if not director.activate(Events.ALTAR):
		_expect(false, "posição do altar")
		arena.free()
		return
	_expect(director.altar.health.current == 20 and combat.enemy_targets().has(director.altar)
		and not director.can_activate(Events.TREASURE), "alvo de combate único")
	director.advance(8.49)
	_expect(director.warning_positions.is_empty(), "sem aviso antecipado")
	director.advance(0.01)
	_expect(director.warning_positions.size() == 3 and director.emitted_count == 0, "aviso em 8,5")
	combat.journey.paused = true
	combat.advance(2.0)
	_expect(director.elapsed == 8.5 and combat.elapsed_seconds == 0, "pausa congela relógios")
	combat.journey.paused = false
	director.advance(1.5)
	_expect(director.emitted_count == 3, "primeiro grupo em 10")
	var hero := combat.living_heroes()[0]
	var first := combat.lightweight_enemies.live_targets()[0]
	_expect(first.species.catalog_level in [1, 2] and first.stats.attack_damage == first.species.catalog_stats.attack_damage,
		"ficha oficial sem escalonamento")
	first.take_damage(first.current_hp())
	combat.crystals.settle()
	_expect(hero.run_xp == 1.0 and combat.soul_choices.total_ashes == 1, "baixa de reforço normal")
	director.advance(8.5)
	hero.global_position = director.warning_positions[0]
	director.advance(1.5)
	_expect(director.emitted_count == 5, "vaga ocupada descartada")
	director.advance(8.5)
	combat.journey.current_depth().common_capacity = combat.lightweight_enemies.count()
	director.advance(1.5)
	_expect(director.emitted_count == 5, "cap compartilhado")
	var objective := director.altar
	combat.skills.damage(objective, 20.0, hero.spawn_id, &"basic_damage")
	director.advance(15.0)
	director.advance(0.01)
	_expect(director.state == Events.State.SUCCESS and director.emitted_count == 5
		and not combat.enemy_targets().has(objective) and hero.run_xp == 1.0
		and combat.soul_choices.total_ashes == 6 and combat.soul_choices.total_hero_souls == 3
		and combat.soul_choices.bar_ashes == 6 and combat.lightweight_enemies.count() == 4,
		"sucesso no limite, crédito único, sem XP de altar ou limpeza de reforços")
	director.advance(29.0)
	_expect(not director.can_activate(Events.ALTAR), "intervalo mínimo")
	director.advance(1.0)
	_expect(director.activate(Events.ALTAR), "repetição após intervalo")
	combat.journey.current_depth().common_capacity = 100
	director.advance(45.0)
	_expect(director.state == Events.State.FAILED and director.emitted_count <= 9
		and combat.soul_choices.total_hero_souls == 3, "expiração e limite de nove")
	director.advance(30.0)
	_expect(director.activate(Events.ALTAR), "nova tentativa")
	combat.skills.damage(director.altar, 20, hero.spawn_id)
	arena.tower.health.take_damage(arena.tower.health.current)
	_expect(director.state == Events.State.CANCELLED and combat.soul_choices.total_hero_souls == 3,
		"derrota simultânea prevalece")
	arena.free()


func _check_treasure(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	var choices := combat.soul_choices
	_expect(Events.treasure_reward(0.499, 0, 0) == Vector3i(10, 0, 0)
		and Events.treasure_reward(0.50, 0, 0) == Vector3i(0, 5, 0)
		and Events.treasure_reward(0.80, 0.3, 4) == Vector3i(0, 0, 2)
		and Events.treasure_reward(0.99, 0.99, 0) == Vector3i(0, 0, 3), "loot exclusivo e tiers por profundidade")
	if not director.activate(Events.TREASURE):
		_expect(false, "posição do tesouro")
		arena.free()
		return
	var heroes := combat.living_heroes()
	var previous := heroes[0].global_position
	var summon := combat.add_hero(heroes[0].loadout, director.center, heroes[0].spawn_id)
	director.advance(2.0)
	_expect(director.opening == 0, "invocação sem abertura")
	combat.remove_hero(summon)
	heroes[0].global_position = director.center
	heroes[1].global_position = director.center + Vector2(10, 0)
	director.advance(2.0)
	_expect(director.opening == 2.0, "presença múltipla não multiplica")
	heroes[0].global_position = previous
	heroes[1].global_position = previous
	director.advance(4.0)
	_expect(director.opening == 2.0, "ausência preserva abertura")
	heroes[0].global_position = director.center
	var seed_value := 0
	while seed_value < 100:
		director._loot_rng.seed = seed_value
		if director._loot_rng.randf() >= 0.80:
			break
		seed_value += 1
	director._loot_rng.seed = seed_value
	var bounds := arena.combat_bounds
	arena.combat_bounds = Rect2()
	director.advance(3.0)
	_expect(director.state == Events.State.SUCCESS and director.awarded.z > 0
		and choices.pending_recruit_count() == 1 and choices.total_ashes == 0
		and choices.total_hero_souls == 0, "contrato sem posição usa fila, sem crédito misto")
	var fixed := choices._pending_recruits[0] if choices.pending_recruit_count() == 1 else null
	arena.combat_bounds = bounds
	choices.stacks[Card.VITALITY] = 1
	combat.apply_run_passives(choices)
	combat.advance(1.0)
	var new_hero := combat.living_heroes().back() as CombatHero
	_expect(fixed != null and new_hero.loadout.hero_class == fixed.hero_class
		and new_hero.run_xp == 0 and new_hero.run_level == 1 and choices.pending_recruit_count() == 0
		and new_hero.health.maximum > new_hero.loadout.max_hp,
		"contrato exato materializado sem novo sorteio")
	director.advance(30)
	_expect(director.activate(Events.TREASURE), "segundo tesouro")
	director.advance(40)
	_expect(director.state == Events.State.FAILED, "tesouro expira sem presença")
	arena.free()


func _check_treasure_settlement(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	var choices := combat.soul_choices
	for hero in combat.living_heroes():
		hero.global_position = arena.tower.global_position
	for interval: Vector2 in [Vector2(0.0, 0.5), Vector2(0.5, 0.8)]:
		if not director.activate(Events.TREASURE):
			_expect(false, "posição para validar a entrega")
			break
		var hero := combat.living_heroes()[0]
		var previous := hero.global_position
		for seed_value in 100:
			director._loot_rng.seed = seed_value
			var roll := director._loot_rng.randf()
			if roll >= interval.x and roll < interval.y:
				director._loot_rng.seed = seed_value
				break
		director.advance(35.0)
		hero.global_position = director.center
		director.advance(5.0)
		_expect(director.state == Events.State.SUCCESS and director.elapsed == 40.0, "abertura no limite")
		director.advance(30.0)
		hero.global_position = previous
	_expect(choices.total_ashes == 10 and choices.total_hero_souls == 5 and choices.bar_ashes == 10
		and choices.pending_recruit_count() == 0, "dois resultados exclusivos contabilizados uma vez")
	arena.free()


func _check_natural(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	director.natural_chances[0] = 1.0
	director.schedule_natural()
	_expect(director._natural_time >= 60.0 and director._natural_time <= 120.0, "janela por profundidade")
	combat.journey.horde_seconds = director._natural_time
	var bounds := arena.combat_bounds
	arena.combat_bounds = Rect2()
	director.schedule_natural()
	arena.combat_bounds = bounds
	director.schedule_natural()
	_expect(director._attempted and director.state == Events.State.IDLE, "natural bloqueado não tenta novamente")
	combat.journey.depth_index = 1
	director.natural_chances[1] = 1.0
	combat.journey.horde_seconds = 0.0
	director.schedule_natural()
	combat.advance(director._natural_time)
	_expect(director.state == Events.State.ACTIVE and director.elapsed == 0
		and combat.lightweight_enemies.count() > 0, "natural sem pausar ou impedir horda")
	combat.journey.state = CombatJourney.State.BOSS
	director.schedule_natural()
	_expect(director.state == Events.State.CANCELLED and not director.can_activate(Events.ALTAR), "cancela no chefe")
	arena.free()


func _check_cards(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	var choices := combat.soul_choices
	var eligible := choices._eligible(combat, combat.living_heroes().size())
	var weights := SoulChoices.weights_for([Card.CURSED_ALTAR, Card.FORGOTTEN_TREASURE], 0, 2, 1, 1)
	_expect(eligible.size() >= 49 and weights == PackedFloat32Array([2.5, 2.5]),
		"dois eventos da P10.1, peso conjunto cinco")
	choices.absorb(10)
	choices.offer_if_ready(combat)
	choices.offer.assign([Card.CURSED_ALTAR, Card.METEOR, Card.TOWER_RESTORATION])
	var id := choices.offer_id
	var bounds := arena.combat_bounds
	arena.combat_bounds = Rect2()
	_expect(not choices.select(combat, Card.CURSED_ALTAR, id) and choices.offer_id != id
		and choices.offer.size() == 3 and choices.offer[1] == Card.METEOR and choices.offer[2] == Card.TOWER_RESTORATION
		and choices.bar_ashes == 10 and choices.threshold == 10 and director.serial == 0,
		"reparo único mantém escolhas válidas e saldo")
	arena.combat_bounds = bounds
	_expect(choices.select(combat, Card.TOWER_RESTORATION, choices.offer_id), "escolha preservada funciona")
	combat.journey.horde_seconds = 180
	_expect(not director.can_activate(Events.ALTAR), "bloqueio aos 180 segundos")
	combat.journey.horde_seconds = 50
	choices.absorb(20)
	choices.offer_if_ready(combat)
	choices.offer.assign([Card.CURSED_ALTAR, Card.METEOR, Card.TOWER_RESTORATION])
	choices._event_positions[Card.CURSED_ALTAR] = arena.tower.global_position
	_expect(choices.select(combat, Card.CURSED_ALTAR, choices.offer_id) and director.state == Events.State.ACTIVE
		and choices.aiming == -1 and director.elapsed == 0, "carta revalida posição e ativa sem mira")
	choices.absorb(27)
	combat.skills.damage(director.altar, 20, 0)
	combat.advance(0.1)
	_expect(director.state == Events.State.SUCCESS and choices.bar_ashes == 32 and not choices.offer.is_empty(),
		"recompensa de Ashes do altar enfileira escolha")
	arena.free()


func _check_lab_events(mastery: MasteryProgress) -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = mastery
	root.add_child(lab)
	var choices := SoulChoices.new(mastery, 704)
	var combat := lab.combat
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.spawn_enabled = false
	if choices.diagnose(combat, Card.CURSED_ALTAR):
		combat.skills.damage(combat.world_events.altar, 20, 0)
		combat.advance(0.1)
		_expect(combat.world_events.state == Events.State.SUCCESS and choices.total_ashes == 0
			and choices.total_hero_souls == 0 and not combat.allows_profile_progress(), "Lab sem crédito")
		var director := combat.world_events
		director.advance(30)
		var setup := SoulRecruitment.new().loadout_for(&"knight")
		var hero := combat.add_hero(setup, Vector2(500, 320))
		_expect(hero != null and choices.diagnose(combat, Card.FORGOTTEN_TREASURE), "Tesouro no Lab")
		if director.state == Events.State.ACTIVE:
			hero.global_position = director.center
			lab.set_paused(true)
			lab._physics_process(5.0)
			_expect(director.opening == 0, "pausa do Lab")
			combat.advance(5.0)
			_expect(director.state == Events.State.SUCCESS and choices.total_ashes == 0
				and choices.total_hero_souls == 0, "Tesouro sem crédito permanente no Lab")
	else:
		_expect(false, "carta de evento no Lab")
	lab.free()
