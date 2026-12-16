extends "res://tests/greater_bosses.gd"

const DemonLord := preload("res://scripts/combat/demon_lord_spec.gd")


func _run() -> void:
	_targets_and_basics()
	_spells()
	_terminal_cancel()
	_lab_selection()
	if not _failed:
		print("GODOT_DEMON_LORD_OK")
	quit(1 if _failed else 0)


func _add_demon(arena: AshenArena, point := Vector2(495, 330)) -> CombatBoss:
	var combat := arena.combat
	return combat.add_boss(point, DemonLord.make(combat.boss_config))


func _targets_and_basics() -> void:
	var arena := _arena()
	var boss := _add_demon(arena)
	var tower := arena.tower
	var footprint := tower.get_footprint()
	var heroes := arena.combat.living_heroes()
	_check(boss.species.id == DemonLord.ID and boss.health.maximum == 200 and boss._stats.attack_damage == 3.5
		and boss._stats.move_speed == 35.0 and boss._stats.attack_interval == 1.5
		and boss._stats.attack_reach == 56.0 and boss.sprite.texture == DemonLord.IDLE[0], "official stats and sprite")
	heroes[0].global_position = boss.global_position + Vector2(250, 0)
	heroes[1].global_position = boss.global_position + Vector2(270, 0)
	heroes[2].global_position = boss.global_position + Vector2(15, 0)
	heroes[2].summoner_id = 987
	boss.advance(0.0, tower, footprint, heroes)
	_check(boss.get_target(tower) == heroes[0], "nearest recruited hero beyond legacy detection range")
	heroes[1].global_position = boss.global_position - Vector2(56, 0)
	boss.advance(0.0, tower, footprint, heroes)
	_check(boss.get_target(tower) == heroes[1] and heroes[1].health.current == 76.5
		and heroes[2].health.current == 80.0 and boss.sprite.texture == DemonLord.ATTACK[0],
		"swaps immediately and hits a recruited hero at 56 px")
	boss.advance(1.49, tower, footprint, heroes)
	_near(heroes[1].health.current, 76.5, "no basic damage before interval")
	boss.advance(0.01, tower, footprint, heroes)
	_near(heroes[1].health.current, 73.0, "basic damage repeats after 1.5 s")
	heroes[1].health.take_damage(1000.0)
	boss.advance(0.0, tower, footprint, heroes)
	_check(boss.get_target(tower) == heroes[0], "does not chase dead hero")
	heroes[0].health.take_damage(1000.0)
	boss.global_position = footprint.position - Vector2(56, 0)
	var tower_hp := tower.health.current
	boss.advance(1.5, tower, footprint, heroes)
	_check(boss.get_target(tower) == tower and boss.state == CombatBoss.State.ATTACK_TOWER,
		"tower becomes target when only a summon remains")
	_near(tower.health.current, tower_hp - 3.5, "tower takes basic damage")
	heroes[2].summoner_id = 0
	heroes[2].global_position = boss.global_position + Vector2(0, 40)
	boss.advance(0.0, tower, footprint, heroes)
	_check(boss.get_target(tower) == heroes[2], "new recruited hero displaces tower target")
	arena.free()


