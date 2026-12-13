extends "res://tests/greater_bosses.gd"

func _run() -> void:
	_check_aureth()
	_check_thalzerath()
	_check_ritual()
	_check_depth_four()
	_check_supreme_lab()
	if not _failed:
		print("GODOT_SUPREME_BOSSES_OK")
	quit(1 if _failed else 0)


func _supreme(arena: AshenArena, index: int) -> CombatBoss:
	var combat := arena.combat
	var boss := combat.add_boss(Vector2(500, 330), SupremeBossSpec.make(index, combat.boss_config))
	_check(boss.species != null and boss.species.id == SupremeBossSpec.IDS[index] and boss.health.maximum == [90, 110][index]
		and boss._stats.attack_damage == [3.0, 3.2][index] and boss._stats.attack_reach == 48.0
		and boss._stats.attack_interval == [1.30, 1.45][index]
		and boss._stats.move_speed == [45.0, 38.0][index], "atributos Supreme")
	return boss


func _prime(boss: CombatBoss, heroes: Array[CombatHero], index: int) -> void:
	boss.special.cooldowns = PackedFloat64Array([120.0, 120.0, 120.0])
	boss.special.cooldowns[index] = 0.0
	boss.special.advance(boss, 2.0 if boss.special._gap > 0.0 else 0.0, heroes)
	_check(boss.special.phase == Phase.WARNING and boss.special._cast_index == index, "especial separado em aviso")


func _check_aureth() -> void:
	var arena := _arena()
	var heroes := arena.combat.living_heroes()
	var boss := _supreme(arena, 0)
	var spell := boss.special
	_check(spell.cooldowns == PackedFloat64Array([11, 16, 13]), "três relógios completos")
	heroes[2].global_position.y += 50.0
	spell.advance(boss, 11.0, heroes)
	_check(spell.length == 150.0 and spell.spec.width == 90.0 and spell.remaining == 2.0, "Fallen Judgment")
	spell.advance(boss, 2.0, heroes)
	_check(heroes[0].health.current == 76.5 and heroes[1].health.current == 76.5
		and heroes[2].health.current == 80.0 and boss.global_position == Vector2(500, 330), "retângulo e impacto fixo")
	spell.advance(boss, 0.75, heroes)
	_near(spell.cooldowns[0], 11.0, "rearma só o especial usado")
	_near(spell.cooldowns[1], 2.25, "Rupture avançou durante Judgment")
	_near(spell.cooldowns[2], -0.75, "Halo avançou durante Judgment")
	spell.advance(boss, 1.99, heroes)
	_check(spell.phase == Phase.COOLDOWN, "respeita janela mínima")
	spell.advance(boss, 0.01, heroes)
	_check(spell.spec.shape == Shape.ANNULUS and spell.centers[0] == boss.global_position
		and spell.spec.inner_radius == 40.0 and spell.spec.radius == 112.0, "Halo mais antigo e área do anel")
	heroes[0].global_position = boss.global_position + Vector2(39, 0)
	heroes[1].global_position = boss.global_position + Vector2(60, 0)
	heroes[2].global_position = boss.global_position + Vector2(113, 0)
	spell.advance(boss, 2.0, heroes)
	_check(heroes[0].health.current == 76.5 and heroes[1].health.current == 73.5
		and heroes[2].health.current == 80.0, "centro e exterior seguros")
	spell.advance(boss, 0.75, heroes)

	for index in 3:
		heroes[index].global_position = Vector2(560 + 30 * index, 330)
		heroes[index].health.current = 80.0
	_prime(boss, heroes, 1)
	_check(spell.centers.size() == 3 and spell.remaining == 2.2, "três centros anunciados em ordem")
	spell.advance(boss, 2.19, heroes)
	_check(heroes[0].health.current == 80, "sem explosão precoce")
	spell.advance(boss, 0.01, heroes)
	_check(spell.phase == Phase.EXECUTION and spell.centers.size() == 2
		and heroes[0].health.current == 78.0 and heroes[2].health.current == 80.0, "primeira explosão remove a marca")
	arena.combat.enemy_ai = true
	arena.combat.journey.choice_blocked = true
	arena.combat.advance(2.0)
	_check(spell.remaining == 1.5 and spell.centers.size() == 2, "pausa congela sequência")
	arena.combat.journey.choice_blocked = false
	spell.advance(boss, 1.5, heroes)
	_check(spell.centers.size() == 1 and heroes[1].health.current == 76.0, "segunda explosão independente")
	spell.advance(boss, 1.5, heroes)
	_check(spell.phase == Phase.RECOVERY and heroes[1].health.current == 74.0
		and heroes[2].health.current == 76.0, "terceira explosão anterior à recuperação")
	spell.advance(boss, 0.75, heroes)
	heroes[2].global_position = heroes[1].global_position
	_prime(boss, heroes, 1)
	_check(spell.centers.size() == 2, "centros coincidentes não duplicam marca")
	spell.advance(boss, 2.2, heroes)
	var hp := heroes[1].health.current
	boss.health.take_damage(boss.health.current)
	spell.advance(boss, 5.0, heroes)
	_check(heroes[1].health.current == hp and spell.centers.is_empty(), "morte cancela explosões restantes")
	arena.free()


