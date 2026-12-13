extends "res://tests/soul_choices.gd"

const State := CombatJourney.State
var _block_save := false


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("test", _store_profile) or not profile.buy(0) or not profile.prepare(704):
		_expect(false, "perfil descartável para os baús")
		quit(1)
		return
	_check_chests(profile)
	_check_pending_discard(profile.mastery)
	_check_simultaneous_defeat(profile.mastery)
	_check_provisional_depth(profile.mastery)
	_check_chest_lab(profile.mastery)
	if not _failed:
		print("GODOT_BOSS_CHESTS_OK")
	quit(1 if _failed else 0)


func _store_profile(path: String, document: Dictionary, validate: Callable) -> void:
	if not _block_save:
		ProgressSave.store(path, document, true, validate)


func _make_chest_arena(profile: SoulContractProfile) -> AshenArena:
	var arena := _make_arena(profile.mastery, profile)
	_enable_chests(arena.combat)
	return arena


func _enable_chests(combat: ArenaCombat) -> void:
	combat.journey.use_lesser_bosses = true
	combat.journey.use_boss_chests = true
	combat.journey.seed_boss_selection(704)
	combat.enable_hero_progression()


func _encounter(combat: ArenaCombat) -> CombatBoss:
	combat.advance(240.0)
	combat.advance(2.0)
	_expect(combat._bosses.size() == 1, "um chefe no encontro acelerado")
	return combat._bosses[0] if combat._bosses.size() == 1 else null


