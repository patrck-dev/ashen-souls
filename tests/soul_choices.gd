extends SceneTree

const JOURNEY := preload("res://tools/playtest_p03_1.gd")
const CATALOG := preload("res://data/enemies/species_catalog.tres")
const Card := SoulChoices.Card

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	_check_weights()
	if "--offer-groups" in OS.get_cmdline_user_args():
		_check_offer_groups(MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG))
		if not _failed:
			print("GODOT_OFFER_GROUPS_OK")
		quit(int(_failed))
		return
	if "--har-04" in OS.get_cmdline_user_args():
		_check_army_building()
		if not _failed:
			print("GODOT_HAR04_OK")
		quit(int(_failed))
		return
	var profile := SoulContractProfile.new()
	if not profile.open("default") or not profile.buy(0) or not profile.prepare(704):
		push_error("P05: perfil descartável")
		quit(1)
		return
	_check_offer_groups(profile.mastery)
	_check_queue_and_terminal(profile)
	_check_resolution_order(profile.mastery)
	_check_effects(profile.mastery)
	_check_meteors(profile.mastery)
	_check_activation_regions(profile.mastery)
	_check_eligibility(profile.mastery)
	_check_boss_gate(profile.mastery)
	_check_expanded_catalog(profile.mastery)
	_check_ground_geometry(profile.mastery)
	_check_new_areas(profile.mastery)
	_check_tornado_motion(profile.mastery)
	_check_experimental_control(profile.mastery)
	_check_freeze_attacks(profile.mastery)
	_check_time_distortion(profile.mastery)
	_check_new_support(profile.mastery)
	_check_wounded_clusters(profile.mastery)
	_check_lab_cards(profile.mastery)
	if not _failed:
		print("GODOT_AUTOMATIC_CARD_EFFECTS_OK")
	if "--active-only" not in OS.get_cmdline_user_args():
		_check_passives(profile.mastery)
	if not _failed:
		print("GODOT_SOUL_CHOICES_OK")
	quit(1 if _failed else 0)


func _make_arena(mastery: MasteryProgress, profile: SoulContractProfile = null) -> AshenArena:
	var arena: AshenArena = JOURNEY.ARENA.instantiate()
	var journey := JOURNEY.prepare(arena)
	root.add_child(arena)
	if profile != null:
		_expect(profile.configure_arena(arena), "equipe da P04")
	var combat := arena.combat
	combat.soul_choices = SoulChoices.new(mastery, 704)
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	combat.spawn_enabled = false
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	return arena


func _check_weights() -> void:
	var cards: Array[int] = [Card.METEOR, Card.INFERNO, Card.DIVINE_HEALING, Card.TOWER_RESTORATION,
		Card.SACRED_REPAIRS, Card.KNIGHT, Card.COMMON, Card.RARE, Card.EPIC]
	var weights := SoulChoices.weights_for(cards, 0, 1, 1.0, 0.2)
	for index in cards.size():
		_near(weights[index], [12.5, 12.5, 1.875, 22.5, 10.0, 60.0, 45.0, 12.0, 3.0][index],
			"peso contextual por carta")
	cards = [Card.RARE, Card.EPIC]
	weights = SoulChoices.weights_for(cards, 4, 0, 0.0, 1.0)
	_near(weights[0], 37.5, "Depth V renormaliza T2")
	_near(weights[1], 37.5, "Depth V renormaliza T3")


func _check_army_building() -> void:
	var cards: Array[int] = [Card.METEOR, Card.BATTLE_FURY, Card.VITALITY,
		Card.FORTIFICATION, Card.KNIGHT, Card.COMMON]
	for row in [[0, 5.0], [1, 4.0], [2, 3.0], [3, 2.0], [5, 2.0],
			[6, 1.5], [10, 1.5], [11, 1.0], [15, 1.0], [16, 0.75], [30, 0.75]]:
		var weights := SoulChoices.weights_for(cards, 2, row[0], 0.7, 0.7)
		var expected := [25.0, 15.0, 20.0, 10.0, 15.0 * row[1], 15.0 * row[1]]
		for index in cards.size():
			_near(weights[index], expected[index], "peso HAR-04 com %d recrutados" % row[0])
	var mastery := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	combat.enable_hero_progression()
	var knight := combat.living_heroes()[0]
	for other in combat.living_heroes().slice(1):
		combat.remove_hero(other)
	_expect(knight.loadout.hero_class.id == &"knight", "fixture começa com Knight")
	var eligible := choices._eligible(combat, 1)
	var baseline_rng := choices._rng.state
	var baseline_streak := choices._enhancement_streak
	var baseline := _sample_army_offers(combat, eligible)
	var summon := combat.add_hero(knight.loadout, arena.tower.global_position + Vector2(140, 120), knight.spawn_id)
	_expect(combat.begin_reposition(knight) and combat.living_heroes().size() == 1,
		"arrastado conta e invocação fica fora da contagem")
	choices._rng.state = baseline_rng
	choices._enhancement_streak = baseline_streak
	_expect(_sample_army_offers(combat, eligible) == baseline,
		"arrastado e invocação não mudam a distribuição")
	combat.cancel_reposition()
	combat.remove_hero(summon)
	for index in 15:
		combat.add_hero(knight.loadout, arena.tower.global_position + Vector2(150 + index * 20, 170))
	_expect(combat.living_heroes().size() == 16, "16 recrutados sem novo limite")
	choices._rng.state = baseline_rng
	choices._enhancement_streak = baseline_streak
	var large_army := _sample_army_offers(combat, eligible)
	_expect(baseline[0] > large_army[0] and baseline[1] > large_army[1],
		"recrutamentos e contratos saem mais com equipe pequena")
	_expect(baseline[2] > 0 and large_army[2] > 0, "existem ofertas sem recrutamento")
	print("HAR04 amostra 256 ofertas: recrutamento/contrato/sem ambos, 1 herói=%s, 16 heróis=%s" %
		[str(baseline), str(large_army)])
	for other in combat.living_heroes().slice(1):
		combat.remove_hero(other)
	combat.grant_event_xp(8.0)
	for card in [Card.KNIGHT, Card.COMMON]:
		var before := combat.living_heroes().size()
		choices.absorb(ceili(choices.threshold))
		_expect(choices.offer_if_ready(combat), "oferta real de três cartas")
		var id := choices.offer_id
		# Fixa só a escolha a testar; elegibilidade e reserva vêm da oferta real.
		choices.offer.assign([card])
		_expect(choices.select(combat, card, id) and not choices.select(combat, card, id),
			"uma única resolução por oferta")
		combat.advance(0.0)
		var heroes := combat.living_heroes()
		var recruit := heroes.back() as CombatHero
		_expect(heroes.size() == before + 1 and recruit != knight and recruit.run_level == 1
			and recruit.run_xp == 0.0 and recruit.loadout.hero_class.tier == 1
			and knight.run_xp == 8.0, "recruta uma vez, no nível 1 e sem XP retroativa")
		if card == Card.KNIGHT:
			_expect(recruit.loadout.hero_class == knight.loadout.hero_class, "classe duplicada elegível")
	var journey := combat.journey
	journey.use_lesser_bosses = true
	journey.use_boss_chests = true
	journey.state = CombatJourney.State.REWARD
	journey.boss_id = 704
	choices.stage_boss_chest(704, 0)
	var before_chest := combat.living_heroes().size()
	var ashes := choices.total_ashes
	var souls := choices.total_hero_souls
	_expect(choices.claim_boss_chest(combat) and not choices.claim_boss_chest(combat)
		and combat.living_heroes().size() == before_chest + 1
		and choices.total_ashes == ashes + 10 and choices.total_hero_souls == souls + 5,
		"baú mantém contrato e recursos com resgate único")
	arena.free()


