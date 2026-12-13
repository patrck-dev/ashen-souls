extends SceneTree

const ARENA := preload("res://scenes/arena.tscn")
const CONFIG: CrystalDropConfig = preload("res://data/crystals/drop.tres")
const SAMPLES := 100_000
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1600, 675)]


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	if not _test_probabilities():
		return
	for resolution in RESOLUTIONS:
		root.size = resolution
		var arena := _open_arena()
		await process_frame
		if not await _test_animation(arena, resolution):
			return
		arena.free()
	var arena := _open_arena()
	if not await _test_terminal(arena):
		return
	arena.free()
	arena = _open_arena()
	if not await _test_burst(arena):
		return
	print("GODOT_CRYSTALS_OK")
	quit()


func _test_probabilities() -> bool:
	var expected: Array[Vector4] = [
		Vector4(.908, .08, .01, .002), Vector4(.845, .12, .03, .005), Vector4(.78, .16, .05, .01),
		Vector4(.745, .18, .06, .015), Vector4(.71, .20, .07, .02), Vector4(.665, .22, .09, .025),
		Vector4(.63, .24, .10, .03), Vector4(.58, .26, .12, .04), Vector4(.53, .28, .14, .05),
		Vector4(.49, .30, .15, .06),
	]
	if CONFIG.values != PackedInt32Array([1, 2, 3, 5]) or CONFIG.color_chances.size() != 10:
		return _fail("Valores ou níveis do catálogo inválidos.")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41028
	for index in expected.size():
		var rates := expected[index]
		var colors := CONFIG.color_chances[index]
		var white := 1.0 - colors.x - colors.y - colors.z
		if colors.x < 0.0 or colors.y < 0.0 or colors.z < 0.0 or white < 0.0 \
			or not Vector4(white, colors.x, colors.y, colors.z).is_equal_approx(rates):
			return _fail("Probabilidades do nível %d divergem da tabela 1.1." % (index + 1))
		var counts := PackedInt32Array([0, 0, 0, 0])
		for _sample in range(SAMPLES):
			counts[CONFIG.kind_for(index + 1, rng.randf())] += 1
		for kind in range(4):
			var rate := rates[kind]
			var mean := rate * SAMPLES
			var deviation := sqrt(mean * (1.0 - rate))
			if absf(counts[kind] - mean) > 5.0 * deviation:
				return _fail("Nível %d, categoria %d fora da tolerância estatística." % [index + 1, kind])
		print("CRYSTAL_RATES nivel=%d branco=%d azul=%d rosa=%d amarelo=%d" %
			[index + 1, counts[0], counts[1], counts[2], counts[3]])
	return true


func _open_arena() -> AshenArena:
	var arena: AshenArena = ARENA.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	combat.starting_team = []
	combat.spawn_enabled = false
	combat.enemy_ai = false
	combat.tower_attack = false
	root.add_child(arena)
	combat.set_physics_process(false)
	combat.crystals.config = CONFIG.duplicate()
	return arena


