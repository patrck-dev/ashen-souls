extends SceneTree

const SLICE := preload("res://tools/playtest_p03_1.gd")
const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const FIXTURE := "res://tests/fixtures/p03_2_enemy_catalog.json"
const STEP := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	if "--har-03" in OS.get_cmdline_user_args():
		_check_har03()
		if not _failed:
			print("GODOT_HAR03_OK")
		quit(int(_failed))
		return
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena, 3)
	_check_catalog()
	_check_director(journey)
	_expect(journey.depth_index == 2, "entrada diagnóstica direta")
	root.add_child(arena)
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	arena.combat.set_physics_process(false)
	journey.begin()
	_check_attacks(arena)
	if not _failed:
		print("GODOT_ENEMY_DIRECTOR_OK")
	quit(1 if _failed else 0)


func _check_catalog() -> void:
	var expected: Array = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var catalog: Array[EnemySpecies] = SLICE.CATALOG.lightweight_pool
	_expect(expected.size() == 30 and catalog.size() == 30, "30 fichas")
	var seen: Dictionary[StringName, bool] = {}
	for row: Dictionary in expected:
		var id := StringName(row.id)
		var match_index := catalog.find_custom(func(item: EnemySpecies) -> bool: return item.id == id)
		if match_index < 0 or seen.has(id):
			_expect(false, "ID único e existente: %s" % id)
			continue
		seen[id] = true
		var species := catalog[match_index]
		var stats := species.catalog_stats
		var attack_type := EnemyStats.AttackType.RANGED if row.ranged else EnemyStats.AttackType.MELEE
		_expect(stats != null and species.legacy_sheet != null
			and species.legacy_sheet.resource_path.ends_with("/%s.png" % id)
			and species.catalog_level == int(row.level) and species.threat_cost == int(row.level)
			and stats.attack_type == attack_type and stats.max_hp == int(row.hp)
			and is_equal_approx(stats.attack_damage, row.damage)
			and is_equal_approx(stats.move_speed, row.speed)
			and is_equal_approx(stats.attack_interval, row.interval)
			and is_equal_approx(stats.effective_attack_reach(), row.reach), "ficha oficial: %s" % id)


func _check_director(journey: CombatJourney) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	for index in journey.depths.size():
		var depth := journey.depths[index]
		var highest := index * 2 + 2
		var lowest := maxi(1, highest - 3)
		var counts: Dictionary[int, int] = {}
		for species in depth.pool:
			var level := species.catalog_level
			counts[level] = counts.get(level, 0) + 1
		_expect(counts.size() == highest - lowest + 1, "pool não contém níveis externos")
		for level in range(lowest, highest + 1):
			_expect(counts.get(level, 0) == 3, "três espécies por nível elegível")
		_expect(depth.interval_at(240.0) < depth.interval_at(0.0), "intervalo progressivo")

		var emitted: Array[EnemySpecies] = []
		var accept := func(species: EnemySpecies, _sides: PackedInt32Array) -> bool:
			emitted.append(species)
			return true
		depth.emit_group(240.0, depth.common_capacity, rng, accept)
		_expect(emitted.is_empty(), "cap bloqueia emissão")
		var upper_appeared := false
		for trial in 32:
			depth.emit_group(0.0, 0, rng, accept)
			_expect(not emitted.is_empty() and emitted.size() <= depth.initial_group_limit
				and emitted.all(func(species: EnemySpecies) -> bool: return species.catalog_level < highest),
				"entrada gradual")
			emitted.clear()
			depth.emit_group(240.0, depth.common_capacity - 1, rng, accept)
			_expect(emitted.size() == 1, "cap limita grupo no último slot")
			upper_appeared = upper_appeared or emitted[0].catalog_level == highest
			emitted.clear()
			depth.emit_group(240.0, 0, rng, accept)
			var cost := 0
			for species in emitted:
				cost += species.threat_cost
			_expect(cost <= depth.final_budget and emitted.size() <= depth.final_group_limit, "orçamento e limite")
			emitted.clear()
		_expect(upper_appeared, "nível superior aparece no fim")
		var refused: Array[EnemySpecies] = []
		depth.emit_group(240.0, 0, rng, func(species: EnemySpecies, _sides: PackedInt32Array) -> bool:
			refused.append(species)
			return false)
		_expect(refused.size() == depth.final_group_limit, "rotas recusadas têm tentativas limitadas")
		depth.emit_group(0.0, 0, rng, accept)
		_expect(not emitted.is_empty() and emitted.size() <= depth.initial_group_limit,
			"sem emissões extras após recusas")