func _sample_army_offers(combat: ArenaCombat, eligible: Array[int]) -> PackedInt32Array:
	var counts := PackedInt32Array([0, 0, 0])
	for trial in 256:
		var generated := combat.soul_choices._build_offer(combat, eligible)
		_expect(generated.size() == 3, "oferta HAR04 completa")
		var has_army_card := false
		for card: int in generated:
			_expect(eligible.has(card), "carta elegível")
			match SoulChoices.category_of(card):
				SoulChoices.Category.RECRUIT:
					counts[0] += 1
					has_army_card = true
				SoulChoices.Category.CONTRACT:
					counts[1] += 1
					has_army_card = true
		if not has_army_card:
			counts[2] += 1
	return counts


func _check_offer_groups(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	var all_cards := choices._eligible(combat, combat.living_heroes().size())
	var enhancements: Array[int] = [Card.METEOR, Card.INFERNO, Card.VITALITY, Card.FORTIFICATION]
	var mixed: Array[int] = [Card.METEOR, Card.INFERNO, Card.VITALITY, Card.KNIGHT, Card.COMMON, Card.RARE]
	var recruitment := SoulChoices.OfferGroup.RECRUITMENT
	var improvement := SoulChoices.OfferGroup.ENHANCEMENT
	var balance := SoulChoices.OFFER_BALANCE
	_near(balance.recruitment_probability(11), 0.30, "probabilidade base com multiplicador neutro")
	_expect(balance.recruitment_probability(1) > balance.recruitment_probability(16)
		and balance.recruitment_probability(11, 1.4) > balance.recruitment_probability(11),
		"HAR-04 e Pact of Rebirth conservam efeito no grupo")
	_expect(choices._enhancement_streak == 0, "nova run começa sem garantia acumulada")
	choices._build_offer(combat, enhancements)
	choices._build_offer(combat, enhancements)
	_expect(choices._enhancement_streak == 2, "duas ofertas sem recrutamento armam garantia")
	var forced := choices._build_offer(combat, mixed)
	_expect(forced.size() == 3 and forced.has(Card.KNIGHT) and forced.has(Card.COMMON)
		and forced.has(Card.RARE) and choices._enhancement_streak == 0,
		"terceira oferta exclusivamente de recrutamento")
	for index in 4:
		choices._build_offer(combat, enhancements)
	_expect(choices._enhancement_streak == 2, "garantia permanece pendente quando recrutamento é impossível")
	var no_contract: Array[int] = [Card.KNIGHT, Card.ARCHER, Card.METEOR, Card.INFERNO, Card.VITALITY]
	var fallback := choices._build_offer(combat, no_contract)
	_expect(fallback.size() == 3 and SoulChoices.group_of(fallback[0]) == improvement
		and choices._enhancement_streak == 2, "não duplica herói específico para preencher grupo")
	var common_only: Array[int] = [Card.COMMON]
	var repeated := choices._build_offer(combat, common_only)
	_expect(repeated == [Card.COMMON, Card.COMMON, Card.COMMON] and choices._enhancement_streak == 0,
		"três contratos comuns permitidos como fallback")
	var two_options: Array[int] = [Card.KNIGHT, Card.COMMON]
	var filled := choices._build_offer(combat, two_options)
	_expect(filled.size() == 3 and filled.count(Card.KNIGHT) == 1 and filled.count(Card.COMMON) == 2,
		"esgota opções distintas antes de repetir contrato")
	var impossible: Array[int] = [Card.KNIGHT, Card.METEOR]
	var streak_before := choices._enhancement_streak
	_expect(choices._build_offer(combat, impossible).is_empty() and choices._enhancement_streak == streak_before,
		"não gera oferta parcial nem consome garantia")
	var rng_before := choices._rng.state
	var count_before := choices._enhancement_streak
	var sequence: Array = []
	var streak := 0
	for trial in 256:
		var generated := choices._build_offer(combat, all_cards)
		sequence.append(generated)
		_expect(generated.size() == 3, "três cartas por oferta")
		if generated.size() != 3:
			continue
		var group := SoulChoices.group_of(generated[0])
		for card: int in generated:
			_expect(all_cards.has(card) and SoulChoices.group_of(card) == group, "sem mistura nem carta inelegível")
			_expect(generated.count(card) == 1 or SoulChoices.category_of(card) == SoulChoices.Category.CONTRACT,
				"somente contratos podem repetir")
		streak = 0 if group == recruitment else streak + 1
		_expect(streak <= 2, "garantia impede terceira melhoria consecutiva")
	choices._rng.state = rng_before
	choices._enhancement_streak = count_before
	for trial in 256:
		_expect(choices._build_offer(combat, all_cards) == sequence[trial], "sorteio determinístico pela seed")
	# Real offer stays stable across polls and consumes the counter only when opened.
	choices._enhancement_streak = 2
	choices.absorb(ceili(choices.threshold))
	_expect(choices.offer_if_ready(combat), "oferta real com garantia")
	var displayed := choices.offer.duplicate()
	var serial := choices.offer_id
	var streak_at_open := choices._enhancement_streak
	var rng_at_open := choices._rng.state
	_expect(displayed.size() == 3 and SoulChoices.group_of(displayed[0]) == recruitment,
		"garantia também vale no fluxo real")
	_expect(choices.offer_if_ready(combat) and choices.offer == displayed and choices.offer_id == serial
		and choices._enhancement_streak == streak_at_open and choices._rng.state == rng_at_open,
		"reconsultar oferta não sorteia nem conta novamente")
	_expect(all_cards.has(Card.COMMON), "contrato comum elegível na fixture")
	choices.offer.assign([Card.COMMON, Card.COMMON, Card.COMMON])
	var heroes_before := combat.living_heroes().size()
	_expect(choices.select(combat, Card.COMMON, serial) and not choices.select(combat, Card.COMMON, serial)
		and choices.queued_count() == 1, "três contratos iguais registram uma única escolha")
	combat.advance(0.0)
	_expect(combat.living_heroes().size() == heroes_before + 1, "contrato repetido recruta apenas um herói")
	var fresh := SoulChoices.new(mastery, 704)
	_expect(fresh._enhancement_streak == 0, "nova instância reinicia garantia")
	arena.free()


func _check_queue_and_terminal(profile: SoulContractProfile) -> void:
	var arena := _make_arena(profile.mastery, profile)
	var combat := arena.combat
	var choices := combat.soul_choices
	var point := arena.tower.global_position + Vector2(180, 120)
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1)
	enemy.take_damage(enemy.current_hp())
	enemy.take_damage(100.0)
	_expect(combat.crystals.active_count() == 1 and choices.total_ashes == 0, "baixa única antes da absorção")
	combat.advance(0.9)
	_expect(choices.total_ashes == 0, "atraso da coleta preservado")
	combat.advance(1.0)
	_expect(choices.total_ashes == 1 and choices.bar_ashes == 1
		and combat.progress.collected_crystals == 0, "uma Cinza absorvida e nenhum cristal legado")
	choices.absorb(62)
	combat.advance(0.0)
	var combat_time := combat.elapsed_seconds
	var horde_time := combat.journey.horde_seconds
	for index in 3:
		var offer := choices.offer.duplicate()
		var id := choices.offer_id
		_expect(offer.size() == 3 and choices.threshold == (index + 1) * 10, "fila 10/20/30 e três opções")
		if offer.size() == 3:
			for card: int in offer:
				_expect(SoulChoices.group_of(card) == SoulChoices.group_of(offer[0])
					and (offer.count(card) == 1 or SoulChoices.category_of(card) == SoulChoices.Category.CONTRACT),
					"fila preserva grupo e regra de duplicatas")
		combat.advance(10.0)
		_expect(combat.elapsed_seconds == combat_time and combat.journey.horde_seconds == horde_time,
			"fila congela ambos os relógios")
		var pick: int = offer[0]
		_expect(choices.select(combat, pick, id), "confirma única")
		_expect(choices.queued_count() == index + 1, "escolhas ficam registradas durante toda a fila")
		_expect(not choices.select(combat, pick, id), "callback de oferta antiga rejeitado")
	_expect(choices.bar_ashes == 3 and choices.threshold == 40 and choices.total_ashes == 63
		and choices.offer.is_empty() and combat.journey.active() and profile.ashes == 0,
		"excedente e três contabilidades independentes")
	var reload := SoulContractProfile.new()
	_expect(reload.open("default") and reload.ashes == 0, "interrupção não concede Cinzas")
	choices.absorb(36)
	var pending := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[1], -point, 1)
	pending.take_damage(pending.current_hp())
	var cycle := profile.cycle
	arena.tower.health.take_damage(arena.tower.health.current)
	combat.crystals.settle()
	_expect(choices.closed and choices.total_ashes == 100 and choices.bar_ashes == 0 and choices.offer.is_empty(),
		"reconciliação de drop sem nova carta")
	_expect(profile.finish(cycle, combat.journey, choices)
		and not profile.finish(cycle, combat.journey, choices) and profile.ashes == 100, "crédito terminal único")
	reload = SoulContractProfile.new()
	_expect(reload.open("default") and reload.ashes == 100, "recarrega o saldo descartável")
	arena.free()


