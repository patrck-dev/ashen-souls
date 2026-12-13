extends SceneTree

const SLICE := preload("res://tools/playtest_p03_1.gd")
const Kind := LesserBossSpec.Shape
const Phase := BossSpecial.Phase
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for index in 3:
		_check_special(index)
	_check_wall()
	_check_journey()
	_check_lab()
	if not _failed:
		print("GODOT_LESSER_BOSSES_OK")
	quit(1 if _failed else 0)


func _setup() -> AshenArena:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena)
	root.add_child(arena)
	var combat := arena.combat
	combat.enable_hero_progression()
	combat.tower_attack = false
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	return arena


func _check_special(index: int) -> void:
	var arena := _setup()
	var combat := arena.combat
	var heroes := combat.living_heroes()
	for i in heroes.size():
		heroes[i].global_position = Vector2(565 + 20 * i, 340)
		heroes[i].health.maximum = 50.0
		heroes[i].health.current = 50.0
	var spec := LesserBossSpec.make(index, combat.boss_config)
	var boss := combat.add_boss(Vector2(500, 340), spec)
	var skill := boss.special
	var tower_hp := arena.tower.health.current
	_check(boss.species.id == LesserBossSpec.IDS[index] and boss.health.maximum == [24, 32, 42][index]
		and boss._stats.attack_damage == [1.5, 1.8, 2.0][index] and boss._stats.attack_reach == 48.0
		and boss._stats.attack_interval == [1.5, 1.45, 1.6][index]
		and boss._stats.move_speed == [35.0, 40.0, 30.0][index], "ficha fixa")
	_check(not skill.advance(boss, spec.cooldown_seconds - 0.1, heroes) and skill.phase == Phase.COOLDOWN,
		"cooldown inicial completo")
	skill.advance(boss, 0.1, heroes)
	_check(skill.phase == Phase.WARNING and is_equal_approx(skill.remaining, [1.5, 1.8, 2.0][index]),
		"avisos com duração oficial")
	var locked := skill.centers.duplicate()
	var direction := skill.direction
	heroes[0].global_position.y += 110
	combat.enemy_ai = true
	combat.journey.choice_blocked = true
	combat.advance(3.0)
	_check(is_equal_approx(skill.remaining, spec.warning_seconds) and heroes[0].health.current == 50.0,
		"pausa de escolha congela cast")
	combat.journey.choice_blocked = false
	if index == Kind.ROOTS:
		_check(locked.size() == 2 and locked == skill.centers, "alvos e centros fixos")
	else:
		_check(direction == skill.direction, "direção fixa")
	skill.advance(boss, spec.warning_seconds, heroes)
	if index == Kind.CHARGE:
		_check(skill.phase == Phase.EXECUTION and is_equal_approx(skill.length, 120.0), "faixa e extensão")
		for i in 45:
			skill.advance(boss, 1.0 / 60.0, heroes)
		_check(is_equal_approx(boss.global_position.x, 620.0), "investida de 120 px")
	_check(heroes[0].health.current == 50.0 and heroes[1].health.current == 48.0
		and heroes[2].health.current == (50.0 if index == Kind.CLEAVE else 48.0)
		and arena.tower.health.current == tower_hp, "geometria, dano único e torre fora do especial")
	_check(skill.phase == Phase.RECOVERY and is_equal_approx(skill.remaining, 0.75), "recovery")
	skill.advance(boss, 0.75, heroes)
	_check(skill.phase == Phase.COOLDOWN and is_equal_approx(skill.remaining, spec.cooldown_seconds), "cadência")
	skill.advance(boss, skill.remaining, heroes)
	boss.health.take_damage(boss.health.current)
	boss.health.take_damage(100.0)
	_check(skill.phase == Phase.COOLDOWN and heroes[1].run_xp == 10.0, "cancelamento e XP única")
	arena.free()


func _check_wall() -> void:
	var arena := _setup()
	var combat := arena.combat
	var tower := arena.tower
	var wall := tower.get_footprint()
	var lane := wall.get_center().y
	var boss := combat.add_boss(Vector2(wall.position.x - 25.0, lane), LesserBossSpec.make(1, combat.boss_config))
	var heroes := combat.living_heroes()
	for index in heroes.size():
		heroes[index].global_position = Vector2(wall.end.x + 18.0 + index * 30.0, lane)
	var hp := heroes[0].health.current
	boss.special.advance(boss, 10.0, heroes)
	_check(boss.special.length < 25.0, "aviso corta faixa na torre")
	boss.special.advance(boss, 2.6, heroes)
	_check(boss.global_position.x <= wall.position.x - boss._body_radius()
		and heroes[0].health.current == hp, "não atravessa torre nem acerta atrás dela")
	arena.free()


func _check_journey() -> void:
	var arena := _setup()
	var combat := arena.combat
	var journey := combat.journey
	journey.use_lesser_bosses = true
	journey.seed_boss_selection(704)
	var chosen: Array[StringName] = []
	var survivor := combat.lightweight_enemies.spawn_diagnostic(Vector2(650, 330), null, 1)
	for index in 2:
		var count := combat.lightweight_enemies.count()
		combat.advance(240.0)
		var selected := journey.lesser_index
		_check(journey.state == CombatJourney.State.BOSS and journey.boss_id == 0, "aviso antes do spawn")
		combat.advance(1.9)
		_check(journey.boss_id == 0 and combat.lightweight_enemies.count() == count, "sem novos comuns no aviso")
		if index == 0:
			var bounds := arena.world_bounds
			arena.world_bounds = Rect2()
			combat.advance(0.1)
			_check(journey.boss_id == 0 and journey.lesser_index == selected, "rota bloqueada mantém sorteio")
			arena.world_bounds = bounds
			combat.advance(0.25)
		else:
			combat.advance(0.1)
		if combat._bosses.size() != 1:
			_check(false, "spawn de chefe na jornada")
			break
		var boss := combat._bosses[0]
		_check(boss.species.id == LesserBossSpec.IDS[selected] and not chosen.has(boss.species.id), "sorteio sem repetição")
		chosen.append(boss.species.id)
		var hero := combat.living_heroes()[0]
		boss.health.take_damage(boss.health.current)
		combat.advance(0.0)
		_check(journey.state == CombatJourney.State.REWARD and combat.progress.outcome == RunProgress.Outcome.ACTIVE,
			"gate provisório sem vitória")
		var hp := hero.health.current
		var position := hero.global_position
		journey.confirm_reward()
		combat.advance(10.0)
		_check(journey.depth_index == index + 1 and hero.health.current == hp and hero.global_position == position,
			"transição preserva instância")
		_check(survivor in combat.enemy_targets(), "preserva inimigos sobreviventes")
	arena.free()


func _check_lab() -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	for index in 3:
		lab._spawn_group(Vector2(450, 320), 1, 0, 30, index + 3, true)
		_check(lab.combat._bosses.back().special.spec.shape == index
			and not lab.combat.allows_profile_progress(), "seleção Lab sem perfil")
	lab.free()


func _check(value: bool, label: String) -> void:
	if not value:
		push_error("P08.1: " + label)
		_failed = true
