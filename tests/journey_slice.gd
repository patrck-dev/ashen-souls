extends SceneTree

const SLICE := preload("res://tools/playtest_p03_1.gd")

var _failed := false


func _initialize() -> void:
	_check_slice.call_deferred()


func _check_slice() -> void:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena)
	for depth in journey.depths:
		depth.initial_interval = 4.0
		depth.final_interval = 4.0
	root.add_child(arena)
	var combat := arena.combat
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.tower_attack = false
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	combat.advance(10.0)
	_expect(journey.combat_seconds == 0.0 and not combat.allows_profile_progress(), "preparação e isolamento")
	journey.begin()
	combat.advance(3.0)
	journey.paused = true
	combat.advance(400.0)
	_expect(journey.horde_seconds == 3.0 and combat.enemy_targets().is_empty(), "pausa congela fase e emissão")
	journey.paused = false
	combat.advance(1.0)
	_expect(combat.lightweight_enemies.count() == 1, "primeira emissão respeita o orçamento")
	if _failed:
		quit(1)
		return
	var survivor := combat.lightweight_enemies.live_targets()[0]
	var fixed_stats := survivor.stats
	for second in range(4, 240):
		combat.advance(1.0)
		if second < 239:
			_expect(journey.state == CombatJourney.State.HORDE, "240 segundos contínuos")
	_expect(journey.horde_seconds == 240.0 and journey.state == CombatJourney.State.BOSS,
		"chefe após 240 segundos ativos")
	_expect(journey.boss_id > 0 and combat.lightweight_enemies.count() <= journey.current_depth().common_capacity,
		"chefe presente e cap respeitado")
	var boss_id := journey.boss_id
	var commons := combat.lightweight_enemies.count()
	combat.advance(20.0)
	_expect(journey.horde_seconds == 240.0 and journey.combat_seconds == 260.0, "relógios separados no chefe")
	_expect(combat.lightweight_enemies.count() == commons and combat._bosses.size() == 1
		and journey.boss_id == boss_id, "chefe único e sem emissão ordinária")
	if _failed:
		quit(1)
		return

	var hero: CombatHero = combat.heroes_layer.get_child(0)
	var hero_pos := hero.global_position
	var common_pos := survivor.global_position
	hero.health.take_damage(1.0)
	arena.tower.health.take_damage(2.0)
	hero.health.shield = 2.0
	var shield_status := SkillStatus.new(20.0, hero.spawn_id)
	hero.set_status(&"shield", shield_status)
	var tower_hp := arena.tower.health.current
	var hero_hp := hero.health.current
	var boss := combat._bosses[0]
	boss.health.take_damage(boss.health.current)
	combat.advance(1.0)
	_expect(journey.state == CombatJourney.State.REWARD and combat.progress.outcome == RunProgress.Outcome.ACTIVE,
		"chefe intermediário abre confirmação, sem vitória")
	combat.advance(50.0)
	_expect(journey.combat_seconds == 260.0 and combat.progress.collected_crystals == 0,
		"confirmação pausa relógio e não concede recursos")
	journey.confirm_reward()
	combat.advance(5.0)
	journey.confirm_reward()
	journey.paused = true
	combat.advance(50.0)
	journey.paused = false
	_expect(journey.state == CombatJourney.State.TRANSITION and journey.combat_seconds == 265.0,
		"transição pausa e confirmação é idempotente")
	combat.advance(5.0)
	_expect(journey.depth_index == 1 and journey.state == CombatJourney.State.HORDE
		and journey.horde_seconds == 0.0 and journey.combat_seconds == 270.0, "entrada na Depth II")
	_expect(arena.tower.health.current == tower_hp and hero.health.current == hero_hp
		and hero.health.shield == 2.0 and hero.statuses.get(&"shield") == shield_status
		and shield_status.remaining == 10.0 and hero.global_position == hero_pos
		and survivor.global_position == common_pos and survivor.stats == fixed_stats
		and survivor in combat.enemy_targets(), "preserva entidades, posições, ficha, escudo e HP")
	combat.advance(3.0)
	_expect(combat.lightweight_enemies.count() == commons, "sem dívida na nova fase")
	combat.clear_enemies()
	combat.advance(1.0)
	_expect(combat.lightweight_enemies.count() == 1, "Depth II volta a emitir")
	if combat.lightweight_enemies.count() > 0:
		var spawned := combat.lightweight_enemies.live_targets()[0]
		_expect(spawned.stats == spawned.species.catalog_stats
			and spawned.spawn_level == spawned.species.catalog_level, "atributos fixos entre Depths")

	_check_defeat_precedence(combat, journey)
	_check_five_depths()
	_check_boss_retry()
	if not _failed:
		print("GODOT_JOURNEY_SLICE_OK")
	quit(1 if _failed else 0)


func _check_defeat_precedence(combat: ArenaCombat, journey: CombatJourney) -> void:
	# Mesmo passo lógico: a morte do chefe já foi notificada, sem confirmação de recompensa.
	journey.state = CombatJourney.State.BOSS
	var final_boss := combat.add_boss(Vector2(200, 200))
	journey.boss_id = final_boss.spawn_id
	final_boss.health.take_damage(final_boss.health.current)
	var health := combat.arena.tower.health
	health.take_damage(health.current)
	combat.advance(1.0)
	journey.confirm_reward()
	_expect(journey.state == CombatJourney.State.ENDED and journey.ending == CombatJourney.Ending.DEFEAT
		and journey.depth_index == 1 and combat.progress.outcome == RunProgress.Outcome.DEFEAT, "derrota tem precedência")


func _check_five_depths() -> void:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena)
	root.add_child(arena)
	var combat := arena.combat
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.tower_attack = false
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	var previous_boss_id := 0
	for index in CombatJourney.DEPTH_COUNT:
		_expect(journey.depth_index == index and journey.state == CombatJourney.State.HORDE, "entrada na profundidade")
		combat.advance(240.0)
		if combat._bosses.size() != 1 or journey.boss_id <= previous_boss_id:
			_expect(false, "chefe provisório único em cada profundidade")
			return
		previous_boss_id = journey.boss_id
		var boss := combat._bosses[0]
		boss.health.take_damage(boss.health.current)
		combat.advance(0.0)
		_expect(journey.state == CombatJourney.State.REWARD, "confirmação de cada chefe")
		journey.confirm_reward()
		combat.advance(journey.transition_seconds)
	_expect(journey.ending == CombatJourney.Ending.SLICE_COMPLETE
		and combat.progress.outcome == RunProgress.Outcome.ACTIVE, "fim do teste sem vitória definitiva")


func _check_boss_retry() -> void:
	var journey := CombatJourney.new()
	journey.depths.append(JourneyDepth.new())
	var attempts: Array[int] = []
	var emissions: Array[float] = []
	var emit := func(_depth: JourneyDepth, elapsed: float) -> void: emissions.append(elapsed)
	var spawn_boss := func() -> int:
		attempts.append(1)
		return 7 if attempts.size() == 2 else 0
	journey.begin()
	journey.advance(240.0, emit, spawn_boss)
	_expect(journey.state == CombatJourney.State.BOSS and journey.boss_id == 0,
		"rota bloqueada mantém fase do chefe")
	journey.advance(0.1, emit, spawn_boss)
	_expect(attempts.size() == 1, "bloqueio respeita intervalo de nova tentativa")
	journey.advance(0.2, emit, spawn_boss)
	journey.advance(1.0, emit, spawn_boss)
	_expect(attempts.size() == 2 and journey.boss_id == 7 and emissions.is_empty(),
		"rota liberada gera chefe único sem emissão ordinária")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