func _test_animation(arena: AshenArena, resolution: Vector2i) -> bool:
	var combat := arena.combat
	var layer := combat.crystals
	var target := arena.tower.crystal_collect_point.global_position
	var old_enemy := combat.lightweight_enemies.spawn_diagnostic(target + Vector2(-130, 105), null, combat._next_spawn_id, combat.progress.level)
	var origins: Array[Vector2] = []
	for _index in range(4):
		combat.progress.collect_crystal(5)
	for chances: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3(0.0, 0.0, 1.0)]:
		var table := layer.config.color_chances.duplicate()
		table[0] = Vector3.ZERO
		table[1] = chances
		layer.config.color_chances = table
		var offset := Vector2(45 + layer.get_child_count() * 26, 110)
		var enemy := combat.lightweight_enemies.spawn_diagnostic(target + offset, null, combat._next_spawn_id, combat.progress.level)
		origins.append(enemy.global_position)
		enemy.take_damage(enemy.stats.max_hp)
		if enemy.spawn_level != 2 or enemy.take_damage(1) > 0.0:
			return _fail("Nível no spawn ou invalidação após a morte.")
	origins.append(old_enemy.global_position)
	old_enemy.take_damage(old_enemy.stats.max_hp)
	if old_enemy.spawn_level != 1 or layer.get_child_count() != 4 or combat.progress.enemy_kills != 4:
		return _fail("Cada inimigo deve render um único cristal com base no nível registrado no spawn.")
	var expected_kinds := [
		CrystalDropConfig.Kind.BLUE, CrystalDropConfig.Kind.PINK,
		CrystalDropConfig.Kind.YELLOW, CrystalDropConfig.Kind.WHITE,
	]
	for index in expected_kinds.size():
		var pickup: CrystalPickup = layer.get_child(index)
		if pickup.kind != expected_kinds[index] or pickup.texture != CrystalPickup.TEXTURES[pickup.kind] \
			or pickup.state != CrystalPickup.State.DROP or pickup.global_position != origins[index]:
			return _fail("Ordem, textura ou estado inicial do drop inválido.")
	var first: CrystalPickup = layer.get_child(0)
	var origin := first.global_position
	combat.advance(0.15)
	if first.global_position.y >= origin.y - 8.0:
		return _fail("O drop precisa desenhar um arco.")
	if not await _capture("drop", resolution):
		return false
	combat.advance(0.849)
	var landing := first.global_position
	if first.state != CrystalPickup.State.GROUND or not is_equal_approx(absf(landing.x - origin.x), layer.config.spread) \
		or combat.progress.collected_crystals != 4:
		return _fail("Antes de 1 s, o cristal precisa aguardar no chão após a dispersão, sem crédito.")
	combat.advance(0.001)
	if first.state != CrystalPickup.State.COLLECTING or not first.global_position.is_equal_approx(landing):
		return _fail("A viagem deve começar exatamente após 1 segundo simulado.")
	combat.advance(0.04)
	var step_one := first.global_position.distance_to(landing)
	var previous := first.global_position
	combat.advance(0.04)
	if first.global_position.distance_to(previous) <= step_one:
		return _fail("A interpolação precisa acelerar em direção à torre.")
	if not await _capture("voo", resolution):
		return false
	# Tempo de viagem maior para o amarelo, cuja baixa ocorreu mais longe da porta.
	var yellow: CrystalPickup = layer.get_child(2)
	if yellow._flight_time <= first._flight_time or layer.config.travel_time(0.0) != layer.config.min_travel_seconds \
		or layer.config.travel_time(2000.0) != layer.config.max_travel_seconds:
		return _fail("Tempo de voo deve usar distância e limites.")
	# Avança até cada chegada para verificar a cor dos quatro brilhos sem descartar o primeiro por tempo.
	var flight_times: Array[float] = []
	for pickup: CrystalPickup in layer.get_children():
		flight_times.append(pickup._flight_time)
	flight_times.sort()
	var elapsed := 0.08
	var flash_colors: Dictionary[int, bool] = {}
	for time in flight_times:
		combat.advance(time - elapsed)
		elapsed = time
		for kind in range(4):
			if layer._flashes[kind] > 0.0:
				flash_colors[kind] = true
	if flash_colors.size() != 4 or layer.to_global(layer._flash_position) != target \
		or yellow.global_position != target or first.visible or yellow.visible \
		or combat.progress.collected_crystals != 8 or combat.progress.mastery_points != 31:
		return _fail("A chegada à porta deve confirmar as quatro cores e os valores ponderados.")
	if not await _capture("absorcao", resolution):
		return false
	await process_frame
	return layer.get_child_count() == 0 or _fail("Cristais absorvidos devem sair da arena.")


