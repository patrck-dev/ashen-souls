extends SceneTree

const ARENA := preload("res://scenes/arena.tscn")
const STEP := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = ARENA.instantiate()
	root.add_child(arena)
	var combat := arena.combat
	combat.set_physics_process(false)
	var tower := arena.tower
	var footprint := tower.get_footprint()
	var config: EnemyConfig = combat.enemy_configs[0]
	var enemy := combat._spawn_enemy(config, combat.level_two_stats)
	if enemy == null or enemy.detection_radius != config.detection_radius:
		_fail("A horda 2 deve preservar o raio do tipo de inimigo.")
		return
	var heroes: Array[CombatHero] = []
	for hero: CombatHero in combat.heroes_layer.get_children():
		heroes.append(hero)
	var first := heroes[0]
	var second := heroes[1]
	var third := heroes[2]

	var spawn_rect := enemy.get_sprite_rect()
	spawn_rect.position += enemy.global_position
	first.global_position = enemy.global_position + Vector2(24, 0)
	enemy.advance(STEP, tower, footprint, heroes)
	if arena.get_visible_world_rect().intersects(spawn_rect) or enemy.is_targetable() \
		or enemy.get_target(tower) != tower or first.health.current != first.health.maximum:
		_fail("A aproximação fora da câmera deve preservar o spawn e adiar o combate.")
		return
	enemy.advance(enemy.approach_duration - enemy.approach_elapsed, tower, footprint)

	var start := tower.global_position + Vector2(0, 135)
	enemy.global_position = start
	first.global_position = start + Vector2(-90, 0)
	second.global_position = start + Vector2(90, 0)
	third.global_position = start + Vector2(0, -enemy.detection_radius - 1.0)
	enemy.advance(0.0, tower, footprint, [second, first, third])
	if enemy.state != CombatEnemy.State.CHASE_HERO or enemy.get_target(tower) != first \
		or first.health.current != first.health.maximum:
		_fail("Detectar além do alcance de ataque e resolver empate pelo menor ID.")
		return

	first.global_position = start + Vector2(-enemy.detection_radius - 30.0, 0)
	second.global_position = start + Vector2(20, 0)
	enemy.advance(0.2, tower, footprint, heroes)
	if enemy.get_target(tower) != first or enemy.global_position.x >= start.x \
		or second.health.current != second.health.maximum:
		_fail("Perseguir o alvo adquirido além do raio, mesmo com outro herói ao alcance.")
		return

	var overlay: Node2D = arena.get_node("EnemyAIOverlay")
	if overlay.visible:
		_fail("A visualização de IA deve iniciar oculta.")
		return
	_press_f3()
	if not overlay.visible or not await _capture(root):
		_fail("F3 deve mostrar o raio e o alvo na arena.")
		return
	_press_f3()
	if overlay.visible:
		_fail("F3 deve ocultar novamente a visualização de IA.")
		return

	var chase_position := enemy.global_position
	enemy.global_position = footprint.get_center() - Vector2(75, 0)
	first.global_position = footprint.get_center() + Vector2(75, 0)
	for frame in 360:
		await physics_frame
		enemy.advance(STEP, tower, footprint, heroes)
		if enemy.state == CombatEnemy.State.ATTACK_HERO:
			break
	if enemy.state != CombatEnemy.State.ATTACK_HERO or enemy.get_target(tower) != first:
		_fail("O inimigo deve contornar a torre para alcançar o herói em foco.")
		return
	enemy.global_position = chase_position
	first.health.take_damage(first.health.current)
	enemy.advance(combat.level_two_stats.attack_interval, tower, footprint, heroes)
	if enemy.state != CombatEnemy.State.ATTACK_HERO or enemy.get_target(tower) != second \
		or second.health.current != second.health.maximum - combat.level_two_stats.attack_damage:
		_fail("Reavaliar após a morte e atacar o novo alvo mais próximo.")
		return
	var health_after_hit := second.health.current
	enemy.advance(combat.level_two_stats.attack_interval - STEP, tower, footprint, [second, third])
	if second.health.current != health_after_hit:
		_fail("Respeitar o cooldown do ataque ao herói.")
		return
	second.global_position = enemy.global_position + Vector2(85, 0)
	enemy.advance(STEP, tower, footprint, [second, third])
	if enemy.state != CombatEnemy.State.CHASE_HERO or enemy.get_target(tower) != second:
		_fail("Voltar a perseguir o mesmo herói quando ele sair do alcance de ataque.")
		return

	second.queue_free()
	third.global_position = enemy.global_position + Vector2(0, enemy.detection_radius + 1.0)
	var tower_distance := enemy.global_position.distance_to(tower.global_position)
	enemy.advance(STEP, tower, footprint, [second, third])
	combat._heroes.erase(second)
	if enemy.state != CombatEnemy.State.ADVANCE_TO_TOWER or enemy.get_target(tower) != tower \
		or enemy.global_position.distance_to(tower.global_position) >= tower_distance:
		_fail("Após invalidar o alvo, ignorar heróis fora do raio e retomar a marcha.")
		return

	third.global_position = enemy.global_position + Vector2(enemy.detection_radius, 0)
	enemy.advance(0.0, tower, footprint, [third])
	if enemy.get_target(tower) != third:
		_fail("O limite do raio de detecção deve estar incluído.")
		return

	# A torre deve continuar recebendo ataques quando é o alvo e está ao alcance.
	third.health.take_damage(third.health.current)
	enemy.global_position = Vector2(footprint.get_center().x, footprint.end.y + 22.0)
	var tower_hp := tower.health.current
	enemy.advance(0.0, tower, footprint)
	if enemy.state != CombatEnemy.State.ATTACK_TOWER \
		or tower.health.current != tower_hp - combat.level_two_stats.attack_damage:
		_fail("Preservar o ataque à torre com os atributos da horda.")
		return
	print("GODOT_ENEMY_AI_OK")
	quit()


func _press_f3() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F3
		event.pressed = pressed
		root.push_input(event)


func _capture(viewport: Viewport) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	await RenderingServer.frame_post_draw
	var capture := OS.get_environment("ASHEN_ENEMY_AI_CAPTURE")
	return capture.is_empty() or viewport.get_texture().get_image().save_png(capture) == OK


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