func _check_chests(profile: SoulContractProfile) -> void:
	var arena := _make_chest_arena(profile)
	var combat := arena.combat
	var journey := combat.journey
	var choices := combat.soul_choices
	var hero := combat.living_heroes()[0]
	var hero_class := hero.loadout.hero_class.id
	combat.hero_progression.grant(hero, 110.0)
	choices.stacks[Card.VITALITY] = 1
	combat.apply_run_passives(choices)
	var survivor := combat.lightweight_enemies.spawn_diagnostic(Vector2(650, 350), null, 1)
	var starting_snapshot := profile.snapshot()
	var tiers := [1, 1, 2, 3]
	var cumulative_souls := [5, 10, 20, 35]

	for depth in tiers.size():
		var boss := _encounter(combat)
		if boss == null:
			arena.free()
			return
		var xp_receiver := combat.living_heroes().back() as CombatHero
		var old_xp := xp_receiver.run_xp
		boss.health.take_damage(boss.health.current)
		boss.health.take_damage(999.0)
		combat.advance(0.0)
		_expect(journey.state == State.REWARD and choices.chest_tier(journey) == tiers[depth]
			and xp_receiver.run_xp == old_xp + 10.0 and choices.total_ashes == 10 * depth,
			"XP e recompensa fixada antes de Continuar")
		journey.confirm_reward()
		_expect(journey.state == State.REWARD, "gate provisório não pula o baú")
		var setup := choices._chest_recruit
		var draw_state := choices._chest_rng.state
		var count := combat.living_heroes().size()
		hero.health.take_damage(1.0)
		var hp := hero.health.current
		var position := hero.global_position
		var clock := combat.elapsed_seconds
		combat.reposition_remaining = 2.0
		var buff := SkillStatus.new(8.0, hero.spawn_id)
		hero.set_status(&"chest_fixture", buff)
		var bounds := arena.combat_bounds
		if depth == 0:
			# Simula excedente acumulado no tick do chefe, separado do total dos baús.
			choices.bar_ashes = 25
			arena.combat_bounds = Rect2()
		combat.advance(5.0)
		_expect(combat.elapsed_seconds == clock and choices.offer.is_empty(), "baú pausa antes do crédito")
		var reenter := func(_unit: CombatTarget) -> void:
			_expect(not choices.claim_boss_chest(combat), "recrutamento não pode reentrar")
		combat.unit_added.connect(reenter, CONNECT_ONE_SHOT)
		_expect(choices.claim_boss_chest(combat) and not choices.claim_boss_chest(combat)
			and choices.total_ashes == (depth + 1) * 10
			and choices.total_hero_souls == cumulative_souls[depth], "crédito único por baú")
		if depth == 0:
			_expect(choices.pending_recruit_count() == 1 and choices._pending_recruits.has(setup)
				and choices._chest_rng.state == draw_state and choices.bar_ashes == 35
				and combat.living_heroes().size() == count, "bloqueio adia somente o recruta sorteado")
			arena.combat_bounds = bounds
			var eligible := choices._eligible(combat, count)
			_expect(not eligible.has(Card.KNIGHT) and not eligible.has(Card.COMMON)
				and not choices._apply(combat, Card.COMMON, Vector2.ZERO),
				"recruta pendente tem prioridade sobre cartas mesmo com espaço")
		else:
			_check_recruit(combat, setup, count)
		_expect(hero.health.current == hp and hero.global_position == position
			and combat.reposition_remaining == 2.0, "Continuar não cura nem reposiciona")
		_drain_offers(combat, depth == 0)
		_expect(journey.state == State.TRANSITION and journey._remaining == journey.transition_seconds
			and combat.elapsed_seconds == clock and is_equal_approx(buff.remaining, 8.0),
			"ritmo e efeitos congelados até a última escolha")
		if depth == 0:
			arena.combat_bounds = Rect2()
		combat.advance(journey.transition_seconds)
		_expect(journey.depth_index == depth + 1 and combat.enemy_targets().has(survivor)
			and hero.global_position == position,
			"transição mantém arena, entidades e posições")
		if depth == 0:
			_expect(choices.pending_recruit_count() == 1, "avanço ocorre mesmo com posição bloqueada")
			arena.combat_bounds = bounds
			combat.advance(0.5)
			_expect(combat.living_heroes().size() == count, "não busca posição a cada tick")
			combat.advance(0.5)
			_check_recruit(combat, setup, count)
			_expect(choices.pending_recruit_count() == 0 and choices.total_ashes == 10
				and choices.total_hero_souls == 5 and choices._chest_rng.state == draw_state
				and choices._eligible(combat, count + 1).has(Card.COMMON),
				"materialização sem reroll ou crédito extra libera cartas de recrutamento")

	var interrupted := SoulContractProfile.new()
	_expect(not profile.finish(profile.cycle, journey, choices, combat.hero_progression)
		and interrupted.open("test") and interrupted.snapshot() == starting_snapshot,
		"abandonar ou interromper antes do terminal não credita recursos")
	var cycle := profile.cycle
	arena.tower.health.take_damage(arena.tower.health.current)
	_expect(journey.ending == CombatJourney.Ending.DEFEAT and choices.closed and choices.offer.is_empty(),
		"derrota normal fecha a fila")
	_block_save = true
	_expect(not profile.finish(cycle, journey, choices, combat.hero_progression)
		and profile.snapshot() == starting_snapshot, "falha de gravação reverte toda a transação")
	_block_save = false
	_expect(profile.finish(cycle, journey, choices, combat.hero_progression)
		and not profile.finish(cycle, journey, choices, combat.hero_progression), "terminal é idempotente")
	var reopened := SoulContractProfile.new()
	_expect(reopened.open("test") and reopened.ashes == 40 and reopened.hero_souls == 35
		and reopened.cycle == cycle + 1 and reopened.awakened_classes.has(hero_class)
		and reopened.snapshot() == profile.snapshot(), "40 Cinzas, 35 Almas, despertar e ciclo no mesmo save")
	arena.free()


func _check_recruit(combat: ArenaCombat, setup: HeroLoadout, previous_count: int) -> void:
	var recruit := combat.living_heroes().back() as CombatHero
	_expect(combat.living_heroes().size() == previous_count + 1 and recruit.loadout.hero_class == setup.hero_class
		and recruit.run_level == 1 and recruit.run_xp == 0.0
		and recruit.health.maximum > recruit.loadout.max_hp, "recruta fixo do tier, nível 1, XP 0 e Vitality")


