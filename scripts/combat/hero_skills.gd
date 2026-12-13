class_name HeroSkills
extends RefCounted

signal effect(kind: StringName, skill: HeroSkill, origin: Vector2, end: Vector2, radius: float)
signal aimed_area(skill: HeroSkill, origin: Vector2, end: Vector2, visual_origin: Vector2, visual_end: Vector2)
signal action(source: CombatHero, kind: StringName)
signal hit(source: int, target: CombatTarget, kind: StringName, amount: float)

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")
const SKELETON := preload("res://assets/runtime/enemies/skeleton/sprite.png")
const EPSILON := 0.000001
const SPECIAL_ACTIONS := [HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT,
	HeroSkill.Action.GRASP, HeroSkill.Action.SUMMON]

var persistent_areas := PersistentDamageAreas.new()


func interval(hero: CombatHero) -> float:
	return hero.basic_interval()


func cast(hero: CombatHero, arena: ArenaCombat, force: bool = false) -> bool:
	var skill := hero.skill
	if not hero.can_start_action() or skill == null:
		return false
	if not force and (not arena.skill_enabled or hero.special_remaining > EPSILON):
		return false
	var animation := hero.loadout.hero_class.animation
	var delay := 0.0
	if animation and skill.action not in [HeroSkill.Action.TWIN, HeroSkill.Action.SUMMON]:
		delay = animation.skill_apply_delay()
	var target: CombatTarget
	if skill.action not in SPECIAL_ACTIONS or (skill.action == HeroSkill.Action.GRASP and delay > 0.0):
		target = CombatTarget.closest(arena.enemy_targets(), hero.global_position, hero.global_position,
			hero.skill_reach() + CombatHero.ATTACK_TOLERANCE)
		if target == null:
			return false
	if delay > 0.0:
		if target:
			hero._face_motion(target.global_position.x - hero.global_position.x)
		hero.velocity = Vector2.ZERO
		hero.pending_skill_target = target
		hero.pending_boss_scale = hero.boss_damage_scale()
		if skill.leaves_damage_area():
			hero.pending_area_power = hero.effective_attack()
		hero.skill_apply_remaining = delay
	elif skill.action in SPECIAL_ACTIONS:
		if not special(hero, skill, arena):
			return false
	else:
		attack(hero, target, skill, arena)
	hero.special_remaining = hero.skill_cooldown()
	if hero.twin_hits == 0 and delay <= 0.0:
		hero.finish_combat_action()
	var apply_time := hero.twin_remaining if hero.twin_hits > 0 else delay
	hero.animation_player.play_action(true, apply_time)
	action.emit(hero, &"skill")
	return true


func basic_attack(hero: CombatHero, arena: ArenaCombat, target: CombatTarget, force: bool = false) -> bool:
	if not hero.can_start_action():
		return false
	if not force and (not arena.basic_enabled or hero._cooldown > EPSILON):
		return false
	if force:
		target = CombatTarget.closest(arena.enemy_targets(), hero.global_position, hero.global_position,
			hero.effective_reach() + CombatHero.ATTACK_TOLERANCE)
	if not is_instance_valid(target) or not target.is_targetable():
		return false
	if not target.within_reach(hero.global_position,
			hero.effective_reach() + CombatHero.ATTACK_TOLERANCE):
		return false
	hero._target = target
	hero._cooldown = interval(hero)
	hero.velocity = Vector2.ZERO
	action.emit(hero, &"attack")
	attack(hero, target, hero.basic, arena)
	hero.animation_player.play_action(false)
	hero.finish_combat_action()
	return true


