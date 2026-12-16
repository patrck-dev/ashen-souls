extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const COMMON := preload("res://data/packs/common.tres")
const Enemy := preload("res://scripts/combat/lightweight_enemy.gd")
const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")
const STEP := 1.0 / 60.0
const ARCANE := &"hero.mage.lingering_magic"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_catalog()
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	var ids: Array[StringName] = [&"capacity_1", &"heroes_atk", &"hero.mage.arcane_knowledge",
		&"hero.mage.mana_flow", ARCANE, &"hero.mage.arcane_empowerment"]
	var snapshot := game._snapshot()
	var saved_mastery := MasteryProgress.new(game.mastery.catalog)
	assert(saved_mastery.restore_acquired(ids))
	var saved_shop := ShopStock.new()
	saved_shop.apply_mastery(saved_mastery)
	snapshot.acquired = ids
	snapshot.mastery = 17
	snapshot.coins = saved_shop.coins
	game.save_path = "user://e11-fixture-%d.json" % OS.get_process_id()
	assert(ProgressSave.store(game.save_path, snapshot) == OK)
	game._load_progress()
	assert(game.mastery.owns(ARCANE) and game.mastery_crystals == 17 and not game.buy_upgrade(ARCANE))
	var previous_save := FileAccess.get_file_as_string(game.save_path)
	game.open_hero_lab()
	var lab := game.hero_lab
	var first_combat := lab.combat
	assert(lab.session_context() == ArenaCombat.Context.HERO_LAB and not first_combat.allows_profile_progress())
	lab.set_paused(true)
	lab._lightweight_collisions.button_pressed = true
	lab._lightweight_congestion.button_pressed = true
	lab._start_enemy_foundation(100)
	lab.set_paused(true)
	var stress = lab._foundation
	assert(first_combat.session_context() == ArenaCombat.Context.INACTIVE)
	assert(lab.session_context() == ArenaCombat.Context.DIAGNOSTIC)
	assert(stress.count() > 0 and stress.enemy_group().congestion_aware)
	var victim: Enemy = stress.enemy_group().live_targets()[0]
	assert(victim.species == CATALOG.lightweight_pool[0])
	var drops: int = stress.active_crystals()
	assert(victim.take_damage(999) > 0.0 and victim.take_damage(999) == 0.0)
	assert(not victim.is_targetable() and victim.collision_layer == 0)
	assert(stress.active_crystals() == drops + 1 and stress.active_fades() == 1)
	assert(victim.visual_sprite().frame == Enemy.Frame.DEAD)
	stress.automatic_respawn = true
	stress.advance(0.31)
	assert(stress.active_fades() == 0 and stress.count() == 100)
	lab.reset()
	lab._start_minimal_benchmark(100, 0)
	assert(lab.session_context() == ArenaCombat.Context.DIAGNOSTIC)
	lab.reset()
	assert(lab.session_context() == ArenaCombat.Context.HERO_LAB)
	lab._start_lightweight_combat(100)
	lab.set_paused(true)
	assert(lab.combat.lightweight_enemies.count() > 0)
	var combat := lab.combat
	assert(combat.session_context() == ArenaCombat.Context.DIAGNOSTIC and not combat.allows_profile_progress())
	combat.clear_enemies()
	combat.hero_ai = false
	combat.enemy_ai = false
	var group := combat.lightweight_enemies
	group.common_collisions = false
	var p := lab.arena.tower.global_position + Vector2(190, 100)
	var enemy: Enemy = group.spawn_diagnostic(p, null, combat._next_spawn_id)
	var blocker: Enemy = group.spawn_diagnostic(p + Vector2(14.0, 0), null, combat._next_spawn_id)
	assert(combat.enemy_targets().size() == 2)
	group.common_collisions = true
	await physics_frame
	assert(enemy.get_collision_mask_value(2) and group.congestion_aware)
	for tick in 3:
		enemy.advance(Vector2.RIGHT, STEP, 40.0, tick * STEP)
	assert(enemy.locomotion == Enemy.Locomotion.BLOCKED)
	assert(not enemy.advance(Vector2.RIGHT, STEP, 40.0, 0.10))
	blocker.take_damage(999)
	assert(combat.progress.species_kill_snapshot().is_empty())
	assert(enemy.advance(Vector2.RIGHT, STEP, 40.0, 0.30))
	assert(enemy.locomotion == Enemy.Locomotion.MOVING and enemy.global_position.x > p.x)
	assert(absf(enemy.visual_sprite().rotation) <= deg_to_rad(3.0))
	combat.clear_enemies()
	assert(combat.enemy_targets().is_empty())
	var druid_setup := HeroLoadout.new()
	druid_setup.hero_class = game.pack_pool.find_class(&"druid")
	var druid := combat.add_hero(druid_setup, p)
	var boss := combat.add_boss(p + Vector2(60, 0))
	assert(boss.species == CATALOG.provisional_boss)
	assert(boss.get_collision_layer_value(4) and not boss.get_collision_layer_value(2))
	assert(combat.skills.cast(druid, combat, true))
	combat.advance(druid.time_to_action_hit())
	assert(not boss.statuses.has(&"grasp") and combat.skills.persistent_areas.active.size() == 4)
	var after_impact := boss.health.current
	combat.advance(druid.skill.tick_interval)
	assert(is_equal_approx(after_impact - boss.health.current, druid.effective_attack() * druid.skill.secondary))
	var cleric_setup := HeroLoadout.new()
	cleric_setup.hero_class = game.pack_pool.find_class(&"cleric")
	var cleric := combat.add_hero(cleric_setup, p + Vector2(0, 24))
	druid.health.current *= 0.5
	var wounded := druid.health.current
	assert(combat.skills.cast(cleric, combat, true))
	combat.advance(cleric.time_to_action_hit())
	assert(druid.health.current > wounded and druid.statuses.has(&"blessing"))
	var necro_setup := HeroLoadout.new()
	necro_setup.hero_class = game.pack_pool.find_class(&"necromancer")
	var necro := combat.add_hero(necro_setup, p + Vector2(-40, 0))
	assert(combat.skills.cast(necro, combat, true))
	combat.advance(necro.time_to_action_hit())
	var summon: CombatHero = combat._heroes.back()
	assert(summon.summoner_id == necro.spawn_id and combat._lightweight_allies.has(summon))
	lab._survival()
	lab.set_paused(true)
	assert(lab.combat.lab_survival and lab.combat.lightweight_enemies.common_collisions)
	assert(lab.session_context() == ArenaCombat.Context.HERO_LAB and not lab.combat.allows_profile_progress())
	var time := lab.combat.elapsed_seconds
	lab._advance_lab_step()
	assert(is_equal_approx(lab.combat.elapsed_seconds - time, STEP))
	lab.combat.advance(lab.combat.spawn_interval)
	assert(lab.combat.lightweight_enemies.count() == 1)
	var survivor_enemy := lab.combat.lightweight_enemies.live_targets()[0]
	survivor_enemy.approaching = false
	survivor_enemy.take_damage(999)
	assert(lab.combat.progress.enemy_kills == 1 and lab.combat.progress.species_kill_snapshot().is_empty())
	game._close_hero_lab()
	assert(lab.session_context() == ArenaCombat.Context.INACTIVE)
	assert(FileAccess.get_file_as_string(game.save_path) == previous_save)

	var packs: Array[PackDefinition] = [COMMON]
	var seed_value := -1
	for candidate in 100:
		if game.pack_pool.draw_for_packs(candidate, packs)[0].hero_class.id == &"mage":
			seed_value = candidate
			break
	assert(seed_value >= 0 and game.buy_offer(0) and game.start_preparation(seed_value))
	assert(game.arena.combat.session_context() == ArenaCombat.Context.INACTIVE)
	assert(game.open_pack(0) and game.launch_combat())
	combat = game.arena.combat
	assert(combat.session_context() == ArenaCombat.Context.RUN and combat.allows_profile_progress())
	combat.set_physics_process(false)
	assert(combat.lightweight_enemies.sheet_count() == 30)
	assert(combat.lightweight_enemies.common_collisions and combat.lightweight_enemies.congestion_aware)
	assert(is_equal_approx(combat._heroes[0].skill.damage, 1.90))
	assert(is_equal_approx(combat._heroes[0].skill.attack_reach(combat._heroes[0].loadout),
		combat._heroes[0].effective_reach() * 1.10))
	combat.advance(combat.spawn_interval)
	enemy = combat.lightweight_enemies.live_targets()[0]
	var spawn_rng := RandomNumberGenerator.new()
	spawn_rng.seed = seed_value
	assert(enemy.species == CATALOG.lightweight_pool[spawn_rng.randi_range(0, 29)])
	assert(enemy.approaching and not enemy.is_targetable())
	assert(not game.arena.get_visible_world_rect().intersects(
		Rect2(enemy.global_position + enemy.get_sprite_rect().position, enemy.get_sprite_rect().size)))
	game.arena.tower.health.take_damage(999)
	assert(combat.session_context() == ArenaCombat.Context.INACTIVE and not combat.allows_profile_progress())
	print("GODOT_ENEMY_AI_OK")
	game.queue_free()
	await process_frame
	quit()


func _check_catalog() -> void:
	assert(CATALOG.lightweight_pool.size() == 30 and CATALOG.planned_bosses.size() == 9)
	var ids: Dictionary[StringName, bool] = {}
	var paths := PackedStringArray()
	for species in CATALOG.lightweight_pool:
		assert(species.kind == EnemySpecies.Kind.COMMON and species.runtime == EnemySpecies.Runtime.LIGHTWEIGHT_E11)
		assert(species.legacy_sheet.get_size() == Vector2(160, 160))
		paths.append(species.legacy_sheet.resource_path.get_file())
	for species in CATALOG.planned_bosses:
		assert(species.kind == EnemySpecies.Kind.BOSS and species.runtime == EnemySpecies.Runtime.CATALOG_ONLY)
	var entries := CATALOG.lightweight_pool + CATALOG.planned_bosses + [CATALOG.provisional_boss]
	for species in entries:
		assert(not species.id.is_empty() and not ids.has(species.id))
		ids[species.id] = true
	var legacy_paths := ResourceLoader.list_directory("res://assets/runtime/enemies/")
	var pngs := PackedStringArray()
	for path in legacy_paths:
		if path.get_extension() == "png":
			pngs.append(path)
	pngs.sort()
	assert(paths == pngs)