func _test_terminal(arena: AshenArena) -> bool:
	var combat := arena.combat
	var progress := combat.progress
	var results: Array[RunResult] = []
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	var chances := combat.crystals.config.color_chances.duplicate()
	chances.fill(Vector3.ZERO)
	combat.crystals.config.color_chances = chances
	progress.collect_crystal(18)
	var far_point := arena.tower.global_position + Vector2(490, 200)
	combat.lightweight_enemies.spawn_diagnostic(far_point, null, combat._next_spawn_id, combat.progress.level).take_damage(999)
	combat.advance(1.1)
	var flying: CrystalPickup = combat.crystals.get_child(0)
	combat.lightweight_enemies.spawn_diagnostic(far_point, null, combat._next_spawn_id, combat.progress.level).take_damage(999)
	combat.advance(0.31)
	var grounded: CrystalPickup = combat.crystals.get_child(-1)
	if flying.state != CrystalPickup.State.COLLECTING or grounded.state != CrystalPickup.State.GROUND:
		return _fail("O fechamento precisa incluir um cristal em voo e um no chão.")
	arena.tower.health.take_damage(999)
	combat.advance(10.0)
	progress.resolve(false)
	await process_frame
	if results.size() != 1 or results[0].outcome != RunProgress.Outcome.DEFEAT \
		or results[0].level != 1 or results[0].mastery_points != 20 or progress.boss_spawn_id != 0 \
		or results[0].crystals != 3 or combat.crystals.get_child_count() != 0:
		return _fail("A derrota deve consolidar o lote uma vez, sem mudar o nível combatido.")
	return true


func _test_burst(arena: AshenArena) -> bool:
	var combat := arena.combat
	var counts := PackedInt32Array([0, 0, 0, 0])
	var expected_points := 0
	for index in range(100):
		var point := Vector2(index % 50 * 18 - 100, floori(index / 50.0) * 20 + 260)
		var enemy := combat.lightweight_enemies.spawn_diagnostic(point, null, combat._next_spawn_id, combat.progress.level)
		# Os níveis 4–10 só existem na tabela, então exercitamos o atributo diretamente.
		enemy.spawn_level = index % 10 + 1
		enemy.take_damage(999)
		combat._on_lightweight_enemy_died(enemy)
		if enemy.take_damage(999) > 0.0 or combat.crystals.get_child_count() != index + 1:
			return _fail("Cada baixa deve gerar exatamente um drop, mesmo com notificações repetidas.")
		var pickup: CrystalPickup = combat.crystals.get_child(index)
		counts[pickup.kind] += 1
		expected_points += CONFIG.values[pickup.kind]
	if combat.progress.enemy_kills != 100 or combat.progress.collected_crystals != 0:
		return _fail("As 100 baixas devem ser registradas antes da absorção.")
	if counts.has(0):
		return _fail("O lote de 100 baixas deve incluir as quatro cores da tabela 1.1.")
	combat.advance(1.1)
	var trails := 0
	for pickup: CrystalPickup in combat.crystals.get_children():
		trails += int(pickup._trail_visible)
	if trails != combat.crystals.config.max_trails:
		return _fail("O número de rastros no lote simultâneo deve respeitar o limite.")
	combat.advance(1.0)
	await process_frame
	if combat.crystals.get_child_count() != 0 or combat.progress.collected_crystals != 100 \
		or combat.progress.mastery_points != expected_points or combat.progress.level != 3:
		return _fail("Todos os cristais da baixa simultânea precisam ser creditados e liberados.")
	print("CRYSTAL_BURST baixas=100 cristais=100 branco=%d azul=%d rosa=%d amarelo=%d pontos=%d" %
		[counts[0], counts[1], counts[2], counts[3], expected_points])
	return true


func _capture(phase: String, resolution: Vector2i) -> bool:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--capture-dir")
	if index == -1:
		return true
	await process_frame
	await RenderingServer.frame_post_draw
	var path := args[index + 1].path_join("%s-%dx%d.png" % [phase, resolution.x, resolution.y])
	return root.get_texture().get_image().save_png(path) == OK or _fail("Falha ao capturar " + path)


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