func _check_resolution_order(mastery: MasteryProgress) -> void:
	for heal_first in [false, true]:
		var arena := _make_arena(mastery)
		var combat := arena.combat
		var choices := combat.soul_choices
		var tower := arena.tower.health
		var maximum := tower.maximum
		tower.take_damage(maximum * 0.8)
		var before := tower.current
		var cards := [Card.TOWER_RESTORATION, Card.FORTIFICATION] if heal_first else [Card.FORTIFICATION, Card.TOWER_RESTORATION]
		choices.absorb(30)
		choices.offer_if_ready(combat)
		for card: int in cards:
			choices.offer.assign([card])
			_expect(choices.select(combat, card, choices.offer_id), "aceita carta na fila de ordem")
		_near(tower.current, before, "nenhum efeito antes da retomada")
		combat.advance(0.0)
		var healed := maximum if heal_first else maximum * 1.15
		_near(tower.current, before + 0.15 * maximum + 0.30 * healed, "cura usa HP máximo na posição correta da fila")
		arena.free()


func _check_effects(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	var hero := combat.living_heroes()[0]
	var point := arena.tower.global_position + Vector2(150, 90)
	var stats := EnemyStats.new()
	stats.max_hp = 50
	var a := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats)
	var b := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(89, 0), 1, stats)
	b.global_position += Vector2(105, 0)
	var first := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(22, 0), 1, stats)
	_expect(first != null, "concentração com dois inimigos")
	_pick(combat, Card.INFERNO, point)
	_near(a.current_hp(), 50.0, "Tornado sem impacto no t=0")
	combat.advance(0.39)
	_near(a.current_hp(), 50.0, "sem pulso precoce")
	# Um novo limiar pausa também a área, o deslocamento da coleta e o cooldown de drag.
	choices.absorb(ceili(choices.threshold))
	combat.reposition_remaining = 2.0
	combat.crystals.drop_at(point, 1, 999)
	var status := SkillStatus.new(8.0, hero.spawn_id)
	hero.set_status(&"test_pause", status)
	combat.advance(0.0)
	var projectile := combat._fire_projectile(hero, hero.global_position, a, 100.0, 1.0)
	var departure := projectile.global_position
	var starting_total := choices.total_ashes
	combat.advance(10.0)
	_expect(a.current_hp() == 50.0 and projectile.global_position == departure
		and combat.crystals.active_count() == 1 and choices.total_ashes == starting_total
		and status.remaining == 8.0 and combat.reposition_remaining == 2.0
		and combat.try_reposition(hero, point) == ArenaCombat.Drop.INACTIVE, "pausa integral")
	projectile.cancel()
	_pick(combat, Card.TOWER_RESTORATION, point)
	combat.advance(0.01)
	_near(a.current_hp(), 47.0, "primeiro pulso em t=0,4")
	combat.advance(5.0)
	_near(a.current_hp(), 14.0, "doze pulsos completos")
	_near(b.current_hp(), 50.0, "fora do raio do Tornado")

	hero.health.take_damage(hero.health.maximum * 0.8)
	_pick(combat, Card.DIVINE_HEALING, hero.global_position)
	_near(hero.health.current, hero.health.maximum * 0.2, "Divine Healing sem pulso inicial")
	combat.advance(1.0)
	_near(hero.health.current, hero.health.maximum * 0.3, "primeiro pulso global cura 10%")
	_pick(combat, Card.DIVINE_HEALING, Vector2.ZERO)
	combat.advance(1.0)
	_near(hero.health.current, hero.health.maximum * 0.4, "repetir Divine Healing renova sem cura duplicada")
	var tower := arena.tower.health
	tower.take_damage(tower.maximum * 0.7)
	_pick(combat, Card.TOWER_RESTORATION, point)
	_near(tower.current, tower.maximum * 0.60, "restauração de 30%")
	_pick(combat, Card.SACRED_REPAIRS, point)
	combat.advance(2.0)
	_near(tower.current, tower.maximum * 0.61, "0,5% por segundo com um acúmulo")
	_pick(combat, Card.SACRED_REPAIRS, point)
	combat.advance(2.0)
	_near(tower.current, tower.maximum * 0.63, "1% por segundo com dois acúmulos")
	_expect(not choices._eligible(combat, combat.living_heroes().size()).has(Card.SACRED_REPAIRS), "cap da passiva")

	for card in [Card.KNIGHT, Card.COMMON, Card.RARE, Card.EPIC]:
		var living := combat.living_heroes()
		_pick(combat, card, point)
		var after := combat.living_heroes()
		var tier := 1 if card == Card.KNIGHT else int(card) - Card.COMMON + 1
		_expect(after.size() == living.size() + 1 and after.back().loadout.hero_class.tier == tier
			and after.back().loadout.rarity == HeroLoadout.Rarity.LEGACY and not combat.allows_profile_progress(),
			"recrutamento imediato de tier exato sem loja")
	arena.free()


func _check_meteors(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	combat.lightweight_enemies.common_collisions = false
	var radius := combat.soul_choices.effective_radius(Card.METEOR)
	var first := arena.tower.global_position + Vector2(120, 0)
	var stats := EnemyStats.new()
	stats.max_hp = 200
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], first, 1, stats)
	var hero := combat.living_heroes()[0]
	var hp := hero.health.current
	_pick(combat, Card.METEOR, Vector2.ZERO)
	var vfx := SoulChoices.active_effect(Card.METEOR).sprite
	combat.advance(vfx.event_delay() - 0.01)
	_near(enemy.current_hp(), 200.0, "Meteor aguarda o frame de impacto")
	combat.advance(0.01)
	_near(enemy.current_hp(), 195.0, "primeiro meteoro atinge a concentração próxima")
	var meteors := 1
	for index in 7:
		combat.advance(0.75)
		var cues := combat.visuals.card_effects._cues
		_expect(cues.size() == 1 and cues[0].rule.visual == SoulCardEffect.Visual.METEOR
			and arena.combat_bounds.has_point(cues[0].center) and cues[0].radius == radius
			and GroundArea.contains(cues[0].center, arena.tower.global_position, 250.0 * 250.0),
			"cada meteoro tem VFX próprio no raio real")
		meteors += 1
	_expect(meteors == 8 and combat.skills.persistent_areas.active.is_empty()
		and hero.health.current == hp, "oito impactos, sem fogo amigo ou timers órfãos")
	arena.free()