func attack(hero: CombatHero, target: CombatTarget, skill: HeroSkill, arena: ArenaCombat,
		area_power := -1.0, captured_boss_scale := -1.0) -> void:
	hero.velocity = Vector2.ZERO
	var source := hero.spawn_id
	var power := area_power if area_power >= 0.0 else hero.effective_attack()
	var origin := hero.global_position
	var end := target.global_position
	hero._face_motion(end.x - origin.x)
	var kind := &"skill_damage" if skill and skill.cooldown > 0.0 else &"basic_damage"
	var boss_scale := captured_boss_scale if captured_boss_scale > 0.0 else hero.boss_damage_scale()
	if kind == &"basic_damage":
		var bonus := hero.mastery_bonus(&"mastery_basic_damage")
		if hero.run_passives != null:
			if hero.loadout.hero_class.attack == HeroConfig.Attack.MELEE:
				bonus += hero.run_passives.relics.amount(&"blade_of_the_fallen", "damage")
			else:
				bonus += hero.run_passives.amount(SoulChoices.Card.MARKSMANS_FOCUS)
		power *= 1.0 + bonus
	if skill == null:
		if hero.loadout.hero_class.attack == HeroConfig.Attack.MELEE:
			damage(target, power, source, kind, null, false, boss_scale)
		else:
			arena._fire_projectile(hero, hero.hit_point.global_position, target,
				hero.loadout.projectile_speed, power, hero.loadout.hero_class.attack == HeroConfig.Attack.MAGIC,
				_basic_impact.bind(power, source, boss_scale))
		return
	match skill.action:
		HeroSkill.Action.MISSILE, HeroSkill.Action.FLASK:
			var projectile := arena._fire_projectile(hero, hero.hit_point.global_position, target,
				hero.loadout.projectile_speed, power, hero.loadout.hero_class.attack == HeroConfig.Attack.MAGIC)
			projectile.skill = skill
			projectile.impact = _impact.bind(skill, power, source, arena.enemy_targets(), boss_scale)
			if skill.action == HeroSkill.Action.FLASK:
				projectile.fixed = true
				projectile.destination = end
		HeroSkill.Action.TARGET_AREA:
			_area_impact(end, skill, power, source, arena.enemy_targets(), kind, boss_scale)
		HeroSkill.Action.CONE, HeroSkill.Action.CIRCLE, HeroSkill.Action.LINE:
			var direction := origin.direction_to(end)
			if direction == Vector2.ZERO:
				direction = Vector2.RIGHT
			var length := hero.effective_reach() if skill == hero.basic else hero.skill_reach()
			var candidates := in_radius(arena.enemy_targets(), origin, length + skill.width * 0.5)
			if skill.action == HeroSkill.Action.LINE:
				candidates.sort_custom(func(a: CombatTarget, b: CombatTarget) -> bool:
					var da := (a.global_position - origin).dot(direction)
					var db := (b.global_position - origin).dot(direction)
					return a.spawn_id < b.spawn_id if da == db else da < db)
			var count := 0
			for unit: CombatTarget in candidates:
				var offset := unit.global_position - origin
				if skill.action == HeroSkill.Action.CONE and (offset.length() > length or
						(offset != Vector2.ZERO and absf(direction.angle_to(offset)) > deg_to_rad(skill.angle * 0.5))):
					continue
				if skill.action == HeroSkill.Action.LINE and (offset.dot(direction) < 0.0 or
						offset.dot(direction) > length or absf(offset.cross(direction)) > skill.width * 0.5):
					continue
				var multiplier := skill.secondary if skill.action == HeroSkill.Action.LINE and count > 0 and skill.secondary > 0.0 else skill.damage
				damage(unit, power * multiplier, source, kind, skill, false, boss_scale)
				count += 1
				if count >= skill.limit:
					break
			var hit_end := origin + direction * length
			var animation := hero.loadout.hero_class.animation
			if skill.action == HeroSkill.Action.LINE:
				var forward := Vector2.LEFT if hero.sprite.flip_h else Vector2.RIGHT
				var visual_origin := hero.hit_point.global_position
				if animation:
					visual_origin = hero.to_global(Vector2(forward.x * animation.thrust_origin.x,
						animation.thrust_origin.y))
				aimed_area.emit(skill, origin, hit_end, visual_origin, visual_origin + forward * length)
			elif skill.cooldown > 0.0 and animation and animation.skill_effect_height > 0.0:
				var lift := Vector2.UP * animation.skill_effect_height
				aimed_area.emit(skill, origin, hit_end, origin + lift, hit_end + lift)
			else:
				effect.emit(&"area", skill, origin, hit_end, length)
		_:
			if skill.hits > 1:
				hero.twin_target = target
				hero.twin_hits = skill.hits - 1
				hero.twin_remaining = skill.interval
				hero.twin_damage = power * skill.damage
				hero.twin_boss_scale = boss_scale
			effect.emit(&"slash", skill, origin, end, 0.0)
			damage(target, power * skill.damage, source, kind, skill, false, boss_scale)
			if not target.is_targetable():
				hero.twin_hits = 0
				hero.twin_target = null


