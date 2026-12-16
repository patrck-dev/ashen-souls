extends SceneTree

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")

const ARENA := preload("res://scenes/arena.tscn")
const SESSION := preload("res://scenes/session.tscn")
const REFERENCE := Vector2i(1280, 720)
const RESOLUTIONS: Array[Vector2i] = [
	REFERENCE, Vector2i(960, 540), Vector2i(1024, 768), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(2560, 1080),
	Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(5120, 1440), Vector2i(1537, 861),
	Vector2i(3200, 900),
]
const STEP := 1.0 / 60.0
const SEED_VALUE := 704

var _baseline: Array[Dictionary]
var _graphical := DisplayServer.get_name() != "headless"
var _capture_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture-dir":
		_capture_dir = args[1]
	_test.call_deferred()


func _test() -> void:
	if _graphical:
		print("TELA %s" % DisplayServer.screen_get_size())
		root.mode = Window.MODE_WINDOWED
		root.borderless = false
	for resolution in RESOLUTIONS:
		root.size = resolution
		await _layout()
		var arena := _make_arena()
		if not _verify_geometry(arena, resolution) or not _verify_spawn_stream(arena, resolution):
			return
		if _graphical and not await _rendered_edges("arena", resolution):
			return
		if resolution == Vector2i(1600, 900):
			_send_key(KEY_F2)
			if not arena.get_node("Inspection").visible or not await _rendered_edges("debug", resolution):
				_fail("F2 não exibiu a inspeção da arena.")
				return
		arena.free()
		if not await _verify_interfaces(resolution):
			return
	if not await _verify_live_resize():
		return
	if not await _verify_spawn_portal():
		return
	if _graphical and not await _verify_window_modes():
		return
	print("GODOT_ADAPTIVE_VIEWPORT_OK")
	quit()


func _make_arena(with_heroes: bool = false) -> AshenArena:
	var arena: AshenArena = ARENA.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	if not with_heroes:
		combat.starting_team.clear()
		arena.get_node("Tower").attack_radius = 1.0
		arena.get_node("Tower/Health").maximum = 10000
	combat.spawn_seed = SEED_VALUE
	root.add_child(arena)
	combat.set_physics_process(false)
	return arena


func _verify_geometry(arena: AshenArena, resolution: Vector2i) -> bool:
	var view := arena.get_visible_world_rect()
	var factor := minf(float(resolution.x) / REFERENCE.x, float(resolution.y) / REFERENCE.y)
	var stretch := root.get_final_transform()
	if root.size != resolution or arena.camera.zoom != Vector2.ONE \
			or stretch.get_scale().distance_to(Vector2.ONE * factor) > 0.003 * factor:
		return _fail("Escala da janela incorreta em %s: %s." % [resolution, stretch])
	if view.size.distance_to(Vector2(resolution) / factor) > 1.01 \
			or not view.get_center().is_equal_approx(arena.tower.global_position):
		return _fail("Enquadramento incorreto em %s: %s." % [resolution, view])
	if resolution.x * REFERENCE.y == resolution.y * REFERENCE.x and view != arena.combat_bounds:
		return _fail("A composição 16:9 divergiu em %s: %s." % [resolution, view])
	return true