func _check_thalzerath() -> void:
	var arena := _arena()
	var heroes := arena.combat.living_heroes()
	var boss := _supreme(arena, 1)
	var spell := boss.special
	_check(spell.cooldowns == PackedFloat64Array([16, 11, 20]), "três relógios de Thal’Zerath")
	_prime(boss, heroes, 0)
	_check(spell.centers.size() == 2 and spell.spec.radius == 44.0, "Flames anuncia ambos os centros")
	spell.advance(boss, 2.0, heroes)
	_check(heroes[0].health.current == 80.0 and spell.pool_remaining == 6.0, "Flames sem hit em t=0")
	spell.advance(boss, 1.0, heroes)
	_near(heroes[0].health.current, 78.75, "Flames sem hit duplicado na interseção")
	heroes[0].global_position += Vector2(0, 120)
	spell.advance(boss, 5.0, heroes)
	_check(heroes[0].health.current == 78.75 and heroes[1].health.current == 72.5, "seis pulsos reavaliando presença")

	heroes[2]._effective_attack = 100.0
	_prime(boss, heroes, 1)
	var marked := spell.centers[0]
	_check(marked == heroes[2].global_position and spell.spec.radius == 32.0, "Inquisition prioriza ATK")
	heroes[2].global_position += Vector2(80, 0)
	heroes[1].global_position = marked
	var hp := heroes[1].health.current
	var target_hp := heroes[2].health.current
	spell.advance(boss, 2.2, heroes)
	_check(heroes[1].health.current == hp and heroes[2].health.current == target_hp, "escape sem trocar de alvo")
	spell.advance(boss, 0.75, heroes)
	_prime(boss, heroes, 1)
	spell.advance(boss, 2.2, heroes)
	_near(heroes[2].health.current, target_hp - 4.0, "Inquisition acerta alvo dentro")
	spell.advance(boss, 0.75, heroes)
	_prime(boss, heroes, 1)
	heroes[2].health.take_damage(1000.0)
	heroes[1].global_position = spell.centers[0]
	spell.advance(boss, 2.2, heroes)
	_near(heroes[1].health.current, hp, "morte do alvo não transfere Inquisition")
	spell.advance(boss, 0.75, heroes)
	_prime(boss, arena.combat.living_heroes(), 0)
	spell.advance(boss, 2.0, arena.combat.living_heroes())
	_check(spell.pool_remaining == 6.0, "segunda área ativa para testar remoção")
	hp = heroes[1].health.current
	boss.health.take_damage(boss.health.current)
	spell.advance(boss, 6.0, arena.combat.living_heroes())
	_check(spell.pool_remaining == 0.0 and heroes[1].health.current == hp, "morte remove Flames sem pulso tardio")
	arena.free()