func _basic_impact(target: CombatTarget, _position: Vector2, power: float, source: int, boss_scale: float) -> void:
	damage(target, power, source, &"basic_damage", null, false, boss_scale)


func _area_impact(position: Vector2, skill: HeroSkill, power: float, source: int,
		enemies: Array, kind: StringName, boss_scale: float) -> void:
	for unit: CombatTarget in in_radius(enemies, position, skill.radius, skill.limit):
		damage(unit, power * skill.damage, source, kind, skill, false, boss_scale)
	effect.emit(&"area", skill, position, position, skill.radius)


func _impact(target: CombatTarget, position: Vector2, skill: HeroSkill, power: float,
		source: int, enemies: Array, boss_scale: float) -> void:
	var kind := &"skill_damage" if skill.cooldown > 0.0 else &"basic_damage"
	if skill.action == HeroSkill.Action.FLASK:
		if skill.leaves_damage_area():
			persistent_areas.add_hero_damage(position, skill, power, source, boss_scale)
		_area_impact(position, skill, power, source, enemies, kind, boss_scale)
		return
	var center := target.global_position
	damage(target, power * skill.damage, source, kind, skill, false, boss_scale)
	if skill.radius > 0.0:
		effect.emit(&"area", skill, center, center, skill.radius)
		var count := 0
		for unit: CombatTarget in in_radius(enemies, center, skill.radius):
			if unit == target:
				continue
			damage(unit, power * skill.secondary, source, kind, skill, false, boss_scale)
			count += 1
			if count >= skill.limit:
				break


