extends SceneTree

const CATALOG: PackPool = preload("res://data/packs/tier_pool.tres")
const ARENA := preload("res://scenes/arena.tscn")
const SESSION := preload("res://scenes/session.tscn")
const EXPECTED := {
	&"knight": [1, 25, 2, 75.0, 1.2, 40.0],
	&"archer": [1, 12, 2, 77.0, 1.2, 160.0],
	&"mage": [1, 12, 3, 60.0, 1.6, 140.0],
	&"assassin": [1, 16, 2, 75.0, 1.2 / 1.1, 40.0],
	&"guardian": [2, 40, 3, 75.0, 1.2, 40.0],
	&"barbarian": [2, 30, 4, 75.0, 1.2, 40.0],
	&"cleric": [2, 22, 3, 60.0, 1.6, 154.0],
	&"firemage": [2, 20, 4, 60.0, 1.6, 154.0],
	&"bard": [2, 22, 3, 60.0, 1.6, 154.0],
	&"paladin": [3, 50, 4, 75.0, 1.2, 40.0],
	&"lancer": [3, 35, 5, 82.5, 1.2, 40.0],
	&"druid": [3, 32, 4, 60.0, 1.6 / 1.1, 140.0],
	&"necromancer": [3, 25, 5, 60.0, 1.6, 154.0],
	&"alchemist": [3, 25, 4, 66.0, 1.6, 140.0],
}


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	if not _test_pools() or not await _test_classes() or not await _test_session():
		return
	print("GODOT_B02_B_OK")
	quit()


func _test_pools() -> bool:
	if CATALOG.classes.size() != EXPECTED.size():
		return _fail("O catálogo precisa refletir as 14 classes.")
	for pack in ShopStock.PACK_DEFINITIONS:
		var orders: Array[PackDefinition] = []
		orders.resize(20000)
		orders.fill(pack)
		var sets := CATALOG.draw_for_packs(550, orders)
		if sets.size() != orders.size():
			return _fail("Uma reserva deve produzir exatamente um herói.")
		var tier_counts: Array[int] = [0, 0, 0]
		var seen: Dictionary[Vector2i, bool] = {}
		for setup in sets:
			var config := setup.hero_class
			if not EXPECTED.has(config.id) or not pack.allows(config.id, setup.rarity):
				return _fail("Herói sorteado fora do catálogo.")
			tier_counts[config.tier - 1] += 1
			seen[Vector2i(CATALOG.classes.find(config), setup.rarity)] = true
		var repeat := CATALOG.draw_for_packs(550, [pack, pack, pack])
		if repeat.size() != 3:
			return _fail("O prefixo deve produzir três heróis.")
		for index in repeat.size():
			if repeat[index].hero_class != sets[index].hero_class or repeat[index].rarity != sets[index].rarity:
				return _fail("Mesma seed deve repetir o prefixo do sorteio.")
		for index in tier_counts.size():
			var measured := 100.0 * tier_counts[index] / sets.size()
			if absf(measured - pack.tier_weights[index]) > 1.5:
				return _fail("Frequência de tier fora da tolerância em " + pack.display_name)
		var eligible_classes := 0
		var variants := 0
		for config in CATALOG.classes:
			var expected := _expected_mask(pack.type, config.id, config.tier)
			if expected > 0:
				eligible_classes += 1
			for rarity in 3:
				var permitted := (expected & (1 << rarity)) != 0
				if pack.allows(config.id, rarity) != permitted:
					return _fail("Matriz incorreta em %s %s %d." % [pack.display_name, config.id, rarity])
				if permitted:
					variants += 1
		if eligible_classes != [6, 11, 14][pack.type] or variants != [16, 27, 29][pack.type] or seen.size() != variants:
			return _fail("Cardinalidade incorreta.")

		print("%s · 20000 amostras · %s" % [pack.display_name, tier_counts])

	var common := ShopStock.PACK_DEFINITIONS[0]
	var modified: PackDefinition = ShopStock.PACK_DEFINITIONS[2].duplicate()
	modified.tier_weights = PackedFloat32Array([0, 0, 100])
	var forced := CATALOG.draw_for_packs(2, [modified, modified, modified, modified, modified, modified])
	if forced.size() != 6:
		return _fail("O Tier 3 forçado deve produzir os seis heróis.")
	for setup in forced:
		if setup.hero_class.tier != 3:
			return _fail("Um tier com peso zero não pode ser sorteado.")
	var partial := PackPool.new()
	partial.classes = [CATALOG.classes[0]]
	if not partial.draw_for_packs(1, [modified]).is_empty():
		return _fail("Peso positivo exige pool elegível.")
	modified.tier_weights = PackedFloat32Array([100, 0, 0])
	modified.eligibility = {&"knight": 4}
	var duplicates := partial.draw_for_packs(1, [modified, modified])
	if duplicates.size() != 2 or duplicates[0] == duplicates[1] or duplicates[0].hero_class != duplicates[1].hero_class:
		return _fail("Classes repetidas em pacotes distintos devem criar loadouts independentes.")
	partial.classes.append(CATALOG.classes[0])
	if not partial.draw_for_packs(1, [common]).is_empty():
		return _fail("O pool deve rejeitar IDs de classe duplicados.")
	modified.tier_weights = PackedFloat32Array([-1, 1, 100])
	if not CATALOG.draw_for_packs(1, [modified]).is_empty():
		return _fail("Peso negativo deve invalidar o sorteio.")
	modified.tier_weights = PackedFloat32Array([80, 10, 1])
	if not CATALOG.draw_for_packs(1, [modified]).is_empty():
		return _fail("A soma dos pesos deve ser 100%.")
	return true


