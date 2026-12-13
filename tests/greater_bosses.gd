extends SceneTree

const SLICE := preload("res://tools/playtest_p03_1.gd")
const Phase := BossSpecial.Phase
const Shape := LesserBossSpec.Shape
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_zyrax()
	_dolmorr()
	_nethrion()
	_blocked_prison()
	_journey()
	_lab()
	if not _failed:
		print("GODOT_GREATER_BOSSES_OK")
	quit(1 if _failed else 0)


func _arena() -> AshenArena:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena, 3)
	journey.use_lesser_bosses = true
	root.add_child(arena)
	var combat := arena.combat
	combat.soul_choices = SoulChoices.new(MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG), 704)
	combat.enable_hero_progression()
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	var heroes := combat.living_heroes()
	for index in heroes.size():
		heroes[index].global_position = Vector2(560 + 30 * index, 330)
		heroes[index].health.maximum = 80.0
		heroes[index].health.current = 80.0
	return arena


func _boss(arena: AshenArena, index: int) -> CombatBoss:
	var combat := arena.combat
	var boss := combat.add_boss(Vector2(500, 330), GreaterBossSpec.make(index, combat.boss_config))
	_check(boss.species.id == GreaterBossSpec.IDS[index] and boss.health.maximum == [50, 64, 76][index]
		and boss._stats.attack_damage == [2.2, 2.6, 2.8][index] and boss._stats.attack_reach == 48.0
		and boss._stats.attack_interval == [1.4, 1.7, 1.55][index]
		and boss._stats.move_speed == [48.0, 30.0, 34.0][index], "fichas fixas")
	return boss


func _zyrax() -> void:
	var arena := _arena()
	var combat := arena.combat
	var heroes := combat.living_heroes()
	var boss := _boss(arena, 0)
	var spell := boss.special
	spell.advance(boss, 9, heroes)
	_check(spell.phase == Phase.WARNING and spell.spec.shape == Shape.CLEAVE
		and spell.length == 130.0 and spell.spec.width == 36.0, "Sting 130 × 36")
	heroes[2].global_position.y += 40
	spell.advance(boss, 1.5, heroes)
	_check(heroes[0].health.current == 77.0 and heroes[1].health.current == 77.0
		and heroes[2].health.current == 80.0 and boss.global_position == Vector2(500, 330),
		"Sting tem impacto único, geometria e origem fixa")
	spell.advance(boss, 0.75, heroes)
	_near(spell.cooldowns[0], 9, "Sting rearma ao fim da recuperação")
	_near(spell.cooldowns[1], 2.75, "Pool contou durante outro cast")
	spell.advance(boss, 2.75, heroes)
	var point := spell.centers[0]
	_check(spell.spec.shape == Shape.POOL and point == heroes[0].global_position, "Pool fixa o alvo mais próximo")
	spell.advance(boss, 1.8, heroes)
	_check(heroes[0].health.current == 77.0 and spell.pool_remaining == 5.0, "Pool sem hit em t=0")
	combat.enemy_ai = true
	combat.journey.paused = true
	combat.advance(3.0)
	_check(spell.pool_remaining == 5.0 and heroes[0].health.current == 77.0, "pausa congela área e relógios")
	combat.journey.paused = false
	spell.advance(boss, 1, heroes)
	_check(heroes[0].health.current == 76.0, "primeiro pulso")
	heroes[0].global_position += Vector2(0, 100)
	spell.advance(boss, 4, heroes)
	_check(heroes[0].health.current == 76.0 and heroes[1].health.current == 72.0
		and spell.pool_remaining == 0.0, "cinco pulsos e alvos reavaliados")
	if spell.phase != Phase.COOLDOWN:
		spell.advance(boss, 2.25, heroes)
	spell.cooldowns[0] = 99.0
	spell.cooldowns[1] = 0.0
	spell.advance(boss, 4.0, heroes)
	_check(spell.pool_remaining > 0.0, "segunda área ativa para teste de limpeza")
	var hp := heroes[1].health.current
	boss.health.take_damage(boss.health.current)
	spell.advance(boss, 5, heroes)
	_check(spell.pool_remaining == 0.0 and heroes[1].health.current == hp and heroes[1].run_xp == 10.0,
		"morte cancela área e concede XP única")
	arena.free()


func _dolmorr() -> void:
	var arena := _arena()
	var heroes := arena.combat.living_heroes()
	var boss := _boss(arena, 1)
	var spell := boss.special
	spell.advance(boss, 10, heroes)
	_check(spell.centers == PackedVector2Array([boss.global_position]) and spell.spec.radius == 90.0,
		"Funeral Bell centrado no chefe")
	spell.advance(boss, 2, heroes)
	_check(heroes[0].health.current == 77.5 and heroes[1].health.current == 77.5
		and heroes[2].health.current == 80, "Funeral Bell dentro/fora")
	spell.advance(boss, 0.75, heroes)
	spell.cooldowns[1] = -1.0
	spell.advance(boss, 1.9, heroes)
	_check(spell.phase == Phase.COOLDOWN, "intervalo mínimo entre especiais")
	spell.advance(boss, 0.1, heroes)
	_check(spell.spec.shape == Shape.ROOTS and spell.centers.size() == 3, "Final Toll marca três posições")
	heroes[0].global_position += Vector2(0, 100)
	spell.advance(boss, 2.2, heroes)
	_check(heroes[0].health.current == 77.5 and heroes[1].health.current == 74.5
		and heroes[2].health.current == 77.0, "Final Toll sem duplicar interseção")
	arena.free()