func special(hero: CombatHero, skill: HeroSkill, arena: ArenaCombat,
		area_power := -1.0, captured_boss_scale := -1.0) -> bool:
	var origin := hero.global_position
	var source := hero.spawn_id
	var power := area_power if area_power >= 0.0 else hero.effective_attack()
	var boss_scale := captured_boss_scale if captured_boss_scale > 0.0 else hero.boss_damage_scale()
	match skill.action:
		HeroSkill.Action.HEAL:
			hero.velocity = Vector2.ZERO
			for ally: CombatUnit in in_radius(arena._heroes, origin, skill.radius):
				var devotion := hero.run_passives.amount(SoulChoices.Card.SACRED_DEVOTION) if hero.run_passives != null else 0.0
				ally.health.heal(ally.health.maximum * skill.magnitude * (1.0 + devotion), source)
				var blessing: SkillStatus = ally.statuses.get(&"blessing")
				if not blessing or blessing.magnitude <= skill.blessing_power:
					ally.set_status(&"blessing", SkillStatus.new(skill.duration, source, skill.blessing_power))
				effect.emit(&"heal", skill, ally.hit_point.global_position, ally.hit_point.global_position, 0.0)
			effect.emit(&"area", skill, origin, origin, skill.radius)
		HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT:
			hero.velocity = Vector2.ZERO
			for ally: CombatUnit in in_radius(arena._heroes, origin, skill.radius):
				if skill.action == HeroSkill.Action.ANTHEM:
					var anthem: SkillStatus = ally.statuses.get(&"anthem")
					if not anthem or anthem.magnitude <= skill.magnitude:
						ally.set_status(&"anthem", SkillStatus.new(skill.duration, source, skill.magnitude))
				else:
					var shield := ally.health.maximum * skill.magnitude
					if shield >= ally.health.shield:
						ally.health.shield = shield
						ally.health.shield_source = source
					ally.set_status(&"shield", SkillStatus.new(skill.duration, ally.health.shield_source))
			if skill.action == HeroSkill.Action.JUDGMENT:
				for unit: CombatTarget in in_radius(arena.enemy_targets(), origin, skill.radius, skill.limit):
					damage(unit, power * skill.damage, source, &"skill_damage", skill, false, boss_scale)
			effect.emit(&"area", skill, origin, origin, skill.radius)
		HeroSkill.Action.GRASP:
			var group: Array[CombatTarget] = []
			var center := origin
			var enemies := arena.enemy_targets()
			for candidate: CombatTarget in in_radius(enemies, origin, hero.skill_reach()):
				var cluster := in_radius(enemies, candidate.global_position, skill.radius, skill.limit)
				if cluster.size() > group.size():
					group = cluster
					center = candidate.global_position
				if group.size() == skill.limit:
					break
			if group.is_empty():
				return false
			hero.velocity = Vector2.ZERO
			hero._face_motion(center.x - origin.x)
			persistent_areas.add_hero_damage(center, skill, power, source, boss_scale)
			for unit: CombatTarget in group:
				damage(unit, power * skill.damage, source, &"skill_damage", skill, false, boss_scale)
				# Mantem os pulsos proprios do chefe alem dos pulsos da area.
				if unit is CombatBoss and unit.is_targetable():
					var grasp := SkillStatus.new(skill.duration, source)
					grasp.tick_damage = power * skill.secondary * boss_scale
					grasp.next_tick = skill.interval
					grasp.interval = skill.interval
					grasp.ticks = skill.hits
					unit.set_status(&"grasp", grasp)
			effect.emit(&"area", skill, center, center, skill.radius)
		HeroSkill.Action.SUMMON:
			if hero.loadout.hero_class.id != &"necromancer":
				return false
			var count := 0
			for ally: CombatHero in arena._heroes:
				if ally.summoner_id == source:
					count += 1
			if count >= skill.limit:
				return false
			hero.velocity = Vector2.ZERO
			var profile := HeroConfig.new()
			profile.id = &"skeleton_summon"
			profile.texture = SKELETON
			profile.sprite_offset_y = -22
			var inheritance := ADAPTER.summon_inheritance(hero.health.maximum, power, skill)
			inheritance.basic_frequency = hero.mastery_bonus(&"mastery_summon_frequency")
			var setup := HeroLoadout.for_summon(profile, inheritance)
			var point := origin + Vector2(24, -12 if count == 0 else 12)
			if arena.arena.tower.get_footprint().grow(10.0).has_point(point):
				point = origin + Vector2(-24, 0)
			var summon := arena.add_hero(setup, point, source)
			if summon == null:
				return false
			summon.life_remaining = skill.duration
			summon.life_maximum = skill.duration
			summon.visual_indicators_changed.emit(summon)
			action.emit(hero, &"summon")
			effect.emit(&"area", skill, point, point, 24.0)
	return true


func advance_unit(hero: CombatHero, delta: float) -> void:
	for key: StringName in hero.statuses.keys():
		var status: SkillStatus = hero.statuses[key]
		status.remaining -= delta
		if status.remaining <= EPSILON or (key == &"shield" and hero.health.shield <= 0.0):
			if key == &"shield":
				hero.health.shield = 0.0
			hero.remove_status(key)


func advance_boss_grasp(boss: CombatBoss, delta: float) -> void:
	var status: SkillStatus = boss.statuses.get(&"grasp")
	if status == null:
		return
	status.next_tick -= minf(delta, status.remaining)
	status.remaining -= delta
	while status.ticks > 0 and status.next_tick <= EPSILON and boss.is_targetable():
		status.next_tick += status.interval
		status.ticks -= 1
		damage(boss, status.tick_damage, status.source, &"dot", HeroSkill.for_class(&"druid"))
	if status.remaining <= EPSILON:
		boss.remove_status(&"grasp")