func _check_pending_discard(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	_enable_chests(combat)
	var boss := _encounter(combat)
	if boss != null:
		boss.health.take_damage(boss.health.current)
		combat.advance(0.0)
		arena.combat_bounds = Rect2()
		var choices := combat.soul_choices
		_expect(choices.claim_boss_chest(combat) and choices.pending_recruit_count() == 1,
			"baú confirma com posição bloqueada")
		arena.tower.health.take_damage(arena.tower.health.current)
		_expect(choices.closed and choices.pending_recruit_count() == 0
			and choices.total_ashes == 10 and choices.total_hero_souls == 5,
			"terminal descarta pendência sem compensação e preserva o crédito já confirmado")
	arena.free()


func _drain_offers(combat: ArenaCombat, first_chest: bool) -> void:
	var choices := combat.soul_choices
	var journey := combat.journey
	var point := combat.arena.tower.global_position
	var remaining_choices := 0
	while not choices.offer.is_empty() and remaining_choices < 3:
		_expect(journey.state == State.REWARD_CHOICES and not journey.active(), "cartas antes da transição")
		if first_chest and remaining_choices == 0 and not choices.offer.has(Card.METEOR):
			choices.offer[0] = Card.METEOR
		var pick: int = choices.offer[0]
		if first_chest and remaining_choices == 0:
			pick = Card.METEOR
		var id := choices.offer_id
		var offer := choices.offer.duplicate()
		var clock := journey.combat_seconds
		var horde_clock := journey.horde_seconds
		_expect(choices.select(combat, pick, id), "seleção da fila")
		if choices.aiming >= 0:
			combat.advance(5.0)
			choices.cancel_target()
			_expect(choices.offer == offer and choices.offer_id == id and journey.combat_seconds == clock
				and journey.horde_seconds == horde_clock, "mira congela relógios e cancelamento mantém oferta")
			_expect(choices.select(combat, pick, id) and choices.confirm_target(combat, point),
				"mira válida encerra escolha")
		_expect(not choices.select(combat, pick, id), "oferta antiga não reentra")
		remaining_choices += 1
	if first_chest:
		_expect(remaining_choices == 2 and choices.bar_ashes == 5 and choices.threshold == 30,
			"duas escolhas e excedente antes da transição")


func _check_simultaneous_defeat(mastery: MasteryProgress) -> void:
	for boss_first in [true, false]:
		var arena := _make_arena(mastery)
		var combat := arena.combat
		_enable_chests(combat)
		var boss := _encounter(combat)
		if boss != null:
			if boss_first:
				boss.health.take_damage(boss.health.current)
			arena.tower.health.take_damage(arena.tower.health.current)
			if not boss_first:
				boss.health.take_damage(boss.health.current)
			combat.advance(0.0)
			var choices := combat.soul_choices
			_expect(combat.journey.ending == CombatJourney.Ending.DEFEAT
				and not choices.claim_boss_chest(combat) and choices.total_hero_souls == 0
				and choices.total_ashes == 0 and choices.offer.is_empty(), "torre derrotada tem precedência")
		arena.free()


func _check_provisional_depth(mastery: MasteryProgress) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	_enable_chests(combat)
	combat.journey.depth_index = 4
	var boss := _encounter(combat)
	if boss != null:
		boss.health.take_damage(boss.health.current)
		combat.advance(0.0)
		var choices := combat.soul_choices
		_expect(combat.journey.state == State.REWARD and not choices.claim_boss_chest(combat),
			"chefe provisório da V não concede baú")
		combat.journey.confirm_reward()
		combat.advance(combat.journey.transition_seconds)
		_expect(combat.journey.ending == CombatJourney.Ending.SLICE_COMPLETE and choices.closed
			and choices.total_hero_souls == 0 and combat.progress.outcome == RunProgress.Outcome.ACTIVE,
			"Depth V encerra diagnóstico sem vitória")
	arena.free()


func _check_chest_lab(mastery: MasteryProgress) -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = mastery
	root.add_child(lab)
	lab._spawn_group(Vector2(450, 320), 1, 0, 30, 9, true)
	var boss := lab.combat._bosses.back() as CombatBoss
	boss.health.take_damage(boss.health.current)
	var choices := SoulChoices.new(mastery, 704)
	_expect(not choices.claim_boss_chest(lab.combat) and lab.combat.soul_choices == null
		and not lab.combat.allows_profile_progress(), "Hero Lab isolado de baús e créditos")
	lab.free()