func _check_activation_regions(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	# This fixture measures targeting rather than the E08.1 spawn occupancy policy.
	combat.lightweight_enemies.common_collisions = false
	var tower := arena.tower.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = 17122026
	var hole_rule := SoulChoices.active_effect(Card.ABYSSAL_RIFT)
	_near(hole_rule.duration, 6.0, "Black Hole dura seis segundos")
	_expect(hole_rule.pulse_limit == 12, "Black Hole tem doze pulsos")
	var freeze_rule := SoulChoices.active_effect(Card.DIVINE_JUDGMENT)
	_near(freeze_rule.radius, 264.5, "raio adicional de Freeze")
	_near(freeze_rule.sprite.offset.y, 32.0, "offset do gelo")
	# Empty arena: deterministic seeded fallback and no dependency on zoom.
	for card: int in [Card.METEOR, Card.THUNDERSTRIKE, Card.ABYSSAL_RIFT]:
		var rule := SoulChoices.active_effect(card)
		var minimum := rule.activation_min_radius
		var maximum := rule.activation_max_radius
		for index in 32:
			var point := SoulCardTargeting.resolve_near_tower(combat, SoulCardEffect.Target.ENEMY_CLUSTER,
				rule.radius, rng, minimum, maximum).center
			var distance := GroundArea.distance_squared(point - tower)
			_expect(point.is_finite() and arena.combat_bounds.has_point(point)
				and distance >= minimum * minimum and distance <= maximum * maximum, "fallback dentro da região")
		var state := rng.state
		var before := SoulCardTargeting.resolve_near_tower(combat, SoulCardEffect.Target.RANDOM_POSITION,
			rule.radius, rng, minimum, maximum).center
		var zoom := arena.camera.zoom
		arena.camera.zoom = zoom * 2.0
		arena.camera.force_update_scroll()
		rng.state = state
		var after := SoulCardTargeting.resolve_near_tower(combat, SoulCardEffect.Target.RANDOM_POSITION,
			rule.radius, rng, minimum, maximum).center
		_expect(before == after, "zoom não altera sorteio em coordenadas do mundo")
		arena.camera.zoom = zoom
		arena.camera.force_update_scroll()
	# Constrain the battlefield to an impossible annular intersection. Never fall back to the tower.
	var original_bounds := arena.combat_bounds
	arena.combat_bounds = Rect2(tower - Vector2(20, 10), Vector2(40, 20))
	_expect(not SoulCardTargeting.resolve_near_tower(combat, SoulCardEffect.Target.ENEMY_CLUSTER,
		hole_rule.radius, rng, 180.0, 320.0).center.is_finite(), "anel impossível não retorna centro proibido")
	arena.combat_bounds = Rect2(tower + Vector2(0, -0.01), Vector2(400, 0.02))
	var clipped := SoulCardTargeting.resolve_near_tower(combat, SoulCardEffect.Target.RANDOM_POSITION,
		hole_rule.radius, rng, 180.0, 320.0).center
	var clipped_distance := GroundArea.distance_squared(clipped - tower)
	_expect(clipped.is_finite() and arena.combat_bounds.has_point(clipped)
		and clipped_distance >= 180.0 * 180.0 and clipped_distance <= 320.0 * 320.0,
		"interseção estreita tem fallback geométrico válido")
	arena.combat_bounds = original_bounds
	var stats := EnemyStats.new()
	stats.max_hp = 1000
	var near_units: Array[CombatTarget] = []
	for index in 4:
		var point := tower + Vector2(120 + index * 8, -12 + index * 4)
		near_units.append(combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats))
	var distant_units: Array[CombatTarget] = []
	for index in 6:
		var point := tower + Vector2(-410 + index * 6, 10)
		distant_units.append(combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats))
	# Validate the actual scheduled impact centers, not only the selector.
	for card: int in [Card.METEOR, Card.THUNDERSTRIKE]:
		var rule := SoulChoices.active_effect(card)
		_pick(combat, card, Vector2.ZERO)
		var plays := combat.visuals.card_effects._sprites.filter(
			func(item: SoulCardVisuals.Playback) -> bool: return item.config == rule.sprite)
		var count := 8 if card == Card.METEOR else 7
		_expect(plays.size() == count, "quantidade de impactos programados")
		if plays.size() != count:
			continue
		for item: SoulCardVisuals.Playback in plays:
			_expect(GroundArea.contains(item.point, tower, 250.0 * 250.0)
				and arena.combat_bounds.has_point(item.point), "todo impacto permanece perto da torre")
		var first := plays[0] as SoulCardVisuals.Playback
		for enemy in near_units:
			_expect(GroundArea.contains(enemy.global_position, first.point, rule.radius * rule.radius),
				"primeiro impacto cobre maior grupo atingível")
		for enemy in distant_units:
			_expect(not GroundArea.contains(enemy.global_position, first.point, rule.radius * rule.radius),
				"grupo distante não desloca primeiro impacto")
		var distinct := false
		for index in range(1, plays.size()):
			if plays[index].point != first.point:
				distinct = true
		_expect(distinct, "impactos seguintes são sorteados")
		combat.advance(8.0)
	_pick(combat, Card.ABYSSAL_RIFT, Vector2.ZERO)
	_expect(not combat.lightweight_enemies.black_holes.is_empty(), "Black Hole encontra centro permitido")
	if not combat.lightweight_enemies.black_holes.is_empty():
		var center := combat.lightweight_enemies.black_holes.back().center
		var distance := GroundArea.distance_squared(center - tower)
		_expect(distance >= 180.0 * 180.0 and distance <= 320.0 * 320.0, "cluster e refinamento do Black Hole respeitam anel")
	arena.free()


