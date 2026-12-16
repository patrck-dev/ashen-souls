extends "res://tools/playtest_p04.gd"

const Capture := preload("res://scripts/combat/lab_performance_capture.gd")
const SESSION := preload("res://scenes/session.tscn")


func _open_slice() -> void:
	super()
	if not _check(SoulContractProfile.has_isolated_root(), "Isolated profile is required."):
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await process_frame
	var profile_before := _profile.snapshot()
	_open_lab()
	var lab: HeroLab
	for child in root.get_children():
		if child is HeroLab:
			lab = child
	if not _check(lab != null, "Hero Lab opens."):
		return
	await process_frame
	var idle := Capture.snapshot(lab.combat)
	var old_tower_attack := lab._tower_attack.button_pressed
	var old_tower_safe := lab._tower_safe.button_pressed
	lab._start_horde_capture()
	if not _check(lab._horde_capture != null and lab.combat.lightweight_enemies.count() == 300
			and lab.combat.living_heroes().size() == 10, "Diagnostic population starts at 300+10."):
		return
	var combat := lab.combat
	var enemy := combat.lightweight_enemies.live_targets()[0]
	var tower := lab.arena.tower
	var point := tower.global_position + Vector2(180, 130)
	var druid := HeroSkill.for_class(&"druid")
	combat.skills.persistent_areas.add(point, druid, 1.0, 0)
	combat.visuals.add_effect(&"area", druid, point, point, 20.0)
	var dart := combat._fire_projectile(tower, point, enemy, 1.0, 1.0)
	var necromancer: CombatHero
	for hero: CombatHero in combat.living_heroes():
		if hero.loadout.hero_class.id == &"necromancer":
			necromancer = hero
	var summon_setup := SoulRecruitment.new().loadout_for(&"knight")
	var summon := combat.add_hero(summon_setup, point, necromancer.spawn_id)
	summon.life_remaining = 12.0
	summon.life_maximum = 12.0
	enemy.take_damage(enemy.current_hp())
	var loaded := Capture.snapshot(combat)
	if not _check(loaded.common_count == 299 and loaded.ashes > 0 and loaded.enemy_fades > 0
		and loaded.combat_cues > 0 and loaded.projectiles > 0 and loaded.persistent_areas > 0
		and loaded.summons > 0, "All cleanup categories were present before reset."):
		return
	await lab._reset_after_capture()
	var clean := Capture.snapshot(lab.combat)
	print("P145_CLEANUP ", JSON.stringify({"idle": idle, "loaded": loaded, "reset": clean}))
	if not _check(not is_instance_valid(combat) and not is_instance_valid(dart) and not is_instance_valid(summon)
		and clean.common_count == 0 and clean.recruited_count == 0 and clean.summons == 0
		and clean.ashes == 0 and clean.enemy_fades == 0 and clean.combat_cues == 0
		and clean.projectiles == 0 and clean.persistent_areas == 0 and clean.orphan_nodes == idle.orphan_nodes
		and not lab.combat.diagnostic_ashes and not lab.combat.lightweight_respawn
		and lab.arena.tower.health.diagnostic_hp_floor == 0.0,
		"Reset frees previous combat, its effects and diagnostic rules."):
		return
	if not _check(lab._tower_attack.button_pressed == old_tower_attack
		and lab._tower_safe.button_pressed == old_tower_safe, "Leaving the capture restores normal Lab controls."):
		return
	lab.closed.emit()
	await process_frame
	if not _check(not is_instance_valid(lab) and _home.visible and _profile.snapshot() == profile_before,
		"Exiting Lab returns to the Sanctuary without progress."):
		return
	if not _check(_profile.buy(0) and _profile.prepare(704), "A normal isolated reservation prepares."):
		return
	_prepare_team()
	_battle()
	combat = _arena.combat
	if not _check(combat.running and not combat.diagnostic_ashes and not combat.lightweight_respawn
		and _arena.tower.health.diagnostic_hp_floor == 0.0 and combat.living_heroes().size() == 1
		and is_equal_approx(combat.soul_choices.threshold, 10.0) and combat.soul_choices.increment == 8,
		"Normal journey begins with approved rules after the Lab."):
		return
	var paid := _profile.snapshot()
	_toggle_pause()
	_abandon_journey()
	var reloaded := SoulContractProfile.new()
	if not _check(_home.visible and reloaded.open("default") and reloaded.snapshot() == paid,
		"Abandonment preserves the paid reservation and grants no progress."):
		return
	var game: GameSession = SESSION.instantiate()
	# Exercise the production entry points in memory within the disposable process.
	game.save_path = ""
	root.add_child(game)
	if not _check(game.buy_offer(0) and game.start_preparation(704) and game.open_pack(0)
		and game.launch_combat(), "Production entry points start combat."):
		return
	combat = game.arena.combat
	combat.set_physics_process(false)
	if not _check(combat.session_context() == ArenaCombat.Context.RUN and not combat.lightweight_respawn
		and not combat.diagnostic_ashes and game.arena.tower.health.diagnostic_hp_floor == 0.0,
		"Production starts without benchmark rules."):
		return
	combat.living_heroes()[0].health.take_damage(10000.0)
	combat.advance(0.0)
	if not _check(combat.living_heroes().is_empty(), "Production does not replace a dead recruit."):
		return
	game.arena.tower.health.take_damage(10000.0)
	await game.arena.tower.destruction_display.timeout
	if not _check(game.result != null and game.result.outcome == RunProgress.Outcome.DEFEAT,
		"Production tower can die and resolves a defeat."):
		return
	print("GODOT_P145_BOUNDARIES_OK")
	quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
