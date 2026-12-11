extends SceneTree

const GOBLIN := preload("res://data/enemies/goblin.tres")
const STEP: float = 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = await _load_arena()
	if arena == null:
		return
	arena.combat.set_physics_process(false)
	if not _test_spawning_and_movement(arena):
		return
	if not _test_shots_and_enemy_death(arena):
		return
	if DisplayServer.get_name() != "headless" and not await _test_enemy_health_bar(arena):
		return

	arena = await _load_arena()
	if arena == null:
		return
	arena.combat.set_physics_process(true)
	if not await _test_defeat(arena):
		return
	print("GODOT_COMBAT_OK")
	quit()


func _load_arena() -> AshenArena:
	var packed: PackedScene = preload("res://scenes/arena.tscn")
	if packed == null:
		_fail("Não carregou a arena de combate.")
		return null
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var arena: AshenArena = packed.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	combat.starting_team = []
	root.add_child(arena)
	current_scene = arena
	combat.set_physics_process(false)
	return arena


func _test_spawning_and_movement(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	combat.advance(combat.spawn_interval - STEP)
	if combat.enemies_layer.get_child_count() != 0 or _active_arrow(combat) != null:
		return _fail("O primeiro spawn deve esperar o intervalo e a torre não dispara sozinha.")
	combat.advance(STEP)
	if combat.enemies_layer.get_child_count() != 1:
		return _fail("O intervalo deve produzir exatamente um inimigo.")
	var enemy: CombatEnemy = combat.enemies_layer.get_child(0)
	var sprite_rect: Rect2 = enemy.get_sprite_rect()
	sprite_rect.position += enemy.global_position
	if sprite_rect.intersects(arena.get_visible_world_rect().grow(arena.enemy_spawn_gap)) \
		or not arena.world_bounds.encloses(sprite_rect):
		return _fail("O inimigo precisa surgir inteiro fora da câmera e dentro do mundo.")

	enemy.advance(enemy.approach_duration, arena.tower, arena.tower.get_footprint())
	enemy.global_position = Vector2(580, 180)
	combat.advance(STEP)
	if enemy.global_position.x >= 580.0 or not enemy.sprite.flip_h:
		return _fail("O avanço à esquerda precisa mover e espelhar o sprite.")
	enemy.global_position = Vector2(320, 390)
	combat.advance(STEP)
	if enemy.global_position.y >= 390.0 or not enemy.sprite.flip_h:
		return _fail("O avanço vertical precisa conservar a última orientação.")
	enemy.global_position = Vector2(50, 180)
	combat.advance(STEP)
	if enemy.global_position.x <= 50.0 or enemy.sprite.flip_h:
		return _fail("O avanço à direita precisa restaurar a orientação original.")

	enemy.global_position = Vector2(249, 180)
	var tower: CombatTower = arena.tower
	var footprint: Rect2 = tower.get_footprint()
	var initial_hp: int = tower.health.current
	enemy.advance(0.0, tower, footprint)
	enemy.advance(1.49, tower, footprint)
	if tower.health.current != initial_hp - 1 or enemy.global_position != Vector2(249, 180):
		return _fail("O inimigo deve parar no alcance da base e respeitar o cooldown.")
	enemy.advance(0.01, tower, footprint)
	if tower.health.current != initial_hp - 2:
		return _fail("O inimigo precisa atacar novamente após completar 1,5 s.")
	return true


func _test_shots_and_enemy_death(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	var first: CombatEnemy = combat.enemies_layer.get_child(0)
	first.global_position = Vector2(-70, 180)
	combat.advance(combat.spawn_interval)
	var second: CombatEnemy = combat.enemies_layer.get_child(1)
	second.advance(second.approach_duration, arena.tower, arena.tower.get_footprint())
	second.global_position = Vector2(700, 180)
	combat.advance(combat.spawn_interval)
	var third: CombatEnemy = combat.enemies_layer.get_child(2)
	third.advance(third.approach_duration, arena.tower, arena.tower.get_footprint())
	third.global_position = Vector2(320, -45)
	combat.advance(0.0)
	if _active_arrow(combat) != null:
		return _fail("A torre não deve disparar com todos os alvos além de 160 px.")

	first.global_position = Vector2(420, 180)
	second.global_position = Vector2(220, 180)
	third.global_position = Vector2(440, 180)
	var reversed_targets: Array[CombatEnemy] = [third, second, first]
	if arena.tower.aim_shot(0.0, reversed_targets) != first:
		return _fail("O desempate deve usar o menor ID mesmo com a lista em outra ordem.")
	arena.tower.aim_shot(arena.tower.attack_interval, [])

	second.global_position = Vector2(230, 180)
	combat.advance(0.0)
	var arrow: CombatProjectile = _active_arrow(combat)
	if arrow == null or arrow.target != second:
		return _fail("A torre deve priorizar o alvo mais próximo mesmo com ID maior.")
	var origin: Vector2 = arrow.global_position
	combat.advance(0.1)
	if second.health.current != 2 or arrow.global_position == origin:
		return _fail("A flecha deve viajar antes de aplicar dano.")
	combat.advance(0.6)
	if second.health.current != 1 or _active_arrow(combat) != null:
		return _fail("O impacto deve causar um único ponto de dano.")
	arrow.advance(0.6)
	if second.health.current != 1:
		return _fail("A mesma flecha reaplicou dano.")

	first.global_position = Vector2(415, 180)
	first.health.take_damage(1)
	second.global_position = Vector2(160, 180)
	third.global_position = Vector2(540, 180)
	combat.advance(1.29)
	if _active_arrow(combat) != null:
		return _fail("A torre disparou antes de completar o cooldown de 2 s.")
	combat.advance(0.01)
	arrow = _active_arrow(combat)
	if arrow == null or arrow.target != first:
		return _fail("A torre deve selecionar novamente o inimigo mais próximo após o cooldown.")

	var deaths: Array[int] = []
	var record_death: Callable = func(id: int) -> void: deaths.append(id)
	combat.enemy_defeated.connect(record_death)
	arrow.advance(1.0)
	var repeated_damage: bool = first.health.take_damage(1)
	if first.visible or first.collision_layer != 0 or first.collision_mask != 0 \
		or not first.is_queued_for_deletion() or repeated_damage or deaths != [first.spawn_id]:
		return _fail("A morte deve retirar sprite e colisões imediatamente e emitir um único evento.")

	second.global_position = Vector2(320, 90)
	third.global_position = Vector2(525, 180)
	combat.advance(2.0)
	arrow = _active_arrow(combat)
	if arrow == null or arrow.target != second:
		return _fail("A torre precisa ignorar inimigos que morreram no mesmo quadro.")
	second.health.take_damage(2)
	arrow.advance(1.0)
	if not arrow.is_queued_for_deletion() or third.health.current != 2 or deaths.size() != 2:
		return _fail("Uma flecha sem alvo vivo deve desaparecer sem redirecionar nem causar novo dano.")
	combat.enemy_defeated.disconnect(record_death)
	return true


func _test_enemy_health_bar(arena: AshenArena) -> bool:
	var combat := arena.combat
	var stats: EnemyStats = GOBLIN.stats.duplicate()
	stats.max_hp = 8
	var enemy := combat.add_enemy(GOBLIN, arena.tower.global_position + Vector2(218, 130), stats)
	var sample_point := enemy.global_position + Vector2(-9, enemy.get_sprite_rect().position.y - 4)
	if await _red_bar_pixels(combat, sample_point) != 0:
		return _fail("Inimigo com vida cheia não deve exibir barra.")
	enemy.health.take_damage(2)
	var high := await _red_bar_pixels(combat, sample_point)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture-dir":
		var image := root.get_texture().get_image()
		if image.save_png(args[1].path_join("vida-inimiga.png")) != OK:
			return _fail("Falha na captura da barra inimiga.")
	enemy.health.take_damage(5)
	var low := await _red_bar_pixels(combat, sample_point)
	if low <= 0 or high <= low or high >= 18:
		return _fail("A barra deve reduzir a largura e conservar o mesmo vermelho.")
	enemy.health.heal(8)
	if await _red_bar_pixels(combat, sample_point) != 0:
		return _fail("Recuperar toda a vida deve ocultar a barra.")
	enemy.health.take_damage(enemy.health.current)
	return await _red_bar_pixels(combat, sample_point) == 0 or _fail("A baixa deve ocultar a barra imediatamente.")


func _red_bar_pixels(combat: ArenaCombat, point: Vector2) -> int:
	combat.visuals.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var scale := Vector2(frame.get_size()) / root.get_visible_rect().size
	var start := root.get_canvas_transform() * point * scale
	var count := 0
	for dx in 18:
		var pixel := start + Vector2(dx + 0.5, 0.5) * scale
		if frame.get_pixelv(Vector2i(pixel)).is_equal_approx(Color("#ed534e")):
			count += 1
	return count


func _test_defeat(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	var tower_health: CombatHealth = arena.tower.health
	var outcome: Array[int] = []
	combat.defeated.connect(func() -> void: outcome.append(tower_health.current))
	var frame: int = 0
	while combat.running and frame < 5400:
		await physics_frame
		frame += 1
	if combat.running or outcome != [0]:
		return _fail("O combate padrão deve chegar à derrota uma única vez em até 90 s.")
	if _active_arrow(combat) != null:
		return _fail("Projéteis ativos precisam desaparecer no momento da derrota.")

	var actors: Array[Node] = combat.enemies_layer.get_children()
	var positions: PackedVector2Array = []
	for child: Node in actors:
		var enemy: CombatEnemy = child as CombatEnemy
		positions.append(enemy.global_position)
	for wait_frame: int in range(180):
		await physics_frame
	if combat.enemies_layer.get_children() != actors or outcome.size() != 1:
		return _fail("Nenhum spawn ou novo resultado deve ocorrer após a derrota.")
	for index: int in range(actors.size()):
		var enemy: CombatEnemy = actors[index] as CombatEnemy
		if enemy.global_position != positions[index]:
			return _fail("Os inimigos precisam parar quando a torre é destruída.")
	print("Derrota observada em %.2f s de física com a seed %d." % [frame * STEP, combat.spawn_seed])
	return true


func _active_arrow(combat: ArenaCombat) -> CombatProjectile:
	for child: Node in combat.projectiles_layer.get_children():
		var arrow: CombatProjectile = child as CombatProjectile
		if not arrow.is_queued_for_deletion():
			return arrow
	return null


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
