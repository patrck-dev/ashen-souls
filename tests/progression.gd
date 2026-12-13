extends SceneTree

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = _open_arena()
	if not await _test_progression(arena):
		return
	arena.queue_free()
	await process_frame
	if not _test_species_deltas(_open_arena()):
		return
	await process_frame
	if not await _test_tie(_open_arena()):
		return
	print("GODOT_PROGRESSION_OK")
	quit()


func _open_arena() -> AshenArena:
	var arena: AshenArena = ARENA.instantiate()
	arena.auto_start = false
	var combat: ArenaCombat = arena.get_node("Combat")
	var tower: CombatTower = arena.get_node("Tower")
	var health: CombatHealth = tower.get_node("Health")
	combat.starting_team = []
	health.maximum = 500
	tower.attack_radius = 1.0
	root.add_child(arena)
	combat.start(ArenaCombat.Context.RUN)
	combat.set_physics_process(false)
	var config: CrystalDropConfig = combat.crystals.config.duplicate()
	var chances := config.color_chances.duplicate()
	chances.fill(Vector3.ZERO)
	config.color_chances = chances
	combat.crystals.config = config
	return arena


func _test_progression(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	var progress: RunProgress = combat.progress
	combat.advance(combat.spawn_interval)
	var survivor := combat.lightweight_enemies.live_targets()[0]
	for count: int in range(1, 51):
		var before: int = combat.enemy_targets().size()
		if count == 21:
			combat.advance(combat.level_two_interval - 0.01)
			if combat.enemy_targets().size() != before:
				return _fail("A próxima horda deve respeitar o intervalo do nível 2.")
			combat.advance(0.01)
		else:
			combat.advance(combat.spawn_interval if count <= 20 else combat.level_two_interval)
		if combat.enemy_targets().size() != before + 1:
			return _fail("O spawn regular deve funcionar nos dois níveis.")
		var enemy := combat.lightweight_enemies.live_targets()[-1]
		var expected_hp: int = 2 if count <= 20 else 3
		if enemy.stats.max_hp != expected_hp or survivor.stats.max_hp != 2:
			return _fail("Somente inimigos futuros devem receber os atributos do nível 2.")
		if enemy.spawn_level != (1 if count <= 20 else 2) or survivor.spawn_level != 1:
			return _fail("Cada inimigo deve manter o nível capturado no próprio spawn.")
		enemy.approaching = false
		enemy.take_damage(enemy.stats.max_hp)
		if enemy.take_damage(1) > 0.0 or progress.record_kill(enemy.spawn_id):
			return _fail("Uma morte registrada não pode render outro cristal.")
		if progress.mastery_points != count - 1 or progress.enemy_kills != count:
			return _fail("A morte deve registrar a baixa imediatamente e aguardar a absorção.")
		combat.crystals.advance(CrystalDropConfig.COLLECT_DELAY + combat.crystals.config.max_travel_seconds)
		var expected_level: int = 1 if count < 20 else (2 if count < 50 else 3)
		if progress.mastery_points != count or progress.collected_crystals != count or progress.level != expected_level:
			return _fail("Contagem ou transição inválida aos %d cristais." % count)
		await process_frame

	var before_boss: int = combat.enemy_targets().size()
	combat.advance(0.0)
	if combat.enemy_targets().size() != before_boss + 1:
		return _fail("A fase do chefe deve gerar um único inimigo novo.")
	var boss: CombatBoss = combat._bosses[0]
	var sprite_rect: Rect2 = boss.get_sprite_rect()
	sprite_rect.position += boss.global_position
	if (
		boss.spawn_id != progress.boss_spawn_id or boss.health.maximum != 20
		or sprite_rect.intersects(arena.get_visible_world_rect())
	):
		return _fail("O chefe precisa ter os atributos previstos e surgir fora da câmera.")
	survivor.approaching = false
	survivor.global_position = Vector2(100, 100)
	for frame: int in range(4):
		combat.advance(combat.spawn_interval)
	if combat.enemy_targets().size() != before_boss + 1 or survivor.global_position == Vector2(100, 100):
		return _fail("Na fase do chefe só os inimigos que já estavam vivos devem continuar ativos.")

	var outcomes: Array[RunProgress.Outcome] = []
	var results: Array[RunResult] = []
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	progress.finished.connect(func(outcome: RunProgress.Outcome) -> void: outcomes.append(outcome))
	boss.health.take_damage(boss.health.maximum)
	if progress.mastery_points != 50 or progress.outcome != RunProgress.Outcome.ACTIVE:
		return _fail("A morte do chefe deve aguardar o fechamento do tick.")
	await process_frame
	if outcomes != [RunProgress.Outcome.VICTORY] or combat.running or not arena.tower.health.is_alive() \
		or progress.mastery_points != 51:
		return _fail("Derrotar o chefe com a torre viva deve encerrar a run em vitória.")
	var total := 0
	for count: int in results[0].species_kills.values():
		total += count
	if total != 50 or results[0].species_kills.has(CATALOG.provisional_boss.id):
		return _fail("A vitória deve entregar as 50 baixas comuns e excluir o chefe provisório dos deltas.")
	if (
		combat.lightweight_enemies.running or progress.record_kill(999)
		or combat.try_reposition(null, Vector2.ZERO) != ArenaCombat.Drop.INACTIVE
	):
		return _fail("Vitória deve congelar dano, coleta e comandos.")
	return true


func _test_tie(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	var progress: RunProgress = combat.progress
	for _index in range(70):
		progress.collect_crystal(1)
	if progress.level != 3:
		return _fail("O nível deve permanecer 3 com 70 cristais.")
	var species := CATALOG.lightweight_pool[0]
	var common := combat.lightweight_enemies.spawn(species, arena.tower.global_position + Vector2(200, 0))
	common.take_damage(999)
	combat.advance(0.0)
	var boss: CombatBoss = combat._bosses[0]
	var outcomes: Array[RunProgress.Outcome] = []
	var results: Array[RunResult] = []
	var boss_events: Array[Array] = []
	var boss_id := boss.spawn_id
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	combat.enemy_died.connect(func(id: int, species_id: StringName, kind: int, context: int) -> void:
		boss_events.append([id, species_id, kind, context]))
	progress.finished.connect(func(outcome: RunProgress.Outcome) -> void: outcomes.append(outcome))
	boss.health.take_damage(boss.health.maximum)
	arena.tower.health.take_damage(arena.tower.health.maximum)
	await process_frame
	if outcomes != [RunProgress.Outcome.DEFEAT] or progress.mastery_points != 72 or combat.running \
		or results[0].species_kills != {species.id: 1} \
		or boss_events != [[boss_id, CATALOG.provisional_boss.id, EnemySpecies.Kind.BOSS, ArenaCombat.Context.RUN]]:
		return _fail("Duas mortes no mesmo tick devem resultar somente em derrota.")
	return true


func _test_species_deltas(arena: AshenArena) -> bool:
	var combat := arena.combat
	var group := combat.lightweight_enemies
	group.common_collisions = false
	var first := CATALOG.lightweight_pool[0]
	var second := CATALOG.lightweight_pool[1]
	var center := arena.tower.global_position + Vector2(200, 0)
	var events: Array[Array] = []
	var results: Array[RunResult] = []
	combat.enemy_died.connect(func(id: int, species_id: StringName, kind: int, context: int) -> void:
		events.append([id, species_id, kind, context]))
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	if not combat.progress.species_kill_snapshot().is_empty():
		return _fail("Uma nova partida deve iniciar sem deltas.")
	var victim := group.spawn(first, center)
	var expected := [victim.spawn_id, first.id, EnemySpecies.Kind.COMMON, ArenaCombat.Context.RUN]
	victim.take_damage(999)
	victim.take_damage(999)
	combat._record_enemy_defeat(victim, first, 1, true)
	if events != [expected] or combat.crystals.active_count() != 1:
		return _fail("Uma baixa deve emitir um evento e gerar um cristal, inclusive após hit repetido.")
	group.spawn(first, center)
	group.spawn(second, center + Vector2(10, 0))
	group.damage_area(center, 30.0, 999)
	group.despawn(group.spawn(second, center))
	group.spawn(second, center)
	combat.add_boss(center)
	combat.clear_enemies()
	var snapshot := combat.progress.species_kill_snapshot()
	if snapshot != {first.id: 2, second.id: 1} or events.size() != 3 or combat.crystals.active_count() != 3:
		return _fail("Mortes em área devem acumular por espécie e remoções não devem gerar baixas.")
	snapshot.clear()
	var late := group.spawn(second, center)
	arena.tower.health.take_damage(999)
	late.take_damage(999)
	if results.size() != 1 or results[0].outcome != RunProgress.Outcome.DEFEAT \
		or results[0].species_kills != {first.id: 2, second.id: 1} or events.size() != 3 \
		or results[0].crystals != 3:
		return _fail("A derrota deve preservar as baixas anteriores e reconciliar somente os cristais válidos.")
	results[0].species_kills.clear()
	if combat.progress.species_kill_snapshot().size() != 2:
		return _fail("Editar o resultado não deve modificar os contadores internos.")
	arena.queue_free()
	return true


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