func advance_hero(hero: CombatHero, delta: float) -> bool:
	hero.special_remaining = maxf(0.0, hero.special_remaining - delta)
	if hero.skill_apply_remaining > 0.0:
		hero.skill_apply_remaining = maxf(0.0, hero.skill_apply_remaining - delta)
		if hero.skill_apply_remaining <= EPSILON:
			var pending_target := hero.pending_skill_target
			var area_power := hero.pending_area_power
			var boss_scale := hero.pending_boss_scale
			hero.pending_skill_target = null
			hero.pending_area_power = -1.0
			hero.skill_apply_remaining = 0.0
			if hero.skill.action in SPECIAL_ACTIONS:
				special(hero, hero.skill, hero.skill_arena, area_power, boss_scale)
			elif is_instance_valid(pending_target) and pending_target.is_targetable():
				var reach := hero.skill_reach() + CombatHero.ATTACK_TOLERANCE
				if pending_target.within_reach(hero.global_position, reach):
					attack(hero, pending_target, hero.skill, hero.skill_arena, area_power, boss_scale)
			hero.finish_combat_action()
		return true
	if hero.twin_hits <= 0:
		return false
	var target := hero.twin_target
	if not is_instance_valid(target) or not target.is_targetable():
		hero.twin_hits = 0
		hero.twin_target = null
		hero.finish_combat_action()
		return false
	hero.twin_remaining -= delta
	while hero.twin_hits > 0 and hero.twin_remaining <= EPSILON and target.is_targetable():
		hero.twin_hits -= 1
		hero.twin_remaining += hero.skill.interval
		effect.emit(&"slash_second", hero.skill, hero.global_position, target.global_position, 0.0)
		damage(target, hero.twin_damage, hero.spawn_id, &"skill_damage", hero.skill, false, hero.twin_boss_scale)
	if hero.twin_hits == 0 or not target.is_targetable():
		hero.twin_hits = 0
		hero.twin_target = null
		hero.finish_combat_action()
	return true


func advance_damage_areas(enemies: Array, delta: float, heroes: Array[CombatHero]) -> void:
	persistent_areas.advance(delta, _pulse_damage_area.bind(enemies, heroes))


func _pulse_damage_area(area: PersistentDamageAreas.Area, enemies: Array,
		heroes: Array[CombatHero]) -> void:
	if area.heal_fraction > 0.0:
		for hero: CombatHero in in_radius(heroes, area.center, area.radius):
			if hero.summoner_id == 0:
				hero.health.heal(hero.health.maximum * area.heal_fraction)
	else:
		for unit: CombatTarget in in_radius(enemies, area.center, area.radius, area.limit):
			damage(unit, area.pulse_damage, area.source, &"skill_damage", null, true, area.boss_scale)
	effect.emit(&"area", area.skill, area.center, area.center, area.radius)


func damage(unit: CombatTarget, amount: float, source: int, kind: StringName = &"damage",
		skill: HeroSkill = null, periodic := false, boss_scale := 1.0) -> void:
	if not unit.is_targetable():
		return
	if unit is CombatBoss:
		amount *= boss_scale
	if hit.has_connections() and unit is LightweightEnemy:
		var before: float = unit.current_hp()
		unit.receive_damage(amount, source, kind)
		hit.emit(source, unit, &"dot" if periodic else kind, before - unit.current_hp())
	else:
		unit.receive_damage(amount, source, kind)
		if hit.has_connections():
			hit.emit(source, unit, kind, 0.0)
	if skill:
		var point := unit.impact_position()
		effect.emit(&"tick" if kind == &"dot" else &"impact",
			skill, point, point, 0.0)


static func in_radius(units: Array, origin: Vector2, radius: float, limit: int = 0) -> Array[CombatTarget]:
	var result: Array[CombatTarget] = []
	for unit: CombatTarget in units:
		if unit.is_targetable() and origin.distance_squared_to(unit.global_position) <= radius * radius:
			result.append(unit)
	result.sort_custom(func(a: CombatTarget, b: CombatTarget) -> bool:
		var da := origin.distance_squared_to(a.global_position)
		var db := origin.distance_squared_to(b.global_position)
		return a.spawn_id < b.spawn_id if da == db else da < db)
	if limit > 0 and result.size() > limit:
		result.resize(limit)
	return result
