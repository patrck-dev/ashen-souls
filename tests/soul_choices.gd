extends SceneTree

const JOURNEY := preload("res://tools/playtest_p03_1.gd")
const CATALOG := preload("res://data/enemies/species_catalog.tres")
const Card := SoulChoices.Card

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	_check_weights()
	var profile := SoulContractProfile.new()
	if not profile.open("default") or not profile.buy(0) or not profile.prepare(704):
		push_error("P05: perfil descartável")
		quit(1)
		return
	_check_queue_and_terminal(profile)
	_check_effects(profile.mastery)
	_check_eligibility(profile.mastery)
	_check_boss_gate(profile.mastery)
	_check_expanded_catalog(profile.mastery)
	_check_new_areas(profile.mastery)
	_check_new_support(profile.mastery)
	_check_lab_cards(profile.mastery)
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
		_near(weights[index], [10.0, 10.0, 1.875, 22.5, 10.0, 25.0, 28.125, 7.5, 1.875][index],
			"peso contextual por carta")
	cards = [Card.RARE, Card.EPIC]
	weights = SoulChoices.weights_for(cards, 4, 0, 0.0, 1.0)
	_near(weights[0], 30.0, "Depth V renormaliza T2")
	_near(weights[1], 30.0, "Depth V renormaliza T3")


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
		_expect(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2]
			and offer[0] != offer[2] and choices.threshold == (index + 1) * 10, "fila 10/20/30 e IDs distintos")
		combat.advance(10.0)
		_expect(combat.elapsed_seconds == combat_time and combat.journey.horde_seconds == horde_time,
			"fila congela ambos os relógios")
		var pick: int = offer[0]
		_expect(choices.select(combat, pick, id), "confirma única")
		if choices.aiming != -1:
			_expect(not choices.confirm_target(combat, Vector2.INF), "mira inválida não consome")
			var rng_state := choices._rng.state
			choices.cancel_target()
			_expect(choices.offer == offer and choices._rng.state == rng_state, "cancelar mantém IDs e RNG")
			_expect(choices.select(combat, pick, id) and choices.confirm_target(combat, point), "mira válida")
			_expect(not choices.confirm_target(combat, point), "clique duplicado da mira")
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
	_pick(combat, Card.METEOR, point)
	_near(a.current_hp(), 45.0, "Meteor impacto único")
	_near(b.current_hp(), 45.0, "Meteor em todo raio")
	_pick(combat, Card.INFERNO, point)
	_near(a.current_hp(), 45.0, "Inferno sem impacto no t=0")
	combat.advance(0.75)
	_near(a.current_hp(), 45.0, "sem pulso precoce")
	# Um novo limiar pausa também a área, o deslocamento da coleta e o cooldown de drag.
	choices.absorb(choices.threshold)
	combat.reposition_remaining = 2.0
	combat.crystals.drop_at(point, 1, 999)
	var status := SkillStatus.new(8.0, hero.spawn_id)
	hero.set_status(&"test_pause", status)
	combat.advance(0.0)
	var projectile := combat._fire_projectile(hero, hero.global_position, a, 100.0, 1.0)
	var departure := projectile.global_position
	var starting_total := choices.total_ashes
	combat.advance(10.0)
	_expect(a.current_hp() == 45.0 and projectile.global_position == departure
		and combat.crystals.active_count() == 1 and choices.total_ashes == starting_total
		and status.remaining == 8.0 and combat.reposition_remaining == 2.0
		and combat.try_reposition(hero, point) == ArenaCombat.Drop.INACTIVE, "pausa integral")
	projectile.cancel()
	_pick(combat, Card.TOWER_RESTORATION, point)
	combat.advance(0.25)
	_near(a.current_hp(), 43.0, "primeiro pulso em t=1")
	combat.advance(5.0)
	_near(a.current_hp(), 33.0, "seis pulsos com borda final")
	_near(b.current_hp(), 45.0, "fora do raio do Inferno")

	hero.health.take_damage(hero.health.maximum * 0.8)
	_pick(combat, Card.DIVINE_HEALING, hero.global_position)
	_near(hero.health.current, hero.health.maximum * 0.8, "cura instantânea de 60%")
	var tower := arena.tower.health
	tower.take_damage(tower.maximum * 0.7)
	_pick(combat, Card.TOWER_RESTORATION, point)
	_near(tower.current, tower.maximum * 0.55, "restauração de 25%")
	_pick(combat, Card.SACRED_REPAIRS, point)
	combat.advance(2.0)
	_near(tower.current, tower.maximum * 0.56, "0,5% por segundo com um acúmulo")
	_pick(combat, Card.SACRED_REPAIRS, point)
	combat.advance(2.0)
	_near(tower.current, tower.maximum * 0.58, "1% por segundo com dois acúmulos")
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
	_expect(eligible.size() == 47 and SoulChoices.Card.size() == 51, "47 cartas na fixture sem diretor")
	for id: int in SoulChoices.Card.values():
		if SoulChoices.EVENT_CARDS.has(id):
			continue
		_expect(eligible.count(id) == 1 and not SoulChoiceOverlay.title_for(id).is_empty(), "ID único e apresentável")
	var recruits: Array[int] = [Card.KNIGHT, Card.ARCHER, Card.BARD, Card.ALCHEMIST]
	var weights := SoulChoices.weights_for(recruits, 0, 3, 0.8, 0.8)
	_near(weights[0], 3.75, "T1 dividido entre as classes existentes")
	_near(weights[1], 3.75, "mesmo peso dentro do T1")
	_near(weights[2], 2.0, "peso T2")
	_near(weights[3], 0.5, "peso T3")
	weights = SoulChoices.weights_for([Card.BARD, Card.ALCHEMIST], 0, 3, 0.8, 0.8)
	_near(weights[0], 8.0, "tiers indisponíveis saem do denominador")
	_near(weights[1], 2.0, "T3 renormalizado")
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
	var point := arena.tower.global_position + Vector2(180, 125)
	var stats := EnemyStats.new()
	stats.max_hp = 100
	var inside := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point, 1, stats)
	var fringe := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(65, 0), 1, stats)
	var boss := combat.add_boss(point + Vector2(0, -60))
	_pick(combat, Card.THUNDERSTRIKE, point)
	_near(inside.current_hp(), 88.0, "Thunderstrike causa 12 dentro dos 40 px")
	_near(fringe.current_hp(), 100.0, "Thunderstrike fora da área")
	var before := boss.health.current
	_pick(combat, Card.DIVINE_JUDGMENT, point)
	_near(inside.current_hp(), 82.0, "Judgment causa 6 a comum")
	_near(fringe.current_hp(), 94.0, "Judgment usa alcance de 70 px")
	_near(boss.health.current, before - 12.0, "Judgment causa 12 ao chefe")
	boss.global_position = point + Vector2(-180, 0)
	_pick(combat, Card.ARROW_RAIN, point)
	_pick(combat, Card.ABYSSAL_RIFT, point)
	_near(inside.current_hp(), 82.0, "áreas sem impacto no t=0")
	# Mais de oito alvos, sem retirar os inimigos já dentro.
	var extras: Array[CombatTarget] = []
	for index in 9:
		var offset := Vector2.from_angle(index * TAU / 9.0) * 44.0
		var extra := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + offset, 1, stats)
		if extra != null:
			extras.append(extra)
	_expect(extras.size() == 9, "nove alvos de teste sem sobreposição física")
	combat.advance(1.0)
	for extra in extras:
		_near(extra.current_hp(), 95.5, "sobreposição independente sem cap oito")
	fringe.global_position += Vector2(100, 0)
	combat.advance(2.0)
	_near(inside.current_hp(), 68.5, "três pulsos de chuva e fenda")
	_near(fringe.current_hp(), 89.5, "saída da área deixa de receber pulsos")
	combat.advance(5.0)
	_near(inside.current_hp(), 61.0, "oito pulsos de 1,5 da fenda")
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
	hero.special_remaining = skill_cd
	hero.movement_recovery_remaining = 0.5
	_pick(combat, Card.ARCANE_RENEWAL, point)
	_expect(hero.special_remaining == 0.0 and hero.skill_charge() == 1.0
		and hero.movement_recovery_remaining == 0.5, "Renovação carrega sem executar ou mudar recovery")
	hero.health.take_damage(1.0)
	hp = hero.health.current
	_pick(combat, Card.SACRED_GROUND, point)
	_near(hero.health.current, hp, "Sacred Ground não cura no t=0")
	combat.advance(1.0)
	_near(hero.health.current, minf(hero.health.maximum, hp + hero.health.maximum * 0.1), "primeiro pulso de cura")
	hero.global_position += Vector2(200, 0)
	hp = hero.health.current
	combat.advance(6.0)
	_near(hero.health.current, hp, "alvo que saiu não é curado")
	hero.global_position = point
	combat.advance(1.0)
	_near(hero.health.current, minf(hero.health.maximum, hp + hero.health.maximum * 0.1), "último pulso reavalia entrada")
	_expect(combat.skills.persistent_areas.active.is_empty() and hero.health.guardian_reduction == 0.0,
		"fim da área e expiração da proteção")
	combat.advance(2.0)
	_near(hero.effective_attack(), base + hero.loadout.attack_damage * 0.15, "expiração de Fury restaura Blessing")
	_near(hero.attack_rate_multiplier(), 1.25, "expiração de Fury restaura Anthem")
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
	combat.hero_progression.grant(melee, 120.0)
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
			_expect(choices._apply(combat, card, Vector2.ZERO), "stack válido")
		_expect(not choices._apply(combat, card, Vector2.ZERO), "stack extra rejeitado")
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
	combat.skills.special(cleric, cleric.skill, combat)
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
	combat.skills.attack(ranged, boss, ranged.basic, combat)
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
	lab._diagnostic_cards.select(Card.THUNDERSTRIKE)
	lab._start_diagnostic_card()
	_expect(lab._diagnostic_card == Card.THUNDERSTRIKE, "Lab prepara mira")
	lab._use_diagnostic_card(lab.arena.tower.global_position)
	_expect(lab._diagnostic_card == -1, "Lab resolve mira sem consumir ofertas")
	lab._diagnostic_cards.select(Card.FORTIFICATION)
	var maximum := lab.arena.tower.health.maximum
	lab._start_diagnostic_card()
	_near(lab.arena.tower.health.maximum, maximum * 1.15, "Lab usa a mesma passiva de torre")
	_expect(lab._diagnostic_card_detail.text.contains("1/5")
		and not lab.combat.allows_profile_progress(), "Lab informa aquisições sem progresso")
	lab.free()


# Injeta uma oferta focada para exercitar a resolução específica das cartas.
func _pick(combat: ArenaCombat, card: int, point: Vector2) -> void:
	var choices := combat.soul_choices
	_expect(choices._eligible(combat, combat.living_heroes().size()).has(card), "carta elegível na fixture")
	choices.offer.assign([card])
	choices.offer_id += 1
	combat.journey.choice_blocked = true
	choices.bar_ashes = choices.threshold
	_expect(choices.select(combat, card, choices.offer_id), "seleção de efeito da fixture")
	if choices.aiming != -1:
		_expect(choices.confirm_target(combat, point), "lançamento de efeito da fixture")


func _near(actual: float, expected: float, message: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s (%.4f vs %.4f)" % [message, actual, expected])


func _expect(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error("P05: " + message)