func _verify_spawn_stream(arena: AshenArena, resolution: Vector2i) -> bool:
	var combat := arena.combat
	var enemies := combat.enemy_targets()
	var records: Array[Dictionary] = []
	var directions: Dictionary[Vector2, bool] = {}
	var types: Dictionary[Texture2D, bool] = {}
	var max_error := 0.0
	var max_speed := 0.0
	var min_distance := INF
	var max_distance := 0.0
	var positions := PackedVector2Array()
	var interval := combat.spawn_interval
	for tick in range(60 * 120):
		if tick == 60 * 40:
			combat.progress.mastery_points = RunProgress.LEVEL_TWO_THRESHOLD
			interval = combat.level_two_interval
		if tick == 60 * 81:
			combat.progress.mastery_points = RunProgress.BOSS_THRESHOLD
		combat.advance(STEP)
		if enemies.size() > records.size():
			var unit = enemies.back()
			var sprite: Rect2 = unit.get_sprite_rect()
			sprite.position += unit.global_position
			var relative: Vector2 = (unit.approach_entry - arena.combat_bounds.get_center()) / arena.combat_bounds.size
			var direction := Vector2(signf(relative.x), 0.0) if is_equal_approx(absf(relative.x), 0.5) \
				else Vector2(0.0, signf(relative.y))
			directions[direction] = true
			var texture: Texture2D = unit.visual_sprite().texture if unit is LightweightEnemy else unit.sprite.texture
			types[texture] = true
			var hp: float = unit.stats.max_hp if unit is LightweightEnemy else unit.health.maximum
			if sprite.intersects(arena.get_visible_world_rect().grow(arena.enemy_spawn_gap - 0.01)) \
				or unit.is_targetable():
				return _fail("Spawn no perímetro de combate ou interativo prematuramente em %s, #%d" % [resolution, unit.spawn_id])
			if hp != (20 if tick >= 60 * 81 else (3 if interval == combat.level_two_interval else 2)):
				return _fail("HP do inimigo depende da resolução ou da fase.")
			records.append({"tick": tick, "arrival": -1, "entry": unit.approach_entry,
				"origin": unit.approach_origin, "texture": texture, "hp": hp})
			var distance: float = unit.approach_origin.distance_to(unit.approach_entry)
			min_distance = minf(min_distance, distance)
			max_distance = maxf(max_distance, distance)
			positions.append(unit.global_position)
		for unit in enemies:
			var index: int = unit.spawn_id - 1
			var record := records[index]
			if record.arrival == -1:
				var speed := positions[index].distance_to(unit.global_position) / STEP
				max_speed = maxf(max_speed, speed)
				var travel_time: float = unit.approach_duration - CombatBoss.SPAWN_WAIT
				var normal_speed: float = unit.approach_origin.distance_to(unit.approach_entry) / travel_time
				if unit.approach_elapsed >= CombatBoss.SPAWN_WAIT + STEP and unit is CombatBoss and not unit.is_targetable() \
						and absf(speed - normal_speed) > 0.05:
					return _fail("Velocidade variável na aproximação de #%d: %s em vez de %s." %
						[unit.spawn_id, speed, normal_speed])
				positions[index] = unit.global_position
			if unit.is_targetable() and record.arrival == -1:
				record.arrival = tick
				var measured: float = (tick - record.tick) * STEP
				var error: float = absf(measured - unit.approach_duration) / unit.approach_duration
				max_error = maxf(max_error, error)
				var expected_layer := 8 if unit is CombatBoss else 2
				if (error > 0.05 and unit is CombatBoss) or unit.collision_layer != expected_layer \
						or unit.collision_mask != 15:
					return _fail("Chegada ou estado de colisão incorreto em %s, #%d" % [resolution, unit.spawn_id])
	if directions.size() != 4 or types.size() < 3 or combat.progress.boss_spawn_id == 0:
		return _fail("A amostra deve cobrir quatro direções, variedade de sprites e o chefe.")
	if resolution == REFERENCE:
		_baseline = records
	elif resolution.x * REFERENCE.y == resolution.y * REFERENCE.x and records != _baseline:
		return _fail("Seed, cadência, atributos ou tick de chegada divergiram em %s." % resolution)
	var minimum := INF
	var maximum := 0.0
	for record in records:
		var elapsed: float = (record.arrival - record.tick) * STEP
		if elapsed <= 0.0:
			return _fail("A amostra terminou antes de uma chegada em %s." % resolution)
		minimum = minf(minimum, elapsed)
		maximum = maxf(maximum, elapsed)
	print("MATRIZ %dx%d viewport=%s n=%d distancia=%.1f..%.1fpx chegada=%.3f..%.3fs quantizacao=%.2f%% pico=%.0fpx/s" % [
		resolution.x, resolution.y, Vector2i(arena.get_viewport_rect().size),
		records.size(), min_distance, max_distance, minimum, maximum, max_error * 100.0, max_speed])
	return true


