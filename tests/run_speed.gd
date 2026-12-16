extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const SAMPLE_FRAMES := 24

var _base_scale: float
var _base_ticks: int
var _base_max_steps: int


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	_base_scale = Engine.time_scale
	_base_ticks = Engine.physics_ticks_per_second
	_base_max_steps = Engine.max_physics_steps_per_frame
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	var button := _prepare(game)
	if not button or button.visible or not _engine_matches(1):
		_fail("A preparação mantém o relógio do motor e o seletor oculto.")
		return
	if not game.launch_combat():
		_fail("Falha ao iniciar o combate.")
		return
	await process_frame
	await process_frame
	if not button.visible or not _matches_speed(button, 1):
		_fail("A primeira run deve iniciar em 1×.")
		return

	var combat := game.arena.combat
	if not await _check_elapsed(combat, 2):
		return
	var hero: CombatHero = combat.heroes_layer.get_child(0)
	var start_position := hero.global_position
	var mouse_position: Vector2 = button.get_child(1).get_global_rect().get_center()
	var world_point := root.get_canvas_transform().affine_inverse() * mouse_position
	hero.relocate(world_point + Vector2(0, 28))
	if combat.pick_hero(world_point) != hero:
		_fail("O cenário precisa colocar um herói sob o botão.")
		return
	_click(button.get_child(1))
	var preview: Sprite2D = game.arena.get_node("HeroDrag/Preview")
	if preview.visible or not _matches_speed(button, 2):
		_fail("O clique deve alcançar o botão mesmo com um herói atrás dele.")
		return
	hero.relocate(start_position)
	if not await _check_elapsed(combat, 4):
		return
	_click(button.get_child(2))
	if not _matches_speed(button, 3) or not await _check_elapsed(combat, 6):
		_fail("A aceleração 3× deve manter o passo de física.")
		return
	_click(button.get_child(0))
	if not _matches_speed(button, 1):
		_fail("O seletor deve voltar para 1×.")
		return
	_click(button.get_child(1))
	if not _matches_speed(button, 2):
		_fail("O teste de encerramento precisa começar com a aceleração ativa.")
		return
	game.arena.tower.health.take_damage(game.arena.tower.health.current)
	await game.arena.tower.destruction_display.timeout
	if game.phase != GameSession.Phase.RESULTS or button.visible or not button.get_child(0).disabled \
			or not _engine_matches(1):
		_fail("Finalizar a run deve ocultar o botão e restaurar o relógio.")
		return
	game.return_to_menu()
	button = _prepare(game)
	if not button or not game.launch_combat():
		_fail("Falha ao abrir a próxima run.")
		return
	await process_frame
	await process_frame
	if not _matches_speed(button, 1):
		_fail("A próxima run não deve herdar a aceleração.")
		return
	_click(button.get_child(1))
	if not _matches_speed(button, 2):
		_fail("O teste de saída precisa começar com a aceleração ativa.")
		return
	root.remove_child(game)
	game.queue_free()
	if not _engine_matches(1):
		_fail("Sair da arena precisa restaurar a configuração anterior.")
		return
	print("GODOT_RUN_SPEED_OK")
	quit()


func _prepare(game: GameSession) -> HBoxContainer:
	if not game.buy_offer(0) or not game.start_preparation(158) or not game.open_pack(0):
		return null
	return game.arena.get_node("CombatFeedback/RunSpeed")


func _check_elapsed(combat: ArenaCombat, multiplier: int) -> bool:
	# O validador entrega quadros de renderização com duração fixa de 1/60 s.
	await process_frame
	await process_frame
	var before := combat.elapsed_seconds
	for count in SAMPLE_FRAMES:
		await process_frame
	var elapsed := combat.elapsed_seconds - before
	var expected := SAMPLE_FRAMES * multiplier / 60.0
	return absf(elapsed - expected) <= 0.08 or _fail("Avanço esperado %.2f s, observado %.2f s." % [expected, elapsed])


func _engine_matches(multiplier: int) -> bool:
	return (
		is_equal_approx(Engine.time_scale, _base_scale * multiplier)
		and Engine.physics_ticks_per_second == _base_ticks * multiplier
		and Engine.max_physics_steps_per_frame == _base_max_steps * multiplier
	)


func _matches_speed(button: HBoxContainer, multiplier: int) -> bool:
	return button.get_child(multiplier - 1).disabled and _engine_matches(2 * multiplier)


func _click(button: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false


