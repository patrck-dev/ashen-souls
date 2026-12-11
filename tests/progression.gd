extends SceneTree

const ARENA: PackedScene = preload("res://scenes/arena.tscn")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = _open_arena()
	if not await _test_progression(arena):
		return
	arena.queue_free()
	await process_frame
	if not await _test_tie(_open_arena()):
		return
	print("GODOT_PROGRESSION_OK")
	quit()


func _open_arena() -> AshenArena:
	var arena: AshenArena = ARENA.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	var tower: CombatTower = arena.get_node("Tower")
	var health: CombatHealth = tower.get_node("Health")
	combat.starting_team = []
	health.maximum = 500
	tower.attack_radius = 1.0
	root.add_child(arena)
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
	var survivor: CombatEnemy = combat.enemies_layer.get_child(0)
	for count: int in range(1, 51):
		var before: int = combat.enemies_layer.get_child_count()
		if count == 21:
			combat.advance(combat.level_two_interval - 0.01)
			if combat.enemies_layer.get_child_count() != before:
				return _fail("A próxima horda deve respeitar o intervalo do nível 2.")
			combat.advance(0.01)
		else:
			combat.advance(combat.spawn_interval if count <= 20 else combat.level_two_interval)
		if combat.enemies_layer.get_child_count() != before + 1:
			return _fail("O spawn regular deve funcionar nos dois níveis.")
		var enemy: CombatEnemy = combat.enemies_layer.get_child(-1)
		var expected_hp: int = 2 if count <= 20 else 3
		if enemy.health.maximum != expected_hp or survivor.health.maximum != 2:
			return _fail("Somente inimigos futuros devem receber os atributos do nível 2.")
		if enemy.spawn_level != (1 if count <= 20 else 2) or survivor.spawn_level != 1:
			return _fail("Cada inimigo deve manter o nível capturado no próprio spawn.")
		enemy.health.take_damage(enemy.health.maximum)
		if enemy.health.take_damage(1) or progress.record_kill(enemy.spawn_id):
			return _fail("Uma morte registrada não pode render outro cristal.")
		if progress.mastery_points != count - 1 or progress.enemy_kills != count:
			return _fail("A morte deve registrar a baixa imediatamente e aguardar a absorção.")
		combat.crystals.advance(CrystalDropConfig.COLLECT_DELAY + combat.crystals.config.max_travel_seconds)
		var expected_level: int = 1 if count < 20 else (2 if count < 50 else 3)
		if progress.mastery_points != count or progress.collected_crystals != count or progress.level != expected_level:
			return _fail("Contagem ou transição inválida aos %d cristais." % count)
		await process_frame

	var before_boss: int = combat.enemies_layer.get_child_count()
	combat.advance(0.0)
	if combat.enemies_layer.get_child_count() != before_boss + 1:
		return _fail("A fase do chefe deve gerar um único inimigo novo.")
	var boss: CombatEnemy = combat.enemies_layer.get_child(-1)
	var sprite_rect: Rect2 = boss.get_sprite_rect()
	sprite_rect.position += boss.global_position
	if (
		boss.spawn_id != progress.boss_spawn_id or boss.health.maximum != 20
		or sprite_rect.intersects(arena.get_visible_world_rect())
	):
		return _fail("O chefe precisa ter os atributos previstos e surgir fora da câmera.")
	survivor.global_position = Vector2(100, 100)
	for frame: int in range(4):
		combat.advance(combat.spawn_interval)
	if combat.enemies_layer.get_child_count() != before_boss + 1 or survivor.global_position == Vector2(100, 100):
		return _fail("Na fase do chefe só os inimigos que já estavam vivos devem continuar ativos.")

	var outcomes: Array[RunProgress.Outcome] = []
	progress.finished.connect(func(outcome: RunProgress.Outcome) -> void: outcomes.append(outcome))
	boss.health.take_damage(boss.health.maximum)
	if progress.mastery_points != 50 or progress.outcome != RunProgress.Outcome.ACTIVE:
		return _fail("A morte do chefe deve aguardar o fechamento do tick.")
	await process_frame
	if outcomes != [RunProgress.Outcome.VICTORY] or combat.running or not arena.tower.health.is_alive() \
		or progress.mastery_points != 51:
		return _fail("Derrotar o chefe com a torre viva deve encerrar a run em vitória.")
	if (
		survivor.health.take_damage(1) or progress.record_kill(999)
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
	combat.advance(0.0)
	var boss: CombatEnemy = combat.enemies_layer.get_child(0)
	var outcomes: Array[RunProgress.Outcome] = []
	progress.finished.connect(func(outcome: RunProgress.Outcome) -> void: outcomes.append(outcome))
	boss.health.take_damage(boss.health.maximum)
	arena.tower.health.take_damage(arena.tower.health.maximum)
	await process_frame
	if outcomes != [RunProgress.Outcome.DEFEAT] or progress.mastery_points != 71 or combat.running:
		return _fail("Duas mortes no mesmo tick devem resultar somente em derrota.")
	return true


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
