extends "res://tests/world_events.gd"


func _test() -> void:
	var mastery := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	_check_goblin_route(mastery)
	_check_goblin_rewards(mastery)
	_check_portal(mastery)
	_check_portal_limits(mastery)
	_check_new_cards(mastery)
	_check_new_lab_events(mastery)
	if not _failed:
		print("GODOT_WORLD_EVENTS_P10_2_OK 51")
	quit(int(_failed))


func _check_goblin_route(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	for hero in combat.living_heroes():
		hero.global_position = arena.tower.global_position
	if not director.activate(Events.GOBLIN):
		_expect(false, "rota válida do Goblin")
		arena.free()
		return
	var goblin := director.goblin
	var origin := goblin.global_position
	var route := goblin.route
	var journey_length := origin.distance_to(route[0]) + route[0].distance_to(route[1]) + route[1].distance_to(route[2])
	_expect(journey_length >= 650 and journey_length <= 1100 and goblin.health.maximum == 12
		and director._goblin_route_valid(origin, route), "rota fixa, clearance e HP")
	director.advance(1)
	_near(origin.distance_to(goblin.global_position), 65, "velocidade")
	director.advance(goblin.global_position.distance_to(route[0]) / 65.0)
	_expect(goblin.leg == 1 and goblin.stop_remaining == 2, "primeira parada")
	director.advance(1.999)
	_expect(goblin.global_position.is_equal_approx(route[0]), "pausa da primeira parada")
	director.advance(goblin.stop_remaining + goblin.global_position.distance_to(route[1]) / 65.0 + 0.005)
	_expect(goblin.leg == 2 and goblin.global_position.is_equal_approx(route[1])
		and absf(goblin.stop_remaining - 2.0) < 0.01, "segunda parada")
	director.advance(2.0 + route[1].distance_to(route[2]) / 65.0 + 0.001)
	_expect(director.state == Events.State.FAILED and director.escaped and director.elapsed < 30
		and not combat.enemy_targets().has(goblin), "fuga pela extremidade")
	_expect(combat.soul_choices.total_ashes == 0 and combat.soul_choices.total_hero_souls == 0
		and combat.living_heroes()[0].run_xp == 0, "fuga sem crédito")
	director.advance(30)
	_expect(director.activate(Events.GOBLIN), "novo goblin")
	director.goblin_speed = 1
	director.advance(30)
	_expect(director.state == Events.State.FAILED and not director.escaped and director.elapsed == 30, "expiração sem fuga")
	arena.free()


func _check_goblin_rewards(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	var choices := combat.soul_choices
	combat.journey.current_depth().common_capacity = 0
	choices.stacks[Card.SOUL_GROWTH] = 1
	var heroes := combat.living_heroes()
	var setup := SoulRecruitment.new().loadout_for(&"archer")
	# Usa o reposicionamento real e testa aquisição de alvo e dano sem intervenção.
	var defender := combat.add_hero(setup, arena.tower.global_position + Vector2(0, 150))
	if not director.activate(Events.GOBLIN):
		_expect(false, "Goblin para interceptação")
		arena.free()
		return
	var intercept := director.goblin.route[0]
	var direction := director.goblin.global_position.direction_to(intercept).orthogonal()
	var moved := false
	for offset in [55.0, -55.0, 90.0, -90.0]:
		if combat.try_reposition(defender, intercept + direction * offset) == ArenaCombat.Drop.READY:
			moved = true
			break
	_expect(moved, "reposicionamento de interceptação")
	combat.hero_ai = true
	for tick in 1800:
		combat.advance(1.0 / 60.0)
		if director.state != Events.State.ACTIVE:
			break
	_expect(director.state == Events.State.SUCCESS and choices.total_ashes == 15
		and choices.total_hero_souls == 2 and defender.run_xp == 1.2
		and heroes[0].run_xp == 1.2 and not choices.offer.is_empty(), "IA intercepta e paga XP fracionária e 15 Cinzas")
	combat.advance(1.0)
	_expect(choices.total_ashes == 15 and combat.crystals.active_count() == 0, "sem drop extra ou pagamento repetido")
	arena.free()


func _check_portal(mastery: MasteryProgress) -> void:
	for depth in range(5):
		var arena := _events_arena(mastery)
		var combat := arena.combat
		var director := combat.world_events
		combat.journey.depth_index = depth
		if not director.activate(Events.PORTAL):
			_expect(false, "portal da profundidade " + str(depth + 1))
			arena.free()
			continue
		var levels: Vector2i = Events.PORTAL_LEVELS[depth]
		var expected: int = Events.PORTAL_TOTALS[depth]
		_expect(director._portal_queue.size() == expected, "grupo completo pré-sorteado")
		for species in director._portal_queue:
			_expect(species.catalog_level >= levels.x and species.catalog_level <= levels.y, "pool da profundidade")
		var other := combat.lightweight_enemies.spawn_diagnostic(arena.tower.global_position + Vector2(0, 210), null, combat._next_spawn_id)
		if other != null:
			other.take_damage(other.current_hp())
		_expect(director.portal_kills == 0, "baixa alheia não avança o portal")
		for index in 10:
			director.advance(1.5)
			var count := director.emitted_count
			_expect(director.warning_positions.size() <= 3, "aviso de até três")
			director.advance(1.5)
			_expect(director.emitted_count - count <= 3, "emissão de até três")
			for enemy in combat.lightweight_enemies.live_targets().duplicate():
				_expect(enemy.stats.attack_damage == enemy.species.catalog_stats.attack_damage, "ficha fixa")
				enemy.take_damage(enemy.current_hp())
			director.advance(0)
			if director.state != Events.State.ACTIVE:
				break
		var ordinary: int = expected + int(other != null)
		combat.crystals.settle()
		var choices := combat.soul_choices
		_expect(director.state == Events.State.SUCCESS and director.emitted_count == expected
			and director.portal_kills == expected and choices.total_ashes == ordinary + 5
			and choices.total_hero_souls == 5, "grupo completo e bônus uma vez")
		_near(combat.living_heroes()[0].run_xp, ordinary, "XP por comum")
		arena.free()


func _check_portal_limits(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var director := combat.world_events
	if not director.activate(Events.PORTAL):
		_expect(false, "portal para caso de cap")
		arena.free()
		return
	var queue := director._portal_queue.duplicate()
	combat.journey.current_depth().common_capacity = 0
	director.advance(3)
	_expect(director.emitted_count == 0 and director._portal_queue == queue, "cap mantém lista fixa")
	combat.journey.current_depth().common_capacity = 1
	director.advance(3)
	_expect(director.emitted_count == 1 and director._portal_queue == queue.slice(1), "retry sem reroll")
	director.advance(24.0)
	combat.journey.current_depth().common_capacity = 100
	director.advance(15.0)
	_expect(director.state == Events.State.FAILED and director.emitted_count == 1
		and combat.soul_choices.total_hero_souls == 0 and combat.lightweight_enemies.count() == 1,
		"grupo incompleto, sem rajada após t30 e sobrevivente preservado")
	director.advance(30)
	_expect(director.activate(Events.PORTAL), "segundo portal")
	director.advance(3)
	var count := combat.lightweight_enemies.count()
	combat.journey.state = CombatJourney.State.TRANSITION
	director.advance(30)
	_expect(director.state == Events.State.CANCELLED and combat.lightweight_enemies.count() == count,
		"transição cancela pendências sem apagar comuns")
	arena.free()


func _check_new_cards(mastery: MasteryProgress) -> void:
	var arena := _events_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	var eligible := choices._eligible(combat, combat.living_heroes().size())
	var cards: Array[int] = [Card.CURSED_ALTAR, Card.FORGOTTEN_TREASURE, Card.TREASURE_GOBLIN, Card.ABYSSAL_PORTAL]
	_expect(eligible.size() == 51 and SoulChoices.Card.size() == 51
		and SoulChoices.weights_for(cards, 0, 3, 1, 1) == PackedFloat32Array([1.25, 1.25, 1.25, 1.25]),
		"51 IDs e peso uniforme do evento")
	choices.absorb(10)
	choices.offer_if_ready(combat)
	var bounds := arena.combat_bounds
	choices.offer.assign([Card.TREASURE_GOBLIN, Card.ABYSSAL_PORTAL, Card.CURSED_ALTAR])
	arena.combat_bounds = Rect2()
	_expect(not choices.select(combat, Card.TREASURE_GOBLIN, choices.offer_id)
		and choices.bar_ashes == 10 and choices.offer.size() == 3
		and choices.offer.all(func(id: int) -> bool: return not SoulChoices.EVENT_CARDS.has(id)),
		"oferta só de eventos se recupera sem perder escolha")
	arena.combat_bounds = bounds
	choices.offer.assign([Card.TREASURE_GOBLIN, Card.METEOR, Card.TOWER_RESTORATION])
	_expect(choices.select(combat, Card.TREASURE_GOBLIN, choices.offer_id), "Goblin por carta")
	choices.absorb(20)
	choices.offer_if_ready(combat)
	choices.offer.assign([Card.THUNDERSTRIKE, Card.METEOR, Card.TOWER_RESTORATION])
	if combat.world_events.goblin != null:
		_expect(choices.select(combat, Card.THUNDERSTRIKE, choices.offer_id)
			and choices.confirm_target(combat, combat.world_events.goblin.global_position), "carta ofensiva intercepta")
		combat.advance(0.01)
		_expect(combat.world_events.state == Events.State.SUCCESS, "morte por carta")
	combat.world_events.advance(30)
	choices.absorb(15)
	choices.offer_if_ready(combat)
	choices.offer.assign([Card.ABYSSAL_PORTAL, Card.METEOR, Card.TOWER_RESTORATION])
	_expect(choices.select(combat, Card.ABYSSAL_PORTAL, choices.offer_id)
		and combat.world_events.event_id == Events.PORTAL, "Portal por carta")
	arena.free()


func _check_new_lab_events(mastery: MasteryProgress) -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = mastery
	root.add_child(lab)
	var choices := SoulChoices.new(mastery, 704)
	var combat := lab.combat
	var director := combat.world_events
	combat.hero_ai = false
	if choices.diagnose(combat, Card.TREASURE_GOBLIN):
		combat.skills.damage(director.goblin, 12, 0)
		combat.advance(0.01)
		_expect(director.state == Events.State.SUCCESS and choices.total_ashes == 0 and choices.total_hero_souls == 0,
			"recompensa do Goblin isolada no Lab")
	else:
		_expect(false, "Goblin no Lab")
	director.advance(30)
	_expect(choices.diagnose(combat, Card.ABYSSAL_PORTAL) and not combat.allows_profile_progress(), "Portal no Lab")
	combat.clear_enemies()
	_expect(director.state == Events.State.CANCELLED, "cancelamento no Lab")
	lab.free()