func _test_classes() -> bool:
	for tier in range(1, 4):
		var arena: AshenArena = ARENA.instantiate()
		var team: Array[HeroLoadout] = []
		for config in CATALOG.classes:
			if config.tier == tier:
				var setup := HeroLoadout.new()
				setup.hero_class = config
				team.append(setup)
		var combat: ArenaCombat = arena.get_node("Combat")
		combat.starting_team = team
		root.add_child(arena)
		combat.set_physics_process(false)
		if combat.heroes_layer.get_child_count() != team.size():
			return _fail("O tier não instanciou todos os seus heróis.")
		var occupied: Array[Rect2] = []
		for hero: CombatHero in combat.heroes_layer.get_children():
			var setup := hero.loadout
			var config := setup.hero_class
			var values: Array = EXPECTED[config.id]
			if (
				config.tier != values[0] or hero.health.current != values[1] or setup.attack_damage != values[2]
				or not is_equal_approx(setup.move_speed, values[3])
				or not is_equal_approx(setup.attack_interval, values[4])
				or not is_equal_approx(setup.attack_reach, values[5])
			):
				return _fail("Atributos incorretos em " + String(config.id))
			var portrait := config.texture as AtlasTexture
			if hero.sprite.texture != config.animation.frame_texture(HeroAnimation.Pose.IDLE, 0) \
					or portrait == null \
					or portrait.get_size() != Vector2(64, 64):
				return _fail("Quadro inicial ou retrato incorreto em " + String(config.id))
			var rect := hero.get_sprite_rect()
			rect.position += hero.position
			for other in occupied:
				if rect.intersects(other):
					return _fail("Heróis sobrepostos nos pontos iniciais.")
			occupied.append(rect)
		arena.queue_free()
		await process_frame
	return true