func _check_eligibility(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	for hero in combat.living_heroes():
		combat.remove_hero(hero)
	arena.combat_bounds = Rect2(arena.tower.global_position, Vector2(5, 5))
	choices.repairs = 2
	choices.absorb(10)
	combat.advance(0.0)
	var fallback: Array[int] = []
	fallback.assign(SoulChoices.OFFENSIVE)
	fallback.append(Card.TOWER_RESTORATION)
	for passive: int in SoulChoices.PASSIVES:
		fallback.append(passive)
	var distinct := {}
	for card in choices.offer:
		_expect(fallback.has(card), "carta possível sem heróis e sem espaço")
		distinct[card] = true
	_expect(distinct.size() == 3, "três opções distintas mesmo sem recrutas e no cap da passiva")
	arena.free()


func _check_boss_gate(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	combat.journey.depth_index = 4
	combat.journey.state = CombatJourney.State.REWARD
	choices.absorb(10)
	combat.advance(1.0)
	_expect(choices.offer.is_empty(), "confirmação do chefe mantém prioridade")
	combat.journey.confirm_reward()
	combat.advance(3.0)
	_expect(choices.offer.size() == 3 and combat.journey.combat_seconds == 0.0,
		"oferta pendente antes de avançar a transição")
	var point := arena.tower.global_position + Vector2(160, 100)
	_pick(combat, Card.TOWER_RESTORATION, point)
	combat.crystals.drop_at(point, 1, 123)
	combat.advance(10.0)
	_expect(combat.journey.ending == CombatJourney.Ending.SLICE_COMPLETE
		and combat.progress.outcome == RunProgress.Outcome.ACTIVE and choices.closed
		and choices.total_ashes == 11 and choices.offer.is_empty(), "reconcilia fim provisório sem vitória")
	arena.free()


func _check_expanded_catalog(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	combat.enable_hero_progression()
	var choices := combat.soul_choices
	var eligible := choices._eligible(combat, combat.living_heroes().size())
	_expect(eligible.size() == 48 and SoulChoices.Card.size() == 48
		and SoulChoices.Category.size() == 6, "catálogo de 48 cartas em seis categorias")
	for id: int in SoulChoices.Card.values():
		_expect(eligible.count(id) == 1 and not SoulChoiceOverlay.title_for(id).is_empty(), "ID único e apresentável")
	var recruits: Array[int] = [Card.KNIGHT, Card.ARCHER, Card.BARD, Card.ALCHEMIST]
	var weights := SoulChoices.weights_for(recruits, 0, 3, 0.8, 0.8)
	_near(weights[0], 11.25, "T1 dividido entre as classes existentes")
	_near(weights[1], 11.25, "mesmo peso dentro do T1")
	_near(weights[2], 6.0, "peso T2")
	_near(weights[3], 1.5, "peso T3")
	weights = SoulChoices.weights_for([Card.BARD, Card.ALCHEMIST], 0, 3, 0.8, 0.8)
	_near(weights[0], 24.0, "tiers indisponíveis saem do denominador")
	_near(weights[1], 6.0, "T3 renormalizado")
	weights = SoulChoices.weights_for([Card.DIVINE_HEALING, Card.SACRED_GROUND, Card.BATTLE_FURY],
		0, 3, 0.2, 0.8)
	_near(weights[0], 10.0, "cura instantânea tem peso contextual")
	_near(weights[1], 10.0, "cura periódica tem peso contextual")
	_near(weights[2], 5.0, "buff não herda peso das curas")
	for card: int in SoulChoices.RECRUIT_CLASSES:
		var count := combat.living_heroes().size()
		_pick(combat, card, Vector2.ZERO)
		var living := combat.living_heroes()
		var hero := living.back() as CombatHero
		_expect(living.size() == count + 1 and hero.loadout.hero_class.id == SoulChoices.RECRUIT_CLASSES[card]
			and hero.run_level == 1 and hero.run_xp == 0.0, "recrutamento específico")
	arena.free()


func _check_new_areas(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var thunder := SoulChoices.active_effect(Card.THUNDERSTRIKE)
	var point := arena.tower.global_position + Vector2(120, 0)
	var stats := EnemyStats.new()
	stats.max_hp = 100
	var inside := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats)
	# Two targets against one: remove the ambiguity of an equal-score tie.
	var second := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(32, 0), 1, stats)
	_expect(second != null, "segundo alvo da concentração do primeiro raio")
	var fringe := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], arena.tower.global_position + Vector2(-120, 0), 1, stats)
	_pick(combat, Card.THUNDERSTRIKE, point)
	combat.advance(thunder.sprite.event_delay() - 0.01)
	_near(inside.current_hp(), 100.0, "Thunderstrike aguarda o frame de impacto")
	combat.advance(0.01)
	_near(inside.current_hp(), 88.0, "Thunderstrike atinge a concentração inicial")
	if second != null:
		_near(second.current_hp(), 88.0, "Thunderstrike atinge o segundo inimigo da concentração")
	_near(fringe.current_hp(), 100.0, "Thunderstrike fora da área")
	combat.advance(6.0)
	_expect(combat.skills.persistent_areas.active.is_empty(), "sete raios durante a janela de 7 s")

	_pick(combat, Card.ARROW_RAIN, point)
	var army := SoulChoices.active_effect(Card.ARROW_RAIN)
	var portals := combat.visuals.card_effects._sprites.filter(
		func(item: SoulCardVisuals.Playback) -> bool: return item.config == army.sprite)
	_expect(portals.size() == 6, "seis portais")
	var origin := arena.tower.global_position + Vector2(0, 4)
	var ring_radius := 0.0
	for index in portals.size():
		var portal := portals[index] as SoulCardVisuals.Playback
		var radius := sqrt(GroundArea.distance_squared(portal.point - origin))
		if index == 0:
			ring_radius = radius
		_near(radius, ring_radius, "posições no mesmo anel elíptico")
		_expect(portal.image.z_index == arena.tower.z_index + (-1 if index < 2 else 1),
			"profundidade de cada portal")
	var before := combat._heroes.size()
	combat.advance(army.sprite.event_delay() - 0.01)
	_expect(combat._heroes.size() == before, "esqueletos ainda não materializados")
	combat.advance(0.01)
	_expect(combat._heroes.size() == before + 6, "seis esqueletos no frame de materialização")
	var baseline := HeroLoadout.new()
	baseline.hero_class = army.summon_reference
	for summon: CombatHero in combat._heroes.slice(before):
		_expect(summon.summoner_id == -1 and summon.loadout.hero_class == HeroSkills.SKELETON,
			"unidade compartilhada fica fora da cota do Necromancer")
		_near(summon.health.maximum, baseline.max_hp * 0.4, "HP herdado")
		_near(summon.loadout.attack_damage, baseline.attack_damage * 0.5, "ATK herdado")
		_near(summon.life_remaining, 12.0, "duração compartilhada")
	if combat._heroes.size() > before:
		var summon := combat._heroes[before] as CombatHero
		print("SKELETON_ARMY hp=%s atk=%s interval=%s movement=%s reach=%s" % [
			summon.health.maximum, summon.loadout.attack_damage, summon.loadout.attack_interval,
			summon.loadout.move_speed, summon.loadout.attack_reach])
	combat.advance(12.0)
	_expect(combat._heroes.size() == before, "esqueletos expiram no relógio de combate")
	_pick(combat, Card.ARROW_RAIN, point)
	combat.advance(army.sprite.event_delay())
	_pick(combat, Card.ARROW_RAIN, point)
	combat.progress.resolve(false)
	_expect(combat._heroes.size() == before and combat.skills.persistent_areas.active.is_empty()
		and combat.visuals.card_effects._sprites.is_empty(), "fim da run limpa summons, portais e eventos de spawn")
	arena.free()


func _check_tornado_motion(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var point := arena.tower.global_position + Vector2(150, 40)
	var stats := EnemyStats.new()
	stats.max_hp = 100
	var target := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats)
	var farther := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(130, 0), 1, stats)
	_pick(combat, Card.INFERNO, point)
	var tornado := combat.skills.persistent_areas.active[0]
	_expect(tornado.center == point and tornado.tracked_target == target, "tornado nasce no inimigo mais próximo")
	target.global_position += Vector2(60, 0)
	combat.advance(0.4)
	_near(tornado.center.x, point.x + 12.0, "tornado desloca a 30 px/s")
	_near(target.current_hp(), 97.0, "dano no raio móvel no primeiro pulso")
	target.receive_damage(1000.0)
	combat.advance(0.09)
	_expect(tornado.tracked_target == target, "sem nova busca antes de 0,5 s")
	combat.advance(0.02)
	_expect(tornado.tracked_target == farther, "reaquisição de alvo próximo no intervalo")
	arena.free()


func _check_experimental_control(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var tower := arena.tower.global_position
	var stats := EnemyStats.new()
	stats.max_hp = 100
	var center := tower + Vector2(95, 65)
	var frozen := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], center, 1, stats)
	var boss := combat.add_boss(tower + Vector2(0, -145))
	var boss_hp := boss.health.current
	_pick(combat, Card.DIVINE_JUDGMENT, center)
	_expect(frozen.freeze_remaining == 5.0 and frozen.visual_sprite().material == combat.lightweight_enemies._ice_material,
		"Freeze aplica duração e cor aos comuns presentes")
	_near(boss.health.current, boss_hp, "Freeze não causa dano ao chefe")
	_near(frozen.take_damage(5.0), 6.0, "Freeze multiplica dano recebido uma vez")
	combat.advance(1.0)
	_pick(combat, Card.DIVINE_JUDGMENT, center)
	_near(frozen.take_damage(5.0), 6.0, "reaplicação renova sem acumular")
	var later := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], center + Vector2(45, 45), 1, stats)
	_expect(later.freeze_remaining == 0.0, "entrada tardia não congela")
	_pick(combat, Card.ABYSSAL_RIFT, center)
	var area := combat.lightweight_enemies.black_holes[0]
	boss.global_position = area.center + Vector2(0, -60)
	var boss_position := boss.global_position
	var frozen_position := frozen.global_position
	later.global_position = area.center + Vector2(110, 0)
	var distance := later.global_position.distance_to(area.center)
	combat.advance(0.49)
	_expect(frozen.global_position == frozen_position and later.global_position.distance_to(area.center) < distance,
		"atração move comuns livres e respeita Freeze")
	_near(boss.health.current, boss_hp, "sem dano antes do primeiro pulso")
	combat.advance(0.01)
	_near(boss.health.current, boss_hp - 0.75, "chefe recebe o pulso sem ser atraído")
	_expect(boss.global_position == boss_position, "Black Hole mantém a posição do chefe")
	combat.journey.paused = true
	var remaining := frozen.freeze_remaining
	combat.advance(3.0)
	_near(frozen.freeze_remaining, remaining, "pausa preserva Freeze")
	combat.journey.paused = false
	combat.advance(4.5)
	_expect(frozen.freeze_remaining == 0.0 and frozen._freeze_material == null,
		"fim do Freeze restaura a cor")
	_near(frozen.take_damage(5.0), 5.0, "fim do Freeze restaura o dano normal")
	combat.advance(3.0)
	_near(boss.health.current, boss_hp - 9.0, "Black Hole totaliza 12 pulsos")
	combat.advance(0.01)
	_expect(combat.lightweight_enemies.black_holes.is_empty(), "campo termina com a área persistente")
	arena.free()


