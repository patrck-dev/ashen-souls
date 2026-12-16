extends "res://tests/boss_chests.gd"

const Ending := CombatJourney.Ending
const DemonLord := preload("res://scripts/combat/demon_lord_spec.gd")


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not (SoulContractProfile.has_isolated_root() and profile.open("test", _store_profile)
		and profile.buy(0) and profile.prepare(704)):
		_expect(false, "disposable prepared profile")
		quit(1)
		return
	_check_victory(profile)
	_check_defeat(profile.mastery, false, false)
	_check_defeat(profile.mastery, false, true)
	_check_defeat(profile.mastery, true, true)
	if not _failed:
		print("GODOT_DEMON_LORD_TERMINAL_OK")
	quit(1 if _failed else 0)


func _final_encounter(combat: ArenaCombat) -> CombatBoss:
	_enable_chests(combat)
	combat.journey.use_demon_lord = true
	combat.journey.depth_index = 4
	combat.advance(239.9)
	_expect(combat.journey.state == State.HORDE and combat._bosses.is_empty(), "full 240 s of hordes")
	combat.advance(0.1)
	_expect(combat.journey.state == State.BOSS and combat._bosses.is_empty(), "arrival warning before spawn")
	var ordinary_count := combat.lightweight_enemies.count()
	combat.advance(combat.journey.boss_arrival_seconds)
	combat.advance(1.0)
	_expect(combat._bosses.size() == 1 and combat.lightweight_enemies.count() == ordinary_count,
		"one final boss, ordinary emission halted and survivors retained")
	if combat._bosses.size() != 1:
		return null
	var boss := combat._bosses[0]
	_expect(boss.species.id == DemonLord.ID and boss.spawn_id == combat.journey.boss_id,
		"Depth V uses official Demon Lord species")
	return boss


func _check_victory(profile: SoulContractProfile) -> void:
	var arena := _make_arena(profile.mastery, profile)
	var combat := arena.combat
	combat.capture_isolated_bestiary = true
	profile.bind_relic_chests(combat)
	var boss := _final_encounter(combat)
	if boss == null:
		arena.free()
		return
	var choices := combat.soul_choices
	var journey := combat.journey
	var hero := combat.living_heroes()[0]
	var gold_before := profile.shop.coins
	var ashes_before := profile.ashes
	var souls_before := profile.hero_souls
	var cycle := profile.cycle
	var results: Array[RunResult] = []
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0],
		arena.tower.global_position + Vector2(180, 120), 1, null, combat._next_spawn_id)
	enemy.take_damage(enemy.current_hp())
	var xp := hero.run_xp
	choices.bar_ashes = choices.threshold
	boss.health.take_damage(boss.health.current)
	_expect(journey.state == State.BOSS and journey.boss_fallen and hero.run_xp == xp + 10.0,
		"unique logical kill and XP precede terminal decision")
	_expect(not choices.offer_if_ready(combat) and choices.offer.is_empty(), "no new card after final kill")
	combat.advance(0.0)
	combat.advance(15.0)
	journey.confirm_reward()
	_expect(journey.ending == Ending.VICTORY and journey.state == State.ENDED and journey.depth_index == 4
		and results.size() == 1 and combat.progress.outcome == RunProgress.Outcome.VICTORY and not combat.running,
		"victory ends the arena once")
	_expect(choices.total_ashes == 21 and choices.total_hero_souls == 25 and choices.closed
		and choices.offer.is_empty() and choices.bar_ashes == 0.0 and choices.queued_count() == 0
		and choices.pending_recruit_count() == 0 and choices.chest_relic.is_empty()
		and not choices.claim_boss_chest(combat) and combat.living_heroes().size() == 1,
		"terminal reward and unabsorbed drop only")
	var kills := combat.progress.species_kill_snapshot()
	_expect(kills.get(DemonLord.ID, 0) == 1, "eligible Bestiary kill once")
	_block_save = true
	_expect(not profile.finish(cycle, journey, choices, combat.hero_progression, kills)
		and profile.cycle == cycle and profile.ashes == ashes_before and profile.hero_souls == souls_before
		and profile.shop.coins == gold_before, "failed save rolls back profile")
	_block_save = false
	_expect(profile.finish(cycle, journey, choices, combat.hero_progression, kills)
		and not profile.finish(cycle, journey, choices, combat.hero_progression, kills),
		"retry commits once")
	var reloaded := SoulContractProfile.new()
	_expect(reloaded.open("test") and reloaded.cycle == cycle + 1 and reloaded.ashes == ashes_before + 21
		and reloaded.hero_souls == souls_before + 25 and reloaded.relic_collection().is_empty()
		and reloaded.shop.reservation_count() == 0 and reloaded.bestiary.totals.get("demon_lord", 0) == 1,
		"reload retains victory credit without relic or contract")
	arena.free()


func _check_defeat(mastery: MasteryProgress, boss_first: bool, simultaneous: bool) -> void:
	var arena := _make_arena(mastery)
	var combat := arena.combat
	var boss := _final_encounter(combat)
	if boss != null:
		if simultaneous and boss_first:
			boss.health.take_damage(boss.health.current)
		arena.tower.health.take_damage(arena.tower.health.current)
		if simultaneous and not boss_first:
			boss.health.take_damage(boss.health.current)
		combat.advance(0.0)
		var choices := combat.soul_choices
		_expect(combat.journey.ending == Ending.DEFEAT and combat.progress.outcome == RunProgress.Outcome.DEFEAT
			and choices.total_ashes == 0 and choices.total_hero_souls == 0 and choices.closed
			and choices.offer.is_empty(), "tower defeat wins both lethal orderings and denies victory credit")
	arena.free()