func _check_har03() -> void:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena)
	_check_director(journey)
	for depth: JourneyDepth in journey.depths:
		_expect(depth.horde_seconds == 240.0 and depth.common_capacity == 150, "quatro minutos e teto por partida")
		_expect(depth.interval_at(45.6) < depth.interval_at(81.6)
			and depth.interval_at(124.8) < depth.interval_at(163.2), "dois momentos de alívio")
	(arena.get_node(^"Combat") as ArenaCombat).common_enemy_limit = 12
	var smaller := SLICE.prepare(arena)
	_expect(smaller.current_depth().common_capacity == 12 and journey.current_depth().common_capacity == 150,
		"teto configurável, perfis independentes por partida")
	arena.free()
	var summons := 0
	for index in CombatJourney.DEPTH_COUNT:
		summons += _sample_horde(index + 1, 0.0)
		summons += _sample_horde(index + 1, 201.6)
	_expect(summons > 0, "amostras com invocações reais")
	_check_shared_capacity()


func _sample_horde(depth_number: int, elapsed: float) -> int:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena, depth_number)
	root.add_child(arena)
	var combat := arena.combat
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	journey.horde_seconds = elapsed
	journey._remaining = journey.current_depth().interval_at(elapsed)
	var necromancer := HeroLoadout.new()
	necromancer.hero_class = preload("res://data/heroes/necromancer.tres")
	var caster := combat.add_hero(necromancer, arena.tower.global_position + Vector2(100, 65))
	var summons: Array[CombatUnit] = []
	combat.unit_added.connect(func(unit: CombatUnit) -> void:
		if unit is CombatHero and unit.summoner_id == caster.spawn_id:
			summons.append(unit))
	var group := combat.lightweight_enemies
	var spawned: Array[LightweightEnemy] = []
	group.enemy_added.connect(func(enemy: LightweightEnemy) -> void: spawned.append(enemy))
	var peak := 0
	var sides: Dictionary[int, bool] = {}
	for tick in 240:
		combat.advance(1.0 / 30.0)
		peak = maxi(peak, group.count())
		var emission_rects: Array[Rect2] = []
		for enemy in spawned:
			var rect := enemy.get_sprite_rect()
			rect.position += enemy.approach_origin
			_expect(not arena.get_visible_world_rect().intersects(rect), "spawn fora do viewport")
			_expect(not emission_rects.any(func(other: Rect2) -> bool: return other.intersects(rect)),
				"sem sobreposição na emissão")
			emission_rects.append(rect)
			var bounds := arena.combat_bounds
			var side := 3
			if enemy.approach_origin.x < bounds.position.x:
				side = 0
			elif enemy.approach_origin.x >= bounds.end.x:
				side = 1
			elif enemy.approach_origin.y < bounds.position.y:
				side = 2
			sides[side] = true
		spawned.clear()
	var count := group.count() + group.deaths
	_expect(count > 0 and peak <= 150, "emissão real limitada")
	if elapsed > 0.0:
		_expect(sides.size() >= (3 if depth_number == 1 else 4), "pressão distribuída pelos lados")
	print("HAR03_AMOSTRA depth=%d t=%.1f spawns=%d mortes=%d pico=%d lados=%d invocacoes=%d" %
		[depth_number, elapsed, count, group.deaths, peak, sides.size(), summons.size()])
	arena.free()
	return summons.size()


func _check_shared_capacity() -> void:
	var arena: AshenArena = SLICE.ARENA.instantiate()
	var journey := SLICE.prepare(arena, 5)
	root.add_child(arena)
	var combat := arena.combat
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	journey.begin()
	journey.horde_seconds = 201.6
	var group := combat.lightweight_enemies
	var species := _species(&"frost_wraith")
	var grid_origin := arena.combat_bounds.position + Vector2(40, 40)
	for index in 149:
		var point := grid_origin + Vector2(index % 30, floori(index / 30.0)) * 23.0
		_expect(combat.spawn_reinforcement(point, species, 0.0) != null, "preencher 149 vagas")
	_expect(group.count() == 149, "149 antes da disputa")
	journey._remaining = 0.0
	combat._advance_journey(0.0)
	_expect(group.count() == 150, "director usa a última vaga")
	var point := arena.combat_bounds.get_center() + Vector2(200, 160)
	var boss_points := PackedVector2Array([point])
	var boss_ids: Array[StringName] = [species.id]
	_expect(combat.spawn_reinforcement(point, species, 0.0) == null
		and combat.spawn_boss_reinforcements(boss_points, boss_ids) == 0, "reforços disputam o teto global")
	for tick in 4:
		combat._advance_journey(1.5)
	_expect(group.count() == 150, "saturação mantém os sobreviventes")
	group.live_targets()[0].take_damage(999.0)
	_expect(group.count() == 149 and combat.spawn_reinforcement(point, species, 0.0) != null,
		"morte lógica libera uma vaga para evento")
	group.live_targets()[-1].take_damage(999.0)
	_expect(combat.spawn_boss_reinforcements(boss_points, boss_ids) == 1 and group.count() == 150,
		"morte lógica libera uma vaga para reforço de chefe")
	for index in 12:
		group.live_targets()[0].take_damage(999.0)
	var remaining := journey._remaining
	journey.paused = true
	combat._advance_journey(8.0)
	_expect(group.count() == 138 and journey._remaining == remaining, "pausa preserva relógio de emissão")
	journey.paused = false
	combat._advance_journey(remaining * 0.5)
	_expect(group.count() == 138, "sem reposição antecipada ao reabrir vagas")
	combat._advance_journey(remaining * 0.5)
	var replacement := group.count() - 138
	_expect(replacement > 0 and replacement <= journey.current_depth().final_group_limit,
		"apenas uma emissão após a saturação")
	var before := group.count()
	journey.horde_seconds = 239.9
	journey._remaining = 0.0
	combat._advance_journey(0.2)
	combat._advance_journey(2.0)
	_expect(journey.state == CombatJourney.State.BOSS and journey.boss_id > 0
		and group.count() == before, "chefe nasce sem emissão ordinária")
	journey.boss_fallen = true
	combat._advance_journey(0.1)
	journey.confirm_reward()
	combat._advance_journey(1.0)
	_expect(journey.state == CombatJourney.State.TRANSITION and group.count() == before,
		"transição sem emissão ordinária")
	print("HAR03_CAP pico=150 mortes=%d reposicao=%d comuns_na_transicao=%d" % [group.deaths, replacement, before])
	arena.free()