func _check_ground_geometry(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var center := arena.tower.global_position + Vector2(250, 100)
	var geometry := HeroActionArea.new()
	geometry.shape = HeroSkill.Action.CIRCLE
	geometry.origin = center
	geometry.direction = Vector2.DOWN
	geometry.radius = 100.0
	var expected := Rect2(center - Vector2(100, 50), Vector2(200, 100))
	var outline_bounds := Rect2(geometry.outline()[0], Vector2.ZERO)
	for point in geometry.outline():
		outline_bounds = outline_bounds.expand(point)
	_expect(outline_bounds.is_equal_approx(expected), "contorno acompanha os eixos do filtro")
	for signs in [1.0, -1.0]:
		_expect(geometry.contains(center + Vector2(100.0 * signs, 0.0))
			and geometry.contains(center + Vector2(0.0, 50.0 * signs)), "inclui os extremos da elipse")
		_expect(not geometry.contains(center + Vector2(101.0 * signs, 0.0))
			and not geometry.contains(center + Vector2(0.0, 51.0 * signs)), "exclui pontos além dos extremos")
	geometry.radius = 120.0
	_expect(geometry.contains(center + Vector2(120, 0)) and geometry.contains(center + Vector2(0, 60))
		and not geometry.contains(center + Vector2(0, 61)), "bônus de raio escala os dois eixos")
	var settings := GroundArea.settings
	var original_ratio: float = settings.ground_area_y_ratio
	settings.set(&"ground_area_y_ratio", 1.0)
	_expect(geometry.contains(center + Vector2(0, 120)), "proporção global atualiza áreas existentes")
	settings.set(&"ground_area_y_ratio", original_ratio)

	var tower := arena.tower
	var group := combat.lightweight_enemies
	var stats := EnemyStats.new()
	stats.max_hp = 100
	var species := CATALOG.lightweight_pool[0]
	var horizontal := group.spawn(species, center, 1, stats)
	var vertical := group.spawn(species, center + Vector2(50, 0), 1, stats)
	horizontal.global_position = tower.global_position + Vector2(tower.attack_radius, 0)
	vertical.global_position = tower.global_position + Vector2(0, tower.attack_radius * 0.5 + 1)
	_expect(tower.aim_shot(0.0, [vertical, horizontal]) == horizontal, "torre rejeita alvo mais próximo fora da elipse")
	var freeze_radius := combat.soul_choices.effective_radius(Card.DIVINE_JUDGMENT)
	horizontal.global_position = tower.global_position + Vector2(freeze_radius, 0)
	vertical.global_position = tower.global_position + Vector2(0, freeze_radius * 0.5 + 1)
	_pick(combat, Card.DIVINE_JUDGMENT, tower.global_position)
	_expect(horizontal.freeze_remaining > 0.0 and vertical.freeze_remaining == 0.0, "Freeze usa o alcance elíptico da torre")

	_pick(combat, Card.ABYSSAL_RIFT, center)
	var hole := group.black_holes[0]
	horizontal.global_position = hole.center + Vector2(hole.radius, 0)
	vertical.global_position = hole.center + Vector2(0, hole.radius * 0.5 + 1)
	_expect(group._black_hole_motion(horizontal.global_position, 0.1).is_finite()
		and not group._black_hole_motion(vertical.global_position, 0.1).is_finite(), "Black Hole atrai só dentro dos eixos")
	combat.skills.advance_damage_areas(combat.enemy_targets(), hole.interval)
	_expect(horizontal.current_hp() < stats.max_hp and vertical.current_hp() == stats.max_hp,
		"pulso do Black Hole tem a mesma fronteira da atração")
	arena.free()


func _check_freeze_attacks(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var tower := arena.tower
	var footprint := tower.get_footprint()
	var point := Vector2(footprint.get_center().x, footprint.end.y + 18.0)
	var melee_stats := EnemyStats.new()
	melee_stats.attack_damage = 1
	var melee := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, melee_stats)
	var ranged_stats := EnemyStats.new()
	ranged_stats.attack_type = EnemyStats.AttackType.RANGED
	ranged_stats.attack_damage = 2
	var ranged := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(45, 10), 1, ranged_stats)
	combat._fire_journey_enemy_projectile(ranged, combat.lightweight_enemies._tower_target)
	var shot := combat.projectiles_layer.get_child(-1) as CombatProjectile
	melee.start_attack(1.0, 0.5, 1.0)
	var hp := tower.health.current
	_pick(combat, Card.DIVINE_JUDGMENT, point)
	_expect(melee._attack_remaining == 0.0 and not shot._active, "Freeze cancela pose e projétil em curso")
	combat.enemy_ai = true
	combat.advance(4.99)
	_near(tower.health.current, hp, "Freeze impede todo dano dos ataques cancelados")
	_near(melee.next_attack_at, 1.0, "Freeze preserva a cadência original")
	combat.advance(0.01)
	_near(tower.health.current, hp, "nenhum golpe acumulado no descongelamento")
	combat.advance(0.01)
	_near(tower.health.current, hp - melee_stats.attack_damage, "somente um novo ataque após o descongelamento")
	arena.free()