func _verify_interfaces(resolution: Vector2i) -> bool:
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	await _layout()
	var menu: Control = game.get_node("SessionUI/Menu")
	if not _verify_controls(menu) or not await _rendered_edges("loja", resolution):
		return false
	menu._show_mastery()
	await _layout()
	if not _verify_controls(menu):
		return false
	menu._show_collection()
	await _layout()
	if not _verify_controls(menu):
		return false
	menu._show_mastery()
	var confirmation: ConfirmationDialog = menu.get_node("%RestartDialog")
	confirmation.popup_centered()
	await _layout()
	if not Rect2i(Vector2i.ZERO, Vector2i(root.get_visible_rect().size)).encloses(
		Rect2i(confirmation.position, confirmation.size)):
		return _fail("Confirmação de reinício cortada.")
	confirmation.hide()
	game.buy_offer(0)
	game.start_preparation(SEED_VALUE)
	game.open_pack(0)
	await _layout()
	var screen: Control = game.get_node("SessionUI/Screen")
	if not _verify_controls(screen) or not await _rendered_edges("preparacao", resolution):
		return false
	game.launch_combat()
	if not _verify_geometry(game.arena, resolution) or not _verify_fps_overlay(game.arena,
			game.arena.get_node("CombatFeedback/RunProgress")) or not await _rendered_edges("run", resolution):
		return false
	var hero: CombatHero = game.arena.combat.heroes_layer.get_child(0)
	var pickup := Vector2(0, -24)
	var drop := Vector2(140.25, 258.5)
	_pointer(game.arena, hero.global_position + pickup, true)
	_pointer(game.arena, drop + pickup, false)
	if not hero.global_position.is_equal_approx(drop):
		return _fail("Arraste na run perdeu a posição de mundo em %s." % resolution)
	_send_key(KEY_ESCAPE)
	await _layout()
	var pause: Control = game.get_node("SessionUI/Pause")
	if not pause.visible or not _verify_controls(pause) or not _verify_controls(game.arena.get_node("CombatFeedback")):
		return _fail("Pausa ou HUD fora do enquadramento.")
	if resolution == REFERENCE and not _verify_fps_overlay(game.arena, game.arena.get_node("CombatFeedback/RunProgress")):
		return false
	_send_key(KEY_ESCAPE)
	game.arena.tower.health.take_damage(game.arena.tower.health.current)
	await game.arena.tower.destruction_display.timeout
	await _layout()
	if not _verify_controls(screen):
		return false
	game.return_to_menu()
	game.open_hero_lab()
	var lab := game.hero_lab
	lab.demo()
	lab.set_paused(true)
	await _layout()
	if not _verify_geometry(lab.arena, resolution) or not _verify_controls(lab) \
			or not _verify_fps_overlay(lab.arena, lab._tabs.get_parent().get_parent()) \
			or not await _rendered_edges("hero-lab", resolution):
		return false
	if resolution == REFERENCE:
		_send_key(KEY_F3)
		lab.demo()
		lab.set_paused(true)
		if lab.arena.get_node("FPSOverlay").visible or lab.find_children("FPSOverlay", "CanvasLayer", true, false).size() != 1:
			return _fail("O reset do Lab duplicou o FPS ou descartou a visibilidade escolhida.")
		_send_key(KEY_F3)
	var subject := lab.selected
	lab.selected = null
	_pointer(lab.arena, subject.global_position + pickup, true)
	if lab.selected != subject:
		return _fail("Seleção no Hero Lab falhou em %s." % resolution)
	var lab_drop := Vector2(210.25, 110.5)
	lab._move()
	if resolution == REFERENCE:
		var before_resize := subject.global_position
		root.size = Vector2i(2560, 1080)
		await _layout()
		if not _verify_geometry(lab.arena, root.size) or not _verify_controls(lab):
			return false
		if lab.selected != subject or subject.global_position != before_resize:
			return _fail("O resize alterou a seleção ou a posição no Hero Lab.")
	_pointer(lab.arena, lab_drop, true)
	if not subject.global_position.is_equal_approx(lab_drop):
		return _fail("Reposicionamento no Hero Lab falhou em %s: %s." % [resolution, lab._notice.text])
	lab._survival()
	lab.set_paused(true)
	lab.combat.advance(lab.combat.spawn_interval)
	var enemy := lab.combat.lightweight_enemies.live_targets()[0]
	var silhouette := Rect2(enemy.global_position + enemy.get_sprite_rect().position, enemy.get_sprite_rect().size)
	if lab.arena.get_visible_world_rect().intersects(silhouette):
		return _fail("Survival Test gerou um inimigo dentro da câmera em %s." % resolution)
	game.free()
	if resolution == REFERENCE:
		root.size = resolution
	return true