func _nethrion() -> void:
	var arena := _arena()
	var combat := arena.combat
	var heroes := combat.living_heroes()
	heroes[2].global_position.x += 10
	var boss := _boss(arena, 2)
	var spell := boss.special
	spell.advance(boss, 10, heroes)
	_check(spell.spec.shape == Shape.CLUSTER_CIRCLE and spell.centers[0] == heroes[1].global_position,
		"Soul Chains maximiza grupo")
	spell.advance(boss, 1.8, heroes)
	for hero in heroes:
		_check(hero.health.current == 77.5, "Soul Chains acerta grupo uma vez")
	spell.advance(boss, 0.75, heroes)
	for cycle in 2:
		spell.cooldowns[0] = 99.0
		spell.cooldowns[1] = 0.0
		spell.advance(boss, 2.0, heroes)
		_check(spell.spec.shape == Shape.REINFORCEMENTS and spell.centers.size() == 2,
			"Prison anuncia duas posições")
		for point in spell.centers:
			var distance := boss.global_position.distance_to(point)
			_check(distance >= 47.99 and distance <= 96.01, "marcadores no anel")
		spell.advance(boss, 2.0, heroes)
		var enemies := combat.lightweight_enemies.live_targets().duplicate()
		_check(enemies.size() == 2 and enemies[0].species.id == &"skeleton_warrior"
			and enemies[1].species.id == &"skeleton_crawler", "Prison usa comuns canônicos E11")
		for enemy in enemies:
			enemy.take_damage(enemy.current_hp())
			enemy.take_damage(1000.0)
		spell.advance(boss, 0.75, heroes)
	combat.crystals.settle()
	_check(spell.summon_resolutions == 2 and spell.spawned_reinforcements == 4
		and not spell._available(1) and combat.soul_choices.total_ashes == 4 and heroes[0].run_xp == 4,
		"limite acumulado e 4 XP/4 Cinzas sem duplicação")
	arena.free()


func _blocked_prison() -> void:
	var arena := _arena()
	var combat := arena.combat
	var heroes := combat.living_heroes()
	var boss := _boss(arena, 2)
	var spell := boss.special
	spell.cooldowns[0] = 99.0
	spell.cooldowns[1] = 0.0
	spell.advance(boss, 0.0, heroes)
	heroes[0].global_position = spell.centers[0]
	combat.journey.current_depth().common_capacity = 0
	spell.advance(boss, 2.0, heroes)
	_check(spell.summon_resolutions == 1 and spell.spawned_reinforcements == 0, "cap consome resolução sem dívida")
	combat.journey.current_depth().common_capacity = 20
	spell.advance(boss, 0.75, heroes)
	spell.cooldowns[1] = 0.0
	spell.advance(boss, 2.0, heroes)
	boss.health.take_damage(boss.health.current)
	spell.advance(boss, 2.0, heroes)
	_check(spell.summon_resolutions == 1 and spell.spawned_reinforcements == 0, "morte cancela reforços pendentes")
	arena.free()
	arena = _arena()
	combat = arena.combat
	heroes = combat.living_heroes()
	boss = _boss(arena, 2)
	spell = boss.special
	spell.cooldowns[0] = 99.0
	spell.cooldowns[1] = 0.0
	spell.advance(boss, 0.0, heroes)
	heroes[0].global_position = spell.centers[0]
	spell.advance(boss, 2.0, heroes)
	var spawned := combat.lightweight_enemies.live_targets()
	_check(spawned.size() == 1 and spawned[0].species.id == &"skeleton_crawler",
		"ocupação após aviso descarta apenas o marcador bloqueado")
	arena.free()


func _journey() -> void:
	var arena := _arena()
	var combat := arena.combat
	var journey := combat.journey
	var common := combat.lightweight_enemies.spawn_diagnostic(Vector2(645, 350), null, 1)
	combat.advance(240.0)
	var selected := journey.greater_index
	_check(selected >= 0 and journey.boss_id == 0, "Depth III sorteia e anuncia")
	var bounds := arena.world_bounds
	arena.world_bounds = Rect2()
	combat.advance(2.0)
	_check(journey.greater_index == selected and journey.boss_id == 0
		and combat.lightweight_enemies.count() == 1, "retry fixa seleção e cessa comuns")
	arena.world_bounds = bounds
	combat.advance(0.25)
	if combat._bosses.size() != 1:
		_check(false, "Greater deveria nascer na Depth III")
		arena.free()
		return
	var boss := combat._bosses[0]
	_check(boss.species.id == GreaterBossSpec.IDS[selected], "ID sorteado e spawnados coincidem")
	boss.health.take_damage(boss.health.current)
	combat.advance(0.0)
	_check(journey.state == CombatJourney.State.REWARD and combat.living_heroes()[0].run_xp == 10.0,
		"XP antes da confirmação")
	journey.confirm_reward()
	combat.advance(10.0)
	_check(journey.depth_index == 3 and combat.enemy_targets().has(common)
		and combat.progress.outcome == RunProgress.Outcome.ACTIVE, "transição mantém sobrevivente, sem vitória")
	arena.free()


func _lab() -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	for index in 3:
		lab._spawn_group(Vector2(450, 320), 1, 0, 30, index + 6, true)
		_check(lab.combat._bosses.back().species.id == GreaterBossSpec.IDS[index]
			and not lab.combat.allows_profile_progress(), "Lab seleciona cada Greater sem perfil")
	lab.free()


func _near(actual: float, expected: float, label: String) -> void:
	_check(is_equal_approx(actual, expected), label)


func _check(value: bool, label: String) -> void:
	if not value:
		push_error("P08.2: " + label)
		_failed = true