func _check_time_distortion(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	combat.enemy_ai = true
	var tower := arena.tower.global_position
	var slow := EnemyStats.new()
	slow.move_speed = 40.0
	slow.max_hp = 100
	var fast := EnemyStats.new()
	fast.move_speed = 85.0
	fast.max_hp = 100
	var first := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], tower + Vector2(-285, -75), 1, slow)
	var clock := SoulChoices.active_effect(Card.TIME_DISTORTION).sprite
	_near(clock.fps, 18.0, "relógio a 18 FPS")
	_expect(clock.event_frame == 19 and clock.event_delay() < clock.duration(), "ativação no último quarto do relógio")
	var ground := arena.get_node(^"Ground") as Node2D
	var ground_before := ground.modulate
	_pick(combat, Card.TIME_DISTORTION, Vector2.ZERO)
	_pick(combat, Card.TIME_DISTORTION, Vector2.ZERO)
	_expect(combat.visuals.card_effects._sprites.size() == 1, "uma animação por preparação pendente")
	combat.journey.paused = true
	combat.advance(2.0)
	_near(combat._time_windup, clock.event_delay(), "pausa preserva o relógio")
	combat.journey.paused = false
	combat.advance(clock.event_delay() - 0.01)
	_expect(combat.time_distortion_remaining == 0.0 and ground.modulate == ground_before,
		"relógio aparece antes de qualquer alteração de gameplay")
	combat.advance(0.01)
	_near(combat.time_distortion_remaining, 6.0, "frame de evento inicia seis segundos completos")
	var newcomer := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], tower + Vector2(290, -120), 1, fast)
	var boss := combat.add_boss(tower + Vector2(0, -260))
	var before := first.global_position
	var new_before := newcomer.global_position
	var boss_before := boss.global_position
	var hero_tint := combat.heroes_layer.modulate
	var next_attack := first.next_attack_at
	var walk_phase := first._phase
	combat.advance(0.1)
	_expect(absf(first.global_position.distance_to(before) - 0.5) < 0.001, "comum lento usa 5 px/s")
	var walk_delta := fposmod(first._phase - walk_phase, TAU)
	_expect(absf(walk_delta - PI * 2.5 * 0.1 * 5.0 / 40.0) < 0.001,
		"cadência do balanço acompanha a distância real durante Time Distortion")
	_expect(absf(newcomer.global_position.distance_to(new_before) - 0.5) < 0.001, "novo comum rápido também usa 5 px/s")
	_expect(absf(boss.global_position.distance_to(boss_before) - boss._stats.move_speed * 0.015) < 0.001,
		"chefe usa 15% na locomoção")
	_expect(first.next_attack_at == next_attack and combat.heroes_layer.modulate == hero_tint
		and ground.modulate != ground_before and combat.enemies_layer.modulate != Color.WHITE,
		"relógio de ataque preservado e matiz seletiva")
	combat.journey.paused = true
	combat.advance(2.0)
	_near(combat.time_distortion_remaining, 5.9, "pausa congela duração")
	combat.journey.paused = false
	_pick(combat, Card.TIME_DISTORTION, Vector2.ZERO)
	_near(combat.time_distortion_remaining, 5.9, "reaplicação aguarda o frame do relógio")
	combat.advance(clock.event_delay())
	_near(combat.time_distortion_remaining, 6.0, "reaplicação renova uma única duração")
	var freeze := SoulChoices.active_effect(Card.DIVINE_JUDGMENT)
	first.freeze(2.0, freeze.freeze_movement, freeze.freeze_damage_received, null)
	var fixed := first.global_position
	_pick(combat, Card.ABYSSAL_RIFT, Vector2.ZERO)
	var field := combat.lightweight_enemies.black_holes.back() as PersistentDamageAreas.Area
	field.center = fixed + Vector2(0, 80)
	newcomer.global_position = fixed + Vector2(0, 135)
	new_before = newcomer.global_position
	combat.advance(0.1)
	_expect(first.global_position == fixed, "Freeze mantém precedência com os três efeitos")
	_near(newcomer.global_position.distance_to(new_before), 5.6, "atração a 56 px/s")
	combat.enemy_ai = false
	combat.advance(5.9)
	_expect(combat.time_distortion_remaining == 0.0 and ground.modulate != ground_before
		and combat.visuals.card_effects._sprites.all(
			func(item: SoulCardVisuals.Playback) -> bool: return item.config != clock),
		"expiração inicia fade out sem repetir relógio")
	combat.advance(0.6)
	_expect(combat.time_distortion_remaining == 0.0 and ground.modulate == ground_before
		and combat.enemies_layer.modulate == Color.WHITE, "expiração limpa a modulação")
	combat.enemy_ai = true
	newcomer.global_position = tower + Vector2(295, -130)
	new_before = newcomer.global_position
	combat.advance(0.1)
	_near(newcomer.global_position.distance_to(new_before), 8.5, "velocidade original volta após expiração")
	var footprint := arena.tower.get_footprint()
	var attacker := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0],
		Vector2(footprint.get_center().x, footprint.end.y + 18.0), 1, slow)
	combat.enemy_ai = false
	_pick(combat, Card.TIME_DISTORTION, Vector2.ZERO)
	combat.advance(clock.event_delay())
	combat.enemy_ai = true
	combat.advance(0.1)
	_expect(attacker.next_attack_at == 0.0, "comum ao alcance não inicia ataque durante a distorção")
	combat.advance(5.91)
	combat.advance(0.1)
	_expect(attacker.next_attack_at > 0.0, "comum retoma ataques após a distorção")

	_pick(combat, Card.TIME_DISTORTION, Vector2.ZERO)
	combat.advance(0.1)
	arena.tower.health.take_damage(arena.tower.health.current * 3.0)
	_expect(combat.time_distortion_remaining == 0.0 and ground.modulate == ground_before
		and combat._pending_distortion == null and combat.visuals.card_effects._sprites.is_empty(),
		"fim da run limpa o estado e o filtro")
	arena.free()


