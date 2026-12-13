extends SceneTree

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const POINTER_OFFSET: Vector2 = Vector2(0, -25)
const WEST: Vector2 = Vector2(145, 220)
const EAST: Vector2 = Vector2(505, 240)


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = ARENA.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	combat.spawn_interval = 30.0
	root.add_child(arena)
	combat.set_physics_process(false)
	var first: CombatHero = combat.heroes_layer.get_child(0)
	var second: CombatHero = combat.heroes_layer.get_child(1)
	var origin: Vector2 = first.global_position
	var preview: Sprite2D = arena.get_node("HeroDrag/Preview")

	_press(origin)
	_motion(WEST)
	if not preview.visible or not preview.global_position.is_equal_approx(WEST) or first.global_position != origin:
		_fail("O preview precisa acompanhar o mouse sem teletransportar o herói durante o drag.")
		return
	_release(arena.tower.global_position)
	if first.global_position != origin or not is_zero_approx(combat.reposition_remaining):
		_fail("Soltar sobre a torre não deve mover o herói nem gastar cooldown.")
		return
	_drag(first, second.global_position)
	_drag(first, Vector2(arena.combat_bounds.position.x - 2.0, 150))
	if first.global_position != origin or not is_zero_approx(combat.reposition_remaining):
		_fail("Soltar sobre outro herói ou fora da arena deve preservar o cooldown.")
		return

	_drag(first, WEST)
	if not first.global_position.is_equal_approx(WEST) or combat.reposition_remaining != 5.0:
		_fail("O drop válido deve mover o herói imediatamente.")
		return
	var first_drop_distance := first.global_position.distance_to(arena.tower.global_position)
	_drag(second, EAST)
	combat.advance(4.99)
	var second_before := second.global_position
	_drag(second, EAST)
	if second.global_position != second_before or combat.reposition_remaining <= 0.0:
		_fail("O bloqueio precisa ser global durante os 5 s.")
		return
	if first.global_position == WEST or first.global_position.distance_to(arena.tower.global_position) > first_drop_distance + 30.0:
		_fail("Após o drop, a patrulha deve continuar no entorno da nova posição.")
		return
	combat.advance(0.01)
	_drag(second, EAST)
	if not second.global_position.is_equal_approx(EAST):
		_fail("O cooldown precisa liberar um segundo herói aos 5 s exatos.")
		return

	combat.advance(5.0)
	_press(first.global_position)
	if not preview.visible:
		_fail("O herói em patrulha deve responder ao arraste.")
		return
	first.health.take_damage(first.health.current)
	_release(Vector2(140, 300))
	if preview.visible or not is_zero_approx(combat.reposition_remaining):
		_fail("A morte durante o drag deve cancelá-lo sem consumo de cooldown.")
		return

	combat.advance(20.01)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	_press(second.global_position)
	var hp := second.health.current
	enemy.advance_approach(enemy.approach_duration, -1.0)
	enemy.global_position = second.global_position + Vector2(-22, 0)
	# A percepção E11 escalona a busca. O primeiro passo pode pertencer a outro slot.
	var step := 0.01
	for tick in ceili(combat.lightweight_enemies.profile.target_search_interval / step):
		combat.advance(step)
		if second.health.current < hp:
			break
	if not preview.visible or second.health.current != hp - 1:
		_fail("O combate deve continuar e atingir o herói enquanto ele é arrastado.")
		return
	enemy.global_position = WEST
	var before_blocked_drop := second.global_position
	_motion(WEST)
	_release(WEST)
	if second.global_position != before_blocked_drop or not is_zero_approx(combat.reposition_remaining):
		_fail("Soltar sobre inimigo vivo deve ser rejeitado sem gasto.")
		return
	var foot_contact := arena.tower.global_position + Vector2(0, 19)
	_drag(second, foot_contact)
	if second.global_position != before_blocked_drop or not is_zero_approx(combat.reposition_remaining):
		_fail("A base deve bloquear o círculo do herói mesmo com o centro ligeiramente fora da colisão.")
		return
	var behind_tower := arena.tower.global_position + Vector2(0, -38)
	for ally: CombatHero in combat._heroes:
		if ally != second:
			ally.relocate(arena.tower.global_position + Vector2(-210, -100))
	var rear_check := combat.check_drop(second, behind_tower)
	_drag(second, behind_tower)
	if not second.global_position.is_equal_approx(behind_tower) or combat.reposition_remaining != 5.0:
		_fail("O sprite alto da torre deve permitir um drop válido atrás da base. Estado %s, posição %s." % [
			ArenaCombat.Drop.keys()[rear_check], second.global_position])
		return
	print("GODOT_REPOSITION_OK")
	quit()


func _drag(hero: CombatHero, destination: Vector2) -> void:
	_press(hero.global_position)
	_motion(destination)
	_release(destination)


func _press(anchor: Vector2) -> void:
	_button(anchor, true)


func _release(anchor: Vector2) -> void:
	_button(anchor, false)


func _button(anchor: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_canvas_transform() * (anchor + POINTER_OFFSET)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _motion(anchor: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * (anchor + POINTER_OFFSET)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