func _check_ritual() -> void:
	for blocked in [false, true]:
		var arena := _arena()
		var combat := arena.combat
		var heroes := combat.living_heroes()
		var boss := _supreme(arena, 1)
		var spell := boss.special
		for index in 2:
			_prime(boss, heroes, 2)
			_check(spell.centers.size() == 3 and spell.remaining == 2.5, "Ritual anuncia três pontos")
			for point in spell.centers:
				var distance := point.distance_to(boss.global_position)
				_check(distance >= 47.99 and distance <= 110.01, "Ritual respeita anel")
			if blocked and index == 0:
				heroes[0].global_position = spell.centers[0]
				combat.journey.current_depth().common_capacity = 1
			spell.advance(boss, 2.5, heroes)
			var reinforcements := combat.lightweight_enemies.live_targets().duplicate()
			var expected := 1 if blocked and index == 0 else 3
			_check(reinforcements.size() == expected, "Ritual revalida posições e capacidade")
			if reinforcements.size() == expected:
				_check(reinforcements[0].species.id == (&"undead_hound" if expected == 1 else &"purple_insect_demon")
					and reinforcements.back().species.id == &"undead_hound", "IDs oficiais por posição")
			for enemy in reinforcements:
				enemy.take_damage(enemy.current_hp())
				enemy.take_damage(1000.0)
			spell.advance(boss, 0.75, heroes)
			combat.journey.current_depth().common_capacity = 20
		combat.crystals.settle()
		var total := 4 if blocked else 6
		_check(spell.summon_resolutions == 2 and spell.spawned_reinforcements == total and not spell._available(2)
			and heroes[0].run_xp == total and combat.soul_choices.total_ashes == total, "limite e recompensas normais")
		arena.free()
	var arena := _arena()
	var boss := _supreme(arena, 1)
	var heroes := arena.combat.living_heroes()
	_prime(boss, heroes, 2)
	boss.health.take_damage(boss.health.current)
	boss.special.advance(boss, 4.0, heroes)
	_check(boss.special.summon_resolutions == 0 and arena.combat.lightweight_enemies.count() == 0,
		"morte cancela Ritual antes da resolução")
	arena.free()


func _check_depth_four() -> void:
	var arena := _arena()
	var combat := arena.combat
	var journey := combat.journey
	journey.depth_index = 3
	var survivor := combat.lightweight_enemies.spawn_diagnostic(Vector2(645, 350), null, 1)
	combat.advance(240.0)
	var selected := journey.supreme_index
	var bounds := arena.world_bounds
	arena.world_bounds = Rect2()
	combat.advance(2.0)
	_check(selected >= 0 and journey.supreme_index == selected and journey.boss_id == 0
		and combat.lightweight_enemies.count() == 1, "Depth IV mantém sorteio durante aviso e retry")
	arena.world_bounds = bounds
	combat.advance(0.25)
	if combat._bosses.size() != 1:
		_check(false, "Supreme deveria nascer após retry")
		arena.free()
		return
	var boss := combat._bosses[0]
	_check(boss.species.id == SupremeBossSpec.IDS[selected], "spawn respeita ID sorteado")
	boss.health.take_damage(boss.health.current)
	boss.health.take_damage(1000.0)
	combat.advance(0.0)
	var hero := combat.living_heroes()[0]
	var point := hero.global_position
	var hp := hero.health.current
	_check(journey.state == CombatJourney.State.REWARD and hero.run_xp == 10.0, "XP única antes da confirmação")
	journey.confirm_reward()
	combat.advance(10.0)
	_check(journey.depth_index == 4 and combat.enemy_targets().has(survivor) and hero.health.current == hp
		and hero.global_position == point and combat.progress.outcome == RunProgress.Outcome.ACTIVE,
		"transição preserva arena e não encerra com vitória")
	arena.free()


func _check_supreme_lab() -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	for index in 2:
		lab._spawn_group(Vector2(450, 320), 1, 0, 30, index + 9, true)
		_check(lab.combat._bosses.back().species.id == SupremeBossSpec.IDS[index]
			and not lab.combat.allows_profile_progress(), "Lab com Supreme isolado")
	lab.free()
