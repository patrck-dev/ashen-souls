extends SceneTree
## Auditoria P02.1. Captura propriedades resolvidas pelo runtime, com fixtures sem save.

const POOL: PackPool = preload("res://data/packs/tier_pool.tres")
const ARENA := preload("res://scenes/arena.tscn")
const TOWER := preload("res://scenes/tower.tscn")
const VARIANTS := {"legacy": -1, "common": 0, "rare": 1, "epic": 2}
const ACTION_FIELDS := [&"damage", &"cooldown", &"radius", &"reach", &"reach_multiplier",
	&"width", &"limit", &"duration", &"magnitude", &"blessing_power", &"secondary",
	&"interval", &"hits", &"angle", &"tick_interval"]


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var catalog := GameSession.MASTERY_CATALOG
	var progress := MasteryProgress.new(catalog)
	var heroes := {}
	var globals := {}
	var individual := {}
	var all_ids: Array[StringName] = []
	for node in catalog.upgrades:
		all_ids.append(node.id)
		if node.hero_id.is_empty():
			globals[node.id] = {"effect": MasteryUpgrade.Effect.keys()[node.effect],
				"amount": node.amount, "cost": node.cost, "requires": node.requires}
			continue
		var base := _loadout(POOL.find_class(node.hero_id), HeroLoadout.Rarity.COMMON)
		var before: Variant = _modified_value(base, node)
		var isolated := progress.apply_individual(base, [node.id])
		individual[node.id] = {"hero": node.hero_id, "tier": node.hero_tier, "order": node.hero_order,
			"scope": MasteryUpgrade.Target.keys()[node.target], "parameter": node.parameter,
			"operation": MasteryUpgrade.Operation.keys()[node.operation], "value": node.value,
			"before": before, "after": _modified_value(isolated, node), "cost": node.cost,
			"description_runtime": node.description, "requires": node.requires}

	for config in POOL.classes:
		var variants := {}
		for label: String in VARIANTS:
			variants[label] = _profile(_loadout(config, VARIANTS[label]))
		heroes[config.id] = {"tier": config.tier, "reference": {
			"hp_points": config.hp_points, "attack_points": config.attack_points,
			"move_speed_points": config.move_speed_points, "attack_speed_points": config.attack_speed_points,
			"reach_points": config.reach_points, "percent_per_point": config.percent_per_point,
			"interval_s": config.attack_interval, "reach_px": config.attack_reach,
			"move_px_s": config.move_speed, "projectile_px_s": config.projectile_speed,
			"detection_px": config.detection_radius, "patrol_px_s": config.patrol_speed,
			"patrol_interval_s": config.patrol_interval, "attack": HeroConfig.Attack.keys()[config.attack]},
			"variants": variants}
	var isolated_globals := {}
	var mage := POOL.find_class(&"mage")
	for id: StringName in [&"heroes_hp", &"heroes_atk", &"heroes_move", &"heroes_reach", &"heroes_projectile_speed"]:
		assert(progress.restore_acquired([id]))
		isolated_globals[id] = _profile(progress.effective_hero(_loadout(mage, HeroLoadout.Rarity.COMMON)))
	var tower_cases := {}
	for id: String in ["reference", "tower_hp", "tower_atk", "tower_atk_spd", "all"]:
		var ids: Array[StringName] = []
		if id == "all":
			ids = [&"tower_hp", &"tower_atk", &"tower_atk_spd"]
		elif id != "reference":
			ids.append(StringName(id))
		assert(progress.restore_acquired(ids))
		tower_cases[id] = _tower(progress)
	assert(progress.restore_acquired(all_ids))
	var all_masteries := {}
	for config in POOL.classes:
		all_masteries[config.id] = _profile(progress.effective_hero(_loadout(config, HeroLoadout.Rarity.COMMON)))
	var observations := _conditional(POOL)
	assert(heroes.size() == 14 and globals.size() == 33 and individual.size() == 56)
	print("ATTRIBUTE_BASELINE_JSON=", JSON.stringify({
		"heroes": heroes, "global_masteries": globals, "individual_masteries": individual,
		"isolated_hero_globals_mage_common": isolated_globals, "all_masteries_common": all_masteries,
		"tower": tower_cases, "conditions": observations,
	}))
	await process_frame
	quit()