func _check_new_support(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var hero := combat.living_heroes()[0]
	var point := hero.global_position
	combat.enable_hero_progression()
	combat.hero_progression.grant(hero, 15.0)
	var base := hero.effective_attack()
	var interval := hero.basic_interval()
	var skill_cd := hero.skill_cooldown()
	hero.set_status(&"blessing", SkillStatus.new(30.0, 0, 0.15))
	hero.set_status(&"anthem", SkillStatus.new(30.0, 0, 0.25))
	_pick(combat, Card.BATTLE_FURY, point)
	_near(hero.effective_attack(), hero.loadout.attack_damage * 1.55, "nível, Battle Fury e Blessing somam ATK")
	_near(hero.basic_interval() / hero.attack_rate_multiplier(), interval / 1.45, "Fury e Anthem somam frequência")
	_near(hero.skill_cooldown(), skill_cd, "CDR independente")
	combat.advance(3.0)
	_pick(combat, Card.BATTLE_FURY, point)
	_near(hero.statuses[&"battle_fury"].remaining, 10.0, "recast renova sem empilhar")
	_near(hero.effective_attack(), hero.loadout.attack_damage * 1.55, "recast não soma ATK")
	_pick(combat, Card.GUARDIAN_BLESSING, point)
	hero.health.shield = 1.0
	hero.health.residual_damage_reduction = 0.25
	var hp := hero.health.current
	hero.health.take_damage(3.0)
	_near(hero.health.current, hp - (3.0 - 1.0) * 0.75 * 0.60, "escudo antes de stagger e redução")
	_expect(hero.health.shield == 0.0, "preserva absorção do escudo")
	hero.set_status(&"shield_bash", SkillStatus.new(1.0, 0, 0.50))
	hero.health.residual_damage_reduction = 0.0
	hp = hero.health.current
	hero.health.take_damage(0.5)
	_near(hero.health.current, hp - 0.5 * (1.0 - combat.soul_choices.damage_reduction_cap),
		"Guardian acrescenta 40 pontos e o resolver limita a redução acumulada")
	hero.remove_status(&"shield_bash")
	hero.special_remaining = skill_cd
	hero.movement_recovery_remaining = 0.5
	_pick(combat, Card.ARCANE_RENEWAL, point)
	_expect(hero.special_remaining == 0.0 and hero.skill_charge() == 1.0
		and hero.movement_recovery_remaining == 0.5, "Renovação carrega sem executar ou mudar recovery")
	hero.health.take_damage(1.0)
	hp = hero.health.current
	_pick(combat, Card.SACRED_GROUND, point)
	_near(hero.health.current, hero.health.maximum, "Sacred Ground cura completamente no t=0")
	_expect(combat.skills.persistent_areas.active.is_empty(), "Sacred Ground não deixa área persistente")
	combat.advance(8.0)
	_expect(hero.health.guardian_reduction == 0.0, "expiração da proteção")
	combat.advance(2.0)
	_near(hero.effective_attack(), base + hero.loadout.attack_damage * 0.15, "expiração de Fury restaura Blessing")
	_near(hero.attack_rate_multiplier(), 1.25, "expiração de Fury restaura Anthem")
	arena.free()


func _check_wounded_clusters(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var hero := combat.living_heroes()[0]
	var center := arena.tower.global_position
	hero.global_position = center + Vector2(-245, 90)
	var setup := SoulRecruitment.new().loadout_for(&"knight")
	var ally := combat.add_hero(mastery.effective_hero(setup), center + Vector2(240, -70))
	hero.health.current = hero.health.maximum * 0.75
	ally.health.current = ally.health.maximum * 0.25
	_pick(combat, Card.SACRED_GROUND, Vector2.ZERO)
	_near(ally.health.current, ally.health.maximum, "empate de feridos favorece maior déficit proporcional")
	_near(hero.health.current, hero.health.maximum * 0.75, "Sacred Ground cura apenas dentro da área")
	ally.health.current = ally.health.maximum * 0.5
	_pick(combat, Card.DIVINE_HEALING, Vector2.ZERO)
	var newcomer := combat.add_hero(mastery.effective_hero(setup), center + Vector2(200, 140))
	newcomer.health.current = newcomer.health.maximum * 0.5
	combat.advance(0.5)
	_near(ally.health.current, ally.health.maximum * 0.5, "Divine Healing não pulsa cedo")
	combat.advance(0.5)
	_near(ally.health.current, ally.health.maximum * 0.6, "cura na região distante")
	_near(hero.health.current, hero.health.maximum * 0.85, "cura global na região oposta")
	_near(newcomer.health.current, newcomer.health.maximum * 0.5, "somente heróis vivos na ativação")
	for index in 9:
		combat.advance(1.0)
	_near(newcomer.health.current, newcomer.health.maximum * 0.5, "recruta não entra em pulsos posteriores")
	_expect(not ally.statuses.has(&"divine_healing") and not hero.statuses.has(&"divine_healing"),
		"décimo pulso encerra a cura")
	arena.free()


func _check_passives(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var choices := combat.soul_choices
	combat.enable_hero_progression()
	var melee := combat.living_heroes()[0]
	var ranged := combat.living_heroes()[1]
	var tower := arena.tower
	var base_hp := melee.health.maximum
	var tower_hp := tower.health.maximum
	var tower_damage := tower.effective_attack_damage()
	var tower_interval := tower.attack_interval
	var tower_range := tower.attack_radius
	var ranged_hp := ranged.health.maximum
	var ranged_reach := ranged.effective_reach()
	var reference_attack := melee.effective_attack()
	combat.hero_progression.grant(melee, combat.hero_progression.thresholds[-1])
	for index in 3:
		_pick(combat, Card.WARRIORS_MIGHT, Vector2.ZERO)
	_near(melee.effective_attack(), reference_attack * 1.70, "ATK nível 5 + três stacks")
	melee.health.take_damage(1.5)
	tower.health.take_damage(5.0)
	ranged.set_skill_cdr(0.25)
	ranged.special_remaining = ranged.skill_cooldown() * 0.6
	for card: int in SoulChoices.PASSIVES:
		var cap: int = SoulChoices.PASSIVES[card][1]
		for count in range(choices.stacks.get(card, 0), cap):
			_pick(combat, card, Vector2.ZERO)
		_expect(not choices._queue(combat, card), "stack extra rejeitado")
	var eligible := choices._eligible(combat, 3)
	for card: int in SoulChoices.PASSIVES:
		_expect(not eligible.has(card), "cap exclui do sorteio")
	_near(melee.health.maximum, base_hp * 2.30, "Vitality e Vanguard somam com nível")
	_near(melee.health.maximum - melee.health.current, 1.5, "HP perdido do herói")
	_near(ranged.health.maximum, ranged_hp * 1.50, "Vanguard exclui ranged")
	_near(melee.movement_speed(), melee.loadout.move_speed * 1.5, "Swift Souls soma com nível")
	_near(ranged.effective_reach(), ranged_reach * 1.3, "Extended Reach")
	_near(melee.basic_interval() / melee.attack_rate_multiplier(), melee.loadout.attack_interval * 0.8 / 1.5,
		"Battle Tempo divide sem duplicar redução direta")
	_near(ranged.skill_cdr, 0.40, "Arcane Mastery soma CDR legado")
	_near(ranged.skill_charge(), 0.40, "mantém carga proporcional")
	_near(tower.health.maximum, tower_hp * 1.75, "Fortification")
	_near(tower.health.maximum - tower.health.current, 5.0, "HP perdido da torre")
	_near(tower.effective_attack_damage(), tower_damage * 1.75, "Tower Might mantém frações")
	_near(tower.attack_interval, tower_interval / 1.50, "Rapid Fire")
	_near(tower.attack_radius, tower_range * 1.30, "Watchtower")
	_near(tower.health.passive_reduction, 0.15, "Reinforced Walls")
	_near(melee.health.passive_reduction, 0.15, "Iron Will")
	choices.stacks[Card.ARCANE_MASTERY] = 10 # Entrada sintética para alcançar o clamp combinado.
	ranged.apply_run_passives(choices)
	_near(ranged.skill_cdr, 0.50, "cap de CDR")
	choices.stacks[Card.ARCANE_MASTERY] = 3
	melee.set_status(&"guardian_blessing", SkillStatus.new(8, 0, 0.55))
	var before := melee.health.current
	melee.health.take_damage(1.0)
	_near(melee.health.current, before - 0.40, "cap de redução antes do stagger separado")
	melee.remove_status(&"guardian_blessing")
	melee.set_status(&"anthem", SkillStatus.new(8, 0, 100.0))
	_near(melee.basic_interval() / melee.attack_rate_multiplier(), 0.20, "piso do intervalo efetivo")
	melee.remove_status(&"anthem")

	_pick(combat, Card.CLERIC, Vector2.ZERO)
	var cleric: CombatHero = combat.living_heroes().back()
	_expect(cleric.run_level == 1 and cleric.run_xp == 0.0, "recruta novo começa sem XP")
	_near(cleric.health.maximum, cleric.loadout.max_hp * 1.5, "recruta recebe Vitality")
	cleric.health.take_damage(cleric.health.maximum * 0.80)
	var current := cleric.health.current
	combat.advance(combat.hit_duration)
	_expect(combat.skills.cast(cleric, combat, true), "Cleric inicia cura após recuperar do hit")
	combat.advance(cleric.time_to_action_hit())
	_near(cleric.health.current, minf(cleric.health.maximum,
		current + cleric.health.maximum * cleric.skill.magnitude * 1.4), "Sacred Devotion só na cura de skill")
	var point := tower.global_position + Vector2(160, 100)
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1)
	enemy.take_damage(enemy.current_hp())
	_near(cleric.run_xp, 1.60, "Soul Growth sem truncamento")
	_near(ranged.run_xp, 1.60, "XP integral para os demais")

	var boss := combat.add_boss(point + Vector2(50, 0))
	boss.health.maximum = 500.0
	boss.health.current = 500.0
	var attack := ranged.effective_attack()
	boss.global_position = ranged.global_position + Vector2(70, 0)
	combat.skills.basic_attack(ranged, combat, boss, true)
	var projectile := combat.projectiles_layer.get_child(-1) as CombatProjectile
	projectile.advance(100.0)
	_near(boss.health.current, 500.0 - attack * 1.40 * ranged.basic.damage * 1.45,
		"Marksman básico ranged e Giant Slayer no alvo chefe")
	tower.health.take_damage(tower.health.current * 2.0)
	_expect(choices.stacks.is_empty() and choices.repairs == 0, "encerramento limpa stacks")
	arena.free()


func _check_lab_cards(mastery: MasteryProgress) -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = mastery
	root.add_child(lab)
	var choices := SoulChoices.new(mastery, 704)
	_expect(choices.diagnose(lab.combat, Card.CLERIC) and choices.total_ashes == 0
		and choices.offer.is_empty() and not lab.combat.allows_profile_progress(), "Lab usa executor sem progresso")
	var maximum := lab.arena.tower.health.maximum
	_expect(choices.diagnose(lab.combat, Card.THUNDERSTRIKE),
		"Lab resolve alvo válido sem consumir ofertas")
	_expect(choices.diagnose(lab.combat, Card.FORTIFICATION), "Lab registra passiva")
	lab.combat.advance(0.0)
	_near(lab.arena.tower.health.maximum, maximum * 1.15, "Lab usa a mesma passiva de torre")
	_expect(SoulCardContent.detail_for(Card.FORTIFICATION, choices).contains("1/5")
		and not lab.combat.allows_profile_progress(), "Lab informa aquisições sem progresso")
	lab.free()


# Injeta uma oferta focada para exercitar a resolução específica das cartas.
func _pick(combat: ArenaCombat, card: int, _point: Vector2) -> void:
	var choices := combat.soul_choices
	_expect(choices._eligible(combat, combat.living_heroes().size()).has(card), "carta elegível na fixture")
	choices.offer.assign([card])
	choices.offer_id += 1
	combat.journey.choice_blocked = true
	choices.bar_ashes = choices.threshold
	_expect(choices.select(combat, card, choices.offer_id), "seleção de efeito da fixture")
	combat.advance(0.0)


func _near(actual: float, expected: float, message: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s (%.4f vs %.4f)" % [message, actual, expected])


func _expect(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error("P05: " + message)