func _check_attacks(arena: AshenArena) -> void:
	var combat := arena.combat
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	var group := combat.lightweight_enemies
	var ally: CombatHero = combat.heroes_layer.get_child(0)
	ally.global_position = Vector2(500, 300)
	combat.advance(0.0)
	var ally_hp := ally.health.current
	var tower_hp := arena.tower.health.current
	var target: LightweightEnemyTarget = combat._lightweight_allies[ally]
	var melee := _species(&"mushroom_monster")
	var ranged := _species(&"goblin_archer")
	var bounds := arena.world_bounds
	arena.world_bounds = Rect2()
	_expect(not combat._spawn_journey_common(melee, PackedInt32Array([0])), "sem rota externa válida")
	arena.world_bounds = bounds
	var close_enemy := group.spawn(melee, ally.global_position + Vector2(20, 0),
		melee.catalog_level, melee.catalog_stats)
	var far_enemy := group.spawn(ranged, ally.global_position + Vector2(55, 0),
		ranged.catalog_level, ranged.catalog_stats)
	close_enemy.pursuit_target = target
	far_enemy.pursuit_target = target
	group.advance(STEP)
	_expect(is_equal_approx(ally.health.current, ally_hp - 0.5)
		and combat.projectiles_layer.get_child_count() == 1, "melee imediato e ranged em voo")
	if combat.projectiles_layer.get_child_count() != 1:
		return
	var projectile := combat.projectiles_layer.get_child(0) as CombatProjectile
	_expect(projectile.target == ally and is_equal_approx(projectile.damage, 0.7), "snapshot de alvo único e dano")
	var deaths: Array[int] = []
	combat.enemy_died.connect(func(id: int, _species_id: StringName, _kind: EnemySpecies.Kind,
			context: ArenaCombat.Context) -> void:
		if context == ArenaCombat.Context.DIAGNOSTIC:
			deaths.append(id))
	far_enemy.take_damage(10.0)
	far_enemy.take_damage(10.0)
	projectile.advance(STEP)
	_expect(is_equal_approx(ally.health.current, ally_hp - 0.5), "projétil ainda não alcançou o alvo")
	projectile.advance(1.0)
	projectile.advance(1.0)
	_expect(is_equal_approx(ally.health.current, ally_hp - 1.2) and arena.tower.health.current == tower_hp,
		"impacto fracionário único mesmo após morte do atirador")
	_expect(deaths == [far_enemy.spawn_id] and group.hits_caused == 2
		and combat.progress.collected_crystals == 0 and not combat.allows_profile_progress(),
		"morte única e isolamento")
	var tower_area := arena.tower.get_footprint()
	var shot_origin := Vector2(tower_area.end.x + 55.0, tower_area.get_center().y)
	var tower_shooter := group.spawn(ranged, shot_origin, ranged.catalog_level, ranged.catalog_stats)
	var count_before := combat.projectiles_layer.get_child_count()
	group._advance_pursuit(tower_shooter, shot_origin, null, STEP, ranged.catalog_stats.move_speed, -1.0)
	_expect(combat.projectiles_layer.get_child_count() == count_before + 1, "ranged ataca a torre")
	if combat.projectiles_layer.get_child_count() > count_before:
		var tower_shot := combat.projectiles_layer.get_child(count_before) as CombatProjectile
		tower_shot.advance(1.0)
		_expect(is_equal_approx(arena.tower.health.current, tower_hp - 0.7)
			and is_equal_approx(ally.health.current, ally_hp - 1.2), "projétil da torre não afeta herói")


func _species(id: StringName) -> EnemySpecies:
	for species in SLICE.CATALOG.lightweight_pool:
		if species.id == id:
			return species
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