func _loadout(config: HeroConfig, rarity: int) -> HeroLoadout:
	var loadout := HeroLoadout.new()
	loadout.hero_class = config
	loadout.rarity = rarity as HeroLoadout.Rarity
	return loadout


func _action(skill: HeroSkill, setup: HeroLoadout) -> Dictionary:
	var values := {"id": skill.id, "title": skill.title, "action": HeroSkill.Action.keys()[skill.action],
		"effective_reach_px": skill.attack_reach(setup)}
	for field in ACTION_FIELDS:
		values[field] = skill.get(field)
	return values


func _profile(setup: HeroLoadout) -> Dictionary:
	var basic := setup.effective_basic if setup.effective_basic else HeroSkill.basic_for_class(setup.hero_class.id)
	var skill := setup.effective_skill if setup.effective_skill else HeroSkill.for_class(setup.hero_class.id)
	return {"hp": setup.max_hp, "atk": setup.attack_damage, "move_px_s": setup.move_speed,
		"interval_s": setup.attack_interval, "base_reach_px": setup.attack_reach,
		"projectile_px_s": setup.projectile_speed, "mastery_cdr": setup.mastery_cdr,
		"basic": _action(basic, setup), "skill": _action(skill, setup)}


func _modified_value(setup: HeroLoadout, node: MasteryUpgrade) -> Variant:
	match node.target:
		MasteryUpgrade.Target.BASIC:
			var basic := setup.effective_basic if setup.effective_basic else HeroSkill.basic_for_class(node.hero_id)
			return basic.get(node.parameter)
		MasteryUpgrade.Target.SKILL:
			var skill := setup.effective_skill if setup.effective_skill else HeroSkill.for_class(node.hero_id)
			return skill.get(node.parameter)
		_:
			return setup.get(node.parameter)


func _tower(progress: MasteryProgress) -> Dictionary:
	var tower: CombatTower = TOWER.instantiate()
	root.add_child(tower)
	progress.apply_tower(tower)
	var values := {"hp": tower.health.maximum, "current_hp": tower.health.current,
		"attack": tower.attack_damage, "interval_s": tower.attack_interval,
		"frequency_hz": 1.0 / tower.attack_interval, "range_px": tower.attack_radius,
		"projectile_px_s": tower.arrow_speed}
	tower.free()
	return values


func _conditional(pool: PackPool) -> Dictionary:
	var arena: AshenArena = ARENA.instantiate()
	arena.auto_start = false
	root.add_child(arena)
	var combat := arena.combat
	combat.starting_team = []
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	combat.set_physics_process(false)
	var progress := MasteryProgress.new(GameSession.MASTERY_CATALOG)
	var setup := progress.apply_individual(_loadout(pool.find_class(&"assassin"), 0),
		[&"hero.assassin.quick_hands", &"hero.assassin.relentless_assassin"])
	var hero := combat.add_hero(setup, arena.tower.global_position + Vector2(145, 0))
	hero.special_remaining = hero.skill_cooldown() * 0.5
	var mastery_cooldown := hero.skill_cooldown()
	hero.set_skill_cdr(0.80)
	hero.set_status(&"anthem", SkillStatus.new(2.0, 1, 0.25))
	hero.set_status(&"blessing", SkillStatus.new(2.0, 2, 0.15))
	hero._cooldown = setup.attack_interval
	hero.advance_action_clock(0.1)
	var observations := {"assassin_interval_s": setup.attack_interval,
		"assassin_basic_remaining_after_0_1_s_with_anthem": hero._cooldown,
		"assassin_atk_with_blessing": hero.effective_attack(), "mastery_cooldown_s": mastery_cooldown,
		"capped_cdr": hero.skill_cdr, "capped_cooldown_s": hero.skill_cooldown(),
		"skill_remaining_after_0_1_s": hero.special_remaining}
	hero.health.shield = 0.5
	hero.health.residual_damage_reduction = 0.25
	var hp := hero.health.current
	hero.health.take_damage(1.1)
	observations["hp_lost_after_shield_and_reduction"] = hp - hero.health.current
	hero.health.heal(0.3)
	observations["missing_hp_after_heal"] = hp - hero.health.current
	arena.free()
	return observations