func _verify_fps_overlay(arena: AshenArena, hud: Control) -> bool:
	var overlay: CanvasLayer = arena.get_node("FPSOverlay")
	var label: Label = overlay.get_node("Label")
	var bounds := label.get_global_rect()
	if not overlay.visible or label.mouse_filter != Control.MOUSE_FILTER_IGNORE \
			or not label.text.begins_with("FPS: ") or not label.text.trim_prefix("FPS: ").is_valid_int() \
			or not root.get_visible_rect().encloses(bounds) or bounds.intersects(hud.get_global_rect()):
		return _fail("Contador de FPS fora do enquadramento, sobre a HUD ou inválido.")
	_send_key(KEY_F3)
	if overlay.visible:
		return _fail("F3 deve ocultar o contador.")
	_send_key(KEY_F3)
	return overlay.visible or _fail("F3 deve reexibir o contador.")


func _verify_controls(node: Node) -> bool:
	var view := root.get_visible_rect().grow(1.0)
	for widget: Control in node.find_children("*", "Control", true, false):
		if not widget.is_visible_in_tree() or not (widget is Button or widget is Label):
			continue
		var parent := widget.get_parent()
		var bounds := widget.get_global_rect()
		while parent is Control:
			if parent.clip_contents:
				bounds = bounds.intersection(parent.get_global_rect())
			parent = parent.get_parent()
		if bounds.has_area() and not view.encloses(bounds):
			return _fail("Controle fora do viewport: %s %s" % [widget.get_path(), bounds])
	return true


func _verify_live_resize() -> bool:
	root.size = REFERENCE
	await _layout()
	var arena := _make_arena(true)
	var combat := arena.combat
	combat.advance(combat.spawn_interval)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	var hero: CombatHero = combat.heroes_layer.get_child(0)
	var enemy_position := enemy.global_position
	var hero_position := hero.global_position
	var duration := enemy.approach_duration
	var tower_hp := arena.tower.health.current
	var old_entry := enemy.approach_entry
	var pickup := Vector2(0, -24)
	var destination := Vector2(140, 258)
	_pointer(arena, hero_position + pickup, true)
	for resolution in [Vector2i(1536, 740), Vector2i(1080, 880), Vector2i(3440, 1440), Vector2i(5120, 1440)]:
		root.size = resolution
		await _layout()
		if enemy.global_position != enemy_position or hero.global_position != hero_position \
			or enemy.approach_duration != duration or enemy.approach_entry != old_entry \
			or combat.lightweight_enemies.count() != 1 or arena.tower.health.current != tower_hp:
			return _fail("O resize alterou o estado da run.")
	_pointer(arena, destination + pickup, false)
	if not hero.global_position.is_equal_approx(destination) or combat.reposition_remaining != 5.0:
		return _fail("O drag ativo não acompanhou a nova transformação.")
	combat.advance(duration)
	if not enemy.is_targetable() or not enemy.global_position.is_equal_approx(old_entry):
		return _fail("O resize alterou a chegada planejada.")
	if combat.check_drop(hero, Vector2(-500, 120)) != ArenaCombat.Drop.COOLDOWN:
		return _fail("O resize alterou a recarga do drop.")
	combat.reposition_remaining = 0.0
	if combat.check_drop(hero, Vector2(-500, 120)) != ArenaCombat.Drop.BOUNDS:
		return _fail("A periferia expandida permitiu posicionamento.")
	arena.free()
	return true


