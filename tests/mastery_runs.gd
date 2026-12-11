extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const SEEDS := [4039292340, 26, 88, 704, 158, 40, 11, 79, 3, 100]
const PATHS := {
	"Economia": ["capacity_1", "capacity_2", "offer_1", "offer_2", "capacity_3", "offer_3", "capacity_4", "offer_4"],
	"Torre": ["capacity_1", "tower_atk", "tower_hp", "tower_atk_spd"],
	"Heróis": ["capacity_1", "heroes_atk", "heroes_move", "heroes_hp", "heroes_reach", "heroes_projectile_speed"],
	"Reposicionamento": ["capacity_1", "heroes_atk", "drag_1", "drag_2", "drag_3", "drag_4"],
}

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var hero_masteries := "--hero-masteries" in OS.get_cmdline_user_args()
	var paths := ["Economia", "Torre", "Heróis"] if hero_masteries else PATHS.keys()
	for path: String in paths:
		var game: GameSession = SESSION.instantiate()
		game.save_path = ""
		root.add_child(game)
		for index in SEEDS.size():
			var coins := game.shop.coins
			for slot in game.shop.offer_count():
				game.buy_offer(slot)
			var spent := coins - game.shop.coins
			if not game.start_preparation(SEEDS[index]):
				push_error("Falha na preparação do perfil " + path)
				quit(1)
				return
			var team := PackedStringArray()
			for slot in game.prepared_pack_count():
				game.open_pack(slot)
				team.append(String(game.revealed_pack(slot).hero_class.id))
			game.launch_combat()
			var combat := game.arena.combat
			combat.set_physics_process(false)
			var drops := 0
			for frame in 14400:
				if game.result:
					break
				if path == "Reposicionamento" and game.mastery.owns(&"drag_1") and frame % 6 == 0 and combat.reposition_remaining <= 0.0:
					drops += int(_defend_tower(combat))
				combat.advance(1.0 / 60.0)
				if frame % 60 == 0:
					await process_frame
			var result := game.result
			if not result:
				push_error("Run sem resultado.")
				quit(1)
				return
			game.return_to_menu()
			var purchases := PackedStringArray()
			if hero_masteries and path == "Heróis":
				purchases = _buy_hero_masteries(game)
			var purchase := "—"
			for id: String in ([] if hero_masteries and path == "Heróis" else PATHS[path]):
				if game.mastery.owns(id):
					continue
				if game.buy_upgrade(id):
					purchase = id
				break
			if hero_masteries:
				print("HERO_PACING|%s|%d|%d|%.2f|%d|%d|%d|%s|%s|%d" % [path, index + 1, SEEDS[index],
					result.elapsed_seconds, result.enemy_kills, result.level, result.mastery_awarded, ", ".join(team),
					", ".join(purchases) if not purchases.is_empty() else purchase, game.mastery_crystals])
				continue
			print("RUN|%s|%d|%d|%.2f|%d|%d|%s|%s|%d|%s|%d|%d" % [path, index + 1, SEEDS[index],
				result.elapsed_seconds, result.level, spent, ", ".join(team),
				"Boss derrotado" if result.boss_defeated else "Torre destruída",
				result.mastery_awarded, purchase, game.mastery_crystals, drops])
			if index < 2 and purchase == "—":
				push_error("A run não financiou a progressão inicial.")
				quit(1)
				return
		game.queue_free()
		await process_frame
	print("GODOT_MASTERY_RUNS_OK")
	quit()


func _defend_tower(combat: ArenaCombat) -> bool:
	var tower := combat.arena.tower.global_position
	var closest: CombatEnemy
	for enemy: CombatEnemy in combat.enemies_layer.get_children():
		if not closest or enemy.global_position.distance_to(tower) < closest.global_position.distance_to(tower):
			closest = enemy
	if not closest:
		return false
	var destination := tower + tower.direction_to(closest.global_position) * 112.0
	for hero: CombatHero in combat.heroes_layer.get_children():
		if destination.distance_to(hero.global_position) > 40.0 and combat.try_reposition(hero, destination) == ArenaCombat.Drop.READY:
			return true
	return false

func _buy_hero_masteries(game: GameSession) -> PackedStringArray:
	var purchases := PackedStringArray()
	for id: StringName in [&"capacity_1", &"heroes_atk"]:
		if game.buy_upgrade(id):
			purchases.append(id)
	for order in range(1, 5):
		for node in game.mastery.catalog.upgrades:
			if node.hero_order == order and game.buy_upgrade(node.id):
				purchases.append(node.id)
	return purchases