func _spells() -> void:
	var arena := _arena()
	var combat := arena.combat
	var boss := _add_demon(arena)
	var heroes := combat.living_heroes()
	var spell := boss.special
	var tower_hp := arena.tower.health.current
	var random := RandomNumberGenerator.new()
	random.seed = 42
	spell.seed_random(42)
	var bounds := boss.special_bounds
	var expected := Vector2(random.randf_range(bounds.position.x, bounds.end.x),
		random.randf_range(bounds.position.y, bounds.end.y))
	_check(spell.cooldowns == PackedFloat64Array([10, 12]), "two initially full cooldowns")
	spell.advance(boss, 10.0, heroes)
	_check(spell.phase == Phase.WARNING and spell.remaining == 1.5 and spell.spec.radius == 128.0
		and spell.centers == PackedVector2Array([expected]) and bounds.has_point(expected), "meteor samples the arena once")
	heroes[0].global_position = expected + Vector2(128, 0)
	heroes[1].global_position = expected + Vector2(128.5, 0)
	heroes[2].global_position = expected
	heroes[2].summoner_id = 422
	combat.enemy_ai = true
	for pause_choice in [false, true]:
		combat.journey.paused = not pause_choice
		combat.journey.choice_blocked = pause_choice
		combat.advance(5.0)
		_check(spell.remaining == 1.5 and spell.cooldowns[1] == 2.0 and heroes[0].health.current == 80.0,
			"pause and choice freeze warning and both cooldowns")
	combat.journey.choice_blocked = false
	spell.advance(boss, 1.49, heroes)
	_near(heroes[0].health.current, 80.0, "no meteor damage during warning")
	spell.advance(boss, 0.01, heroes)
	_check(spell.phase == Phase.RECOVERY and heroes[0].health.current == 76.5
		and heroes[1].health.current == 80.0 and heroes[2].health.current == 80.0, "single meteor hit within its circle")
	spell.advance(boss, 0.75, heroes)
	_near(spell.cooldowns[0], 10.0, "meteor restarts after recovery")
	_near(spell.cooldowns[1], -0.25, "burst uses its own clock")
	spell.advance(boss, 1.99, heroes)
	_check(spell.phase == Phase.COOLDOWN, "two second inter-spell gap")
	spell.advance(boss, 0.01, heroes)
	var burst_center := boss.global_position
	_check(spell.phase == Phase.WARNING and spell.spec.radius == 112.0
		and spell.centers == PackedVector2Array([burst_center]), "burst uses boss position")
	heroes[0].global_position = burst_center + Vector2(112, 0)
	heroes[1].global_position = burst_center + Vector2(112.5, 0)
	boss.advance(1.5, arena.tower, arena.tower.get_footprint(), heroes)
	_check(spell.phase == Phase.RECOVERY and boss.global_position == burst_center
		and heroes[0].health.current == 73.5 and heroes[1].health.current == 80.0
		and arena.tower.health.current == tower_hp, "burst keeps its center and never damages the tower")
	spell.advance(boss, 0.75, heroes)
	_near(spell.cooldowns[1], 12.0, "burst restarts after recovery")
	spell.cooldowns = PackedFloat64Array([0.0, 12.0])
	spell.advance(boss, 2.0, heroes)
	expected = Vector2(random.randf_range(bounds.position.x, bounds.end.x),
		random.randf_range(bounds.position.y, bounds.end.y))
	_check(spell.centers == PackedVector2Array([expected]), "second meteor consumes one random point")
	for hero in heroes:
		hero.global_position = expected + Vector2(0, -129)
	spell.advance(boss, 1.5, heroes)
	_check(spell.phase == Phase.RECOVERY and heroes[0].health.current == 73.5
		and spell.centers == PackedVector2Array([expected]), "empty meteor resolves without reroll")
	spell.advance(boss, 0.75, heroes)
	spell.cooldowns = PackedFloat64Array([0.0, 12.0])
	spell.advance(boss, 2.0, heroes)
	heroes[0].global_position = spell.centers[0]
	boss.health.take_damage(200.0)
	spell.advance(boss, 15.0, heroes)
	_check(spell.centers.is_empty() and heroes[0].health.current == 73.5, "death cancels warning without late damage")
	arena.free()


func _terminal_cancel() -> void:
	var arena := _arena()
	var boss := _add_demon(arena)
	var heroes := arena.combat.living_heroes()
	boss.special.advance(boss, 10.0, heroes)
	heroes[0].global_position = boss.special.centers[0]
	arena.tower.health.take_damage(1000.0)
	arena.combat.advance(3.0)
	_check(boss.special.centers.is_empty() and heroes[0].health.current == 80.0,
		"terminal defeat clears the warning and stops the pending cast")
	arena.free()


func _lab_selection() -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	var option := HeroLab.DEMON_LORD_OPTION
	_check(lab._enemy_type.get_item_text(option) == tr(DemonLord.NAME_KEY), "Demon Lord appears in Lab menu")
	lab._enemy_type.select(option)
	lab._enemy_count.value = 1
	lab._add_enemies()
	var boss: CombatBoss = lab.combat._bosses.back()
	_check(boss.species.id == DemonLord.ID and boss.special.cooldowns == PackedFloat64Array([10, 12])
		and not lab.combat.allows_profile_progress(), "Lab shares executor without permanent progress")
	lab.free()


func _check(value: bool, label: String) -> void:
	if not value:
		push_error("P14.2: " + label)
		_failed = true