func _verify_window_modes() -> bool:
	root.size = REFERENCE
	await _layout()
	root.mode = Window.MODE_MAXIMIZED
	await _layout()
	if root.mode != Window.MODE_MAXIMIZED:
		return _fail("Maximização indisponível.")
	if not await _verify_interfaces(root.size):
		return false
	_send_key(KEY_F11)
	await _layout()
	if root.mode != Window.MODE_EXCLUSIVE_FULLSCREEN:
		return _fail("F11 não entrou em tela cheia.")
	var fullscreen_arena := _make_arena()
	if not _verify_geometry(fullscreen_arena, root.size) \
			or not await _rendered_edges("tela-cheia", root.size):
		return false
	fullscreen_arena.free()
	if not await _verify_interfaces(root.size):
		return false
	_send_key(KEY_F11)
	await _layout()
	if root.mode != Window.MODE_MAXIMIZED:
		return _fail("F11 não restaurou o modo maximizado.")
	root.mode = Window.MODE_WINDOWED
	await _layout()
	return root.mode == Window.MODE_WINDOWED or _fail("Restauração indisponível.")


func _verify_spawn_portal() -> bool:
	root.size = Vector2i(1920, 1080)
	await _layout()
	var arena := _make_arena()
	var combat := arena.combat
	combat.advance(combat.spawn_interval)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	var origin := enemy.global_position
	var sprite_rect := enemy.get_sprite_rect()
	sprite_rect.position += origin
	if arena.get_visible_world_rect().intersects(sprite_rect) or combat.visuals._spawn_portals.size() != 1 \
			or enemy.visual_sprite().modulate.a != 0.0:
		return _fail("O spawn fora da câmera precisa abrir um portal na posição do inimigo.")
	combat.advance(0.12)
	var portal: SkillVisuals.SpawnPortal = combat.visuals._spawn_portals[0]
	if portal.origin != origin.round() or enemy.global_position != origin \
			or enemy.visual_sprite().modulate.a <= 0.0 or enemy.visual_sprite().modulate.a >= 1.0 \
			or combat.visuals._portal_layer.z_index >= combat.enemies_layer.z_index:
		return _fail("O portal precisa revelar o inimigo parado e aparecer atrás dele.")
	if _graphical and not await _rendered_edges("portal", root.size):
		return false
	combat.advance(0.87)
	if enemy.global_position != origin or enemy.is_targetable():
		return _fail("O inimigo precisa esperar um segundo inteiro no ponto de spawn.")
	combat.advance(0.02)
	if enemy.global_position.is_equal_approx(origin):
		return _fail("O inimigo precisa começar a caminhar após a espera.")
	combat.advance(0.12)
	if not combat.visuals._spawn_portals.is_empty() or enemy.visual_sprite().modulate.a != 1.0:
		return _fail("O portal precisa se encerrar sozinho e restaurar a opacidade.")
	arena.free()
	return true


func _rendered_edges(phase: String, resolution: Vector2i) -> bool:
	if not _graphical:
		return true
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var size := resolution
	if frame.get_size() != size:
		return _fail("Alvo renderizado diferente da área útil: %s, esperado %s." % [frame.get_size(), size])
	for x in size.x:
		for y in [0, size.y - 1]:
			if _is_black(frame.get_pixel(x, y)):
				return _fail("Borda preta %s em %s (%d, %d)." % [phase, resolution, x, y])
	for y in size.y:
		for x in [0, size.x - 1]:
			if _is_black(frame.get_pixel(x, y)):
				return _fail("Borda preta %s em %s (%d, %d)." % [phase, resolution, x, y])
	if not _capture_dir.is_empty() and phase in ["run", "hero-lab", "tela-cheia"]:
		return frame.save_png(_capture_dir.path_join("%s-%dx%d.png" % [phase, resolution.x, resolution.y])) == OK
	return true


func _is_black(pixel: Color) -> bool:
	return pixel.r + pixel.g + pixel.b < 0.025


func _layout() -> void:
	await process_frame
	await process_frame


func _send_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event)


func _pointer(arena: AshenArena, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * (arena.get_canvas_transform() * point)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event)


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