func _test_session() -> bool:
	var session: GameSession = SESSION.instantiate()
	session.save_path = ""
	root.add_child(session)
	await process_frame
	if session.pack_pool != CATALOG:
		return _fail("A sessão principal deve usar o catálogo de 14 classes.")
	var pack := ShopStock.PACK_DEFINITIONS[1]
	session.mastery_crystals = 10
	session.buy_upgrade(&"capacity_1")
	session.buy_upgrade(&"offer_1")
	var seed := _seed_for(pack, &"firemage")
	if seed < 0 or not session.buy_offer(2) or not session.start_preparation(seed) or not session.open_pack(0):
		return _fail("A compra real deve alimentar a abertura do pool de teste.")
	var setup := session.revealed_pack(0)
	if setup.hero_class.id != &"firemage" or session.open_pack(0) or session.shop.coins != 2:
		return _fail("Abertura deve revelar um único Firemage para esta seed.")
	session.return_to_menu()
	if not session.start_preparation(seed + 1) or session.revealed_pack(0) != setup:
		return _fail("Voltar da preparação deve manter o herói da reserva.")
	await process_frame
	if not await _capture("ashen-souls-b02-b-firemage.png"):
		return false
	if not session.launch_combat() or session.shop.reservation_count() != 0:
		return _fail("Iniciar combate precisa consumir a reserva uma vez.")
	var combat := session.arena.combat
	combat.set_physics_process(false)
	var hero: CombatHero = combat.heroes_layer.get_child(0)
	if hero.loadout.hero_class != setup.hero_class or hero.loadout.rarity != setup.rarity or hero.health.maximum != 20 + setup.rarity:
		return _fail("O herói sorteado deve chegar ao combate com seus atributos.")
	var origin := hero.global_position
	hero.move_on_ground(origin + Vector2(-12, 0), 12.0)
	hero.move_on_ground(origin + Vector2(-12, 12), 12.0)
	hero.move_on_ground(hero.global_position, 12.0)
	if hero.global_position != origin + Vector2(-12, 12) or not hero.sprite.flip_h:
		return _fail("O sprite deve mover e manter o último lado durante o eixo vertical e a pausa.")
	hero.move_on_ground(origin + Vector2(0, 12), 12.0)
	if hero.sprite.flip_h:
		return _fail("O deslocamento à direita deve atualizar o espelhamento.")
	combat.advance(combat.spawn_interval)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	enemy.advance_approach(enemy.approach_duration, -1.0)
	enemy.global_position = hero.global_position + Vector2(0, 146)
	combat.advance(0.0)
	var hit := false
	for projectile: CombatProjectile in combat.projectiles_layer.get_children():
		if projectile.source == hero:
			hit = projectile.magic and projectile.damage == 4 + setup.rarity
	if not hit:
		return _fail("Firemage precisa usar o alcance de 154 px e o dano 4 no projétil.")
	if not await _capture("ashen-souls-b02-b-combate.png"):
		return false
	var deaths: Array[int] = []
	combat.hero_defeated.connect(func(id: int) -> void: deaths.append(id))
	hero.health.take_damage(hero.health.current)
	if hero.health.take_damage(1) or hero.visible or hero.collision_layer != 0 or deaths != [hero.spawn_id]:
		return _fail("O herói de tier deve sair imediatamente e emitir a morte uma vez.")
	session.arena.tower.health.take_damage(session.arena.tower.health.current)
	await session.arena.tower.destruction_display.timeout
	session.return_to_menu()
	if session.phase != GameSession.Phase.MENU or session.shop.coins != 7:
		return _fail("A run com configuração de teste precisa retornar à loja.")
	print("Sessão principal · Rare, seed %d · Firemage Tier 2" % seed)
	return true


func _seed_for(pack: PackDefinition, hero_id: StringName) -> int:
	for seed_value in 4096:
		var setup := CATALOG.draw_for_packs(seed_value, [pack])
		if not setup.is_empty() and setup[0].hero_class.id == hero_id:
			return seed_value
	return -1


func _capture(filename: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-dir":
		return true
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(args[1].path_join(filename)) == OK or _fail("Falha na captura.")


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false

func _expected_mask(kind: PackDefinition.Type, id: StringName, tier: int) -> int:
	if tier == 1:
		return [7, 6, 4][kind]
	if tier == 2:
		return [3 if id in [&"guardian", &"barbarian"] else 0, 7, 6][kind]
	return [0, 3 if id in [&"paladin", &"druid"] else 0, 7][kind]
