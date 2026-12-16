extends "res://tests/soul_choices.gd"

const Events := ArenaCombat.WorldEvents


func _test() -> void:
	var mastery := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	_check_altar(mastery)
	_check_treasure(mastery)
	_check_treasure_settlement(mastery)
	_check_natural(mastery)
	_check_natural_limits(mastery)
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
	if not director._activate(Events.ALTAR):
		_expect(false, "posição do altar")
		arena.free()
		return
	_expect(director.altar.health.current == 20 and combat.enemy_targets().has(director.altar)
		and not director._can_start(), "alvo de combate único")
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
	_expect(director.remaining_rest > 0.0, "intervalo mínimo")
	director.advance(1.0)
	_expect(director._activate(Events.ALTAR), "repetição após intervalo")
	combat.journey.current_depth().common_capacity = 100
	director.advance(45.0)
	_expect(director.state == Events.State.FAILED and director.emitted_count <= 9
		and combat.soul_choices.total_hero_souls == 3, "expiração e limite de nove")
	director.advance(30.0)
	_expect(director._activate(Events.ALTAR), "nova tentativa")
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
	if not director._activate(Events.TREASURE):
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
	_expect(director._activate(Events.TREASURE), "segundo tesouro")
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
		if not director._activate(Events.TREASURE):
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
	var journey := combat.journey
	var director := combat.world_events
	_expect(director.natural_chances == PackedFloat32Array([0.30, 0.40, 0.50, 0.60, 0.60]), "chances vigentes")
	_expect(not director.activate_lab(Events.ALTAR), "diagnóstico indisponível em jornada")
	combat.advance(119.9)
	_expect(journey.has_emitted_horde and director.serial == 0 and director._attempted_depths.is_empty(),
		"horda começou, evento ainda bloqueado pelo aquecimento")
	_expect(director._natural_time >= 120.0 and director._natural_time < 180.0, "janela inicial")
	journey.paused = true
	combat.advance(60)
	journey.paused = false
	journey.choice_blocked = true
	combat.advance(60)
	journey.choice_blocked = false
	_expect(is_equal_approx(journey.combat_seconds, 119.9) and director._attempted_depths.is_empty(),
		"pausa e escolha preservam relógio e tentativa")
	director.natural_chances[0] = 1.0
	combat.advance(director._natural_time - journey.horde_seconds + 0.01)
	_expect(director.state == Events.State.ACTIVE and director.elapsed == 0.0 and journey.active(),
		"evento natural no relógio real sem pausar a horda")
	journey.state = CombatJourney.State.BOSS
	director.schedule_natural()
	_expect(director.state == Events.State.CANCELLED and director.serial == 1, "cancela no chefe")
	journey.state = CombatJourney.State.TRANSITION
	director.schedule_natural()
	_expect(director.serial == 1 and director._attempted_depths.size() == 1, "transição sem novo sorteio")
	arena.free()

	arena = _events_arena(mastery)
	combat = arena.combat
	director = combat.world_events
	journey = combat.journey
	_expect(director._event_counts.is_empty() and director._attempted_depths.is_empty(), "estado limpo em nova run")
	director.first_depth_window = Vector2(120, 120)
	director.natural_chances[0] = 1
	journey.combat_seconds = 120
	journey.horde_seconds = 120
	director.schedule_natural()
	journey.has_emitted_horde = true
	director.schedule_natural()
	_expect(director.serial == 0 and director._attempted_depths.has(0) and director._event_counts.is_empty(),
		"sem primeira horda no instante do sorteio, tentativa descartada")
	arena.free()


func _check_natural_limits(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var journey := combat.journey
	var director := combat.world_events
	journey.has_emitted_horde = true
	journey.combat_seconds = 120
	director.first_depth_window = Vector2(120, 120)
	director.natural_chances[0] = 0.0
	journey.horde_seconds = 120
	director.schedule_natural()
	director.natural_chances[0] = 1.0
	director.schedule_natural()
	_expect(director.serial == 0 and director._attempted_depths.has(0), "falha de chance sem segunda tentativa")
	for index in range(1, 5):
		director.natural_chances[index] = 1.0
	journey.depth_index = 1
	journey.horde_seconds = 0.0
	director.schedule_natural()
	_expect(director._natural_time >= 60.0 and director._natural_time <= 120.0, "janela das demais profundidades")
	journey.horde_seconds = director._natural_time
	var bounds := arena.combat_bounds
	arena.combat_bounds = Rect2()
	director.schedule_natural()
	arena.combat_bounds = bounds
	director.schedule_natural()
	_expect(director.serial == 0 and director._event_counts.is_empty(), "sem posição, sem ocorrência ou retry")

	journey.depth_index = 2
	journey.current_depth().horde_seconds = 150.0
	journey.horde_seconds = 90.0
	director.schedule_natural()
	_expect(director.serial == 0, "bloqueio dos últimos 60 s usa a duração configurada da horda")
	journey.depth_index = 3
	journey.horde_seconds = 120.0
	director.remaining_rest = 0.1
	director.schedule_natural()
	director.advance(0.1)
	director.schedule_natural()
	_expect(director.serial == 0 and director._attempted_depths.has(3), "intervalo mínimo sem reagendamento")
	arena.free()

	arena = _events_arena(mastery)
	combat = arena.combat
	journey = combat.journey
	director = combat.world_events
	journey.has_emitted_horde = true
	journey.combat_seconds = 180.0
	for hero in combat.living_heroes():
		hero.global_position = arena.tower.global_position
	director.first_depth_window = Vector2(120, 120)
	for index in CombatJourney.DEPTH_COUNT:
		journey.depth_index = index
		journey.horde_seconds = 120.0
		director.natural_chances[index] = 1.0
		director.schedule_natural()
		_expect(director.state == Events.State.ACTIVE and director.serial == index + 1, "ocorrência por profundidade")
		director.advance(45)
		director.advance(30)
		director.schedule_natural()
		_expect(director.state == Events.State.FAILED and director.serial == index + 1, "falha não devolve ocorrência")
		combat.clear_enemies()
	var counts := director._event_counts.values()
	_expect(counts.count(1) == 3 and counts.count(2) == 1 and director._has_repeated_type,
		"uma repetição global, sem segundo tipo repetido ou terceira ocorrência")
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
	lab._start_lab_event(Events.ALTAR)
	if combat.world_events.event_id == Events.ALTAR:
		combat.skills.damage(combat.world_events.altar, 20, 0)
		combat.advance(0.1)
		_expect(combat.world_events.state == Events.State.SUCCESS and choices.total_ashes == 0
			and choices.total_hero_souls == 0 and not combat.allows_profile_progress(), "Lab sem crédito")
		var director := combat.world_events
		director.advance(30)
		var setup := SoulRecruitment.new().loadout_for(&"knight")
		var hero := combat.add_hero(setup, Vector2(500, 320))
		lab._start_lab_event(Events.TREASURE)
		_expect(hero != null and director.event_id == Events.TREASURE, "Tesouro na aba de eventos")
		if director.state == Events.State.ACTIVE:
			hero.global_position = director.center
			lab.set_paused(true)
			lab._physics_process(5.0)
			_expect(director.opening == 0, "pausa do Lab")
			combat.advance(5.0)
			_expect(director.state == Events.State.SUCCESS and choices.total_ashes == 0
				and choices.total_hero_souls == 0, "Tesouro sem crédito permanente no Lab")
	else:
		_expect(false, "altar na aba de eventos")
	lab.free()
