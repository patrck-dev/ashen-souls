class_name HeroSkills
extends RefCounted

signal effect(kind: StringName, skill: HeroSkill, origin: Vector2, end: Vector2, radius: float)
signal aimed_area(skill: HeroSkill, origin: Vector2, end: Vector2, visual_origin: Vector2, visual_end: Vector2)
signal action(source: CombatHero, kind: StringName)
signal hit(source: int, target: CombatUnit)
signal control(source: int, seconds: float)

const SKELETON := preload("res://assets/runtime/enemies/skeleton/sprite.png")
const EPSILON := 0.000001
const SPECIAL_ACTIONS := [HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT,
	HeroSkill.Action.GRASP, HeroSkill.Action.SUMMON]

class Pool:
	var skill: HeroSkill
	var source: int
	var center: Vector2
	var damage: float
	var elapsed := 0.0
	var next_tick := 1.0

var pools: Array[Pool] = []
var pool_time := 0.0


func interval(hero: CombatHero) -> float:
	return hero.loadout.attack_interval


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
	var target: CombatEnemy
	if skill.action not in SPECIAL_ACTIONS or (skill.action == HeroSkill.Action.GRASP and delay > 0.0):
		target = CombatUnit.closest(arena._enemies, hero.global_position, hero.global_position,
			skill.attack_reach(hero.loadout) + CombatHero.ATTACK_TOLERANCE) as CombatEnemy
		if target == null:
			return false
	if delay > 0.0:
		if target:
			hero._face_motion(target.global_position.x - hero.global_position.x)
		hero.velocity = Vector2.ZERO
		hero.pending_skill_target = target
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


func basic_attack(hero: CombatHero, arena: ArenaCombat, target: CombatEnemy, force: bool = false) -> bool:
	if not hero.can_start_action():
		return false
	if not force and (not arena.basic_enabled or hero._cooldown > EPSILON):
		return false
	if force:
		target = CombatUnit.closest(arena._enemies, hero.global_position, hero.global_position,
			hero.effective_reach() + CombatHero.ATTACK_TOLERANCE) as CombatEnemy
	if not is_instance_valid(target) or not target.is_targetable():
		return false
	hero._target = target
	hero._cooldown = interval(hero)
	hero.velocity = Vector2.ZERO
	action.emit(hero, &"attack")
	attack(hero, target, hero.basic, arena)
	hero.animation_player.play_action(false)
	hero.finish_combat_action()
	return true


func attack(hero: CombatHero, target: CombatEnemy, skill: HeroSkill, arena: ArenaCombat) -> void:
	hero.velocity = Vector2.ZERO
	var source := hero.spawn_id
	var power := hero.effective_attack()
	var origin := hero.global_position
	var end := target.global_position
	hero._face_motion(end.x - origin.x)
	var kind := &"skill_damage" if skill and skill.cooldown > 0.0 else &"basic_damage"
	if skill == null:
		if hero.loadout.hero_class.attack == HeroConfig.Attack.MELEE:
			damage(target, power, source, kind)
		else:
			arena._fire_projectile(hero, hero.hit_point.global_position, target,
				hero.loadout.projectile_speed, power, hero.loadout.hero_class.attack == HeroConfig.Attack.MAGIC,
				_basic_impact.bind(power, source))
		return
	match skill.action:
		HeroSkill.Action.MISSILE, HeroSkill.Action.FLASK:
			var projectile := arena._fire_projectile(hero, hero.hit_point.global_position, target,
				hero.loadout.projectile_speed, power, hero.loadout.hero_class.attack == HeroConfig.Attack.MAGIC)
			projectile.skill = skill
			projectile.impact = _impact.bind(skill, power, source, arena._enemies)
			if skill.action == HeroSkill.Action.FLASK:
				projectile.fixed = true
				projectile.destination = end
		HeroSkill.Action.TARGET_AREA:
			_area_impact(end, skill, power, source, arena._enemies, kind)
		HeroSkill.Action.CONE, HeroSkill.Action.CIRCLE, HeroSkill.Action.LINE:
			var direction := origin.direction_to(end)
			if direction == Vector2.ZERO:
				direction = Vector2.RIGHT
			var length := skill.attack_reach(hero.loadout)
			var candidates := in_radius(arena._enemies, origin, length + skill.width * 0.5)
			if skill.action == HeroSkill.Action.LINE:
				candidates.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
					var da := (a.global_position - origin).dot(direction)
					var db := (b.global_position - origin).dot(direction)
					return a.spawn_id < b.spawn_id if da == db else da < db)
			var count := 0
			for unit: CombatUnit in candidates:
				var offset := unit.global_position - origin
				if skill.action == HeroSkill.Action.CONE and (offset.length() > length or
						(offset != Vector2.ZERO and absf(direction.angle_to(offset)) > deg_to_rad(skill.angle * 0.5))):
					continue
				if skill.action == HeroSkill.Action.LINE and (offset.dot(direction) < 0.0 or
						offset.dot(direction) > length or absf(offset.cross(direction)) > skill.width * 0.5):
					continue
				var multiplier := skill.secondary if skill.action == HeroSkill.Action.LINE and count > 0 and skill.secondary > 0.0 else skill.damage
				damage(unit, power * multiplier, source, kind, skill)
				if skill.knockback > 0.0 and unit.is_targetable():
					var enemy := unit as CombatEnemy
					var push := skill.knockback * enemy.knockback_scale
					var step := offset.normalized() * push
					if push > 0.0:
						unit.move_on_ground((unit.global_position + step).clamp(
							arena.arena.world_bounds.position, arena.arena.world_bounds.end), push)
						_refresh_vulnerability(enemy)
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
			effect.emit(&"slash", skill, origin, end, 0.0)
			damage(target, power * skill.damage, source, kind, skill)
			if not target.is_targetable():
				hero.twin_hits = 0
				hero.twin_target = null


func _basic_impact(target: CombatUnit, _position: Vector2, power: float, source: int) -> void:
	damage(target, power, source, &"basic_damage")


func _area_impact(position: Vector2, skill: HeroSkill, power: float, source: int,
		enemies: Array[CombatEnemy], kind: StringName) -> void:
	for unit: CombatUnit in in_radius(enemies, position, skill.radius, skill.limit):
		damage(unit, power * skill.damage, source, kind, skill)
	effect.emit(&"area", skill, position, position, skill.radius)


func _impact(target: CombatUnit, position: Vector2, skill: HeroSkill, power: float,
		source: int, enemies: Array[CombatEnemy]) -> void:
	var kind := &"skill_damage" if skill.cooldown > 0.0 else &"basic_damage"
	if skill.action == HeroSkill.Action.FLASK:
		if skill.duration <= 0.0:
			_area_impact(position, skill, power, source, enemies, kind)
			return
		var pool := Pool.new()
		pool.skill = skill
		pool.source = source
		pool.center = position
		pool.damage = power * skill.secondary
		pool.next_tick = skill.tick_interval
		pools.append(pool)
		_refresh_pools(enemies)
		for unit: CombatUnit in in_radius(enemies, position, skill.radius, skill.limit):
			damage(unit, power * skill.damage, source, &"corrosion", skill)
		effect.emit(&"area", skill, position, position, skill.radius)
		return
	var center := target.global_position
	damage(target, power * skill.damage, source, kind, skill)
	if skill.radius > 0.0:
		effect.emit(&"area", skill, center, center, skill.radius)
		var count := 0
		for unit: CombatUnit in in_radius(enemies, center, skill.radius):
			if unit == target:
				continue
			damage(unit, power * skill.secondary, source, kind, skill)
			count += 1
			if count >= skill.limit:
				break
	elif skill.magnitude > 0.0 and target.is_targetable():
		target.statuses[&"slow"] = SkillStatus.new(skill.duration, source, skill.magnitude)


func special(hero: CombatHero, skill: HeroSkill, arena: ArenaCombat) -> bool:
	var origin := hero.global_position
	var source := hero.spawn_id
	var power := hero.effective_attack()
	match skill.action:
		HeroSkill.Action.HEAL:
			hero.velocity = Vector2.ZERO
			for ally: CombatUnit in in_radius(arena._heroes, origin, skill.radius):
				ally.health.heal(ally.health.maximum * skill.magnitude, source)
				var blessing: SkillStatus = ally.statuses.get(&"blessing")
				if not blessing or blessing.magnitude <= skill.blessing_power:
					ally.statuses[&"blessing"] = SkillStatus.new(skill.duration, source, skill.blessing_power)
				effect.emit(&"heal", skill, ally.hit_point.global_position, ally.hit_point.global_position, 0.0)
			effect.emit(&"area", skill, origin, origin, skill.radius)
		HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT:
			hero.velocity = Vector2.ZERO
			for ally: CombatUnit in in_radius(arena._heroes, origin, skill.radius):
				if skill.action == HeroSkill.Action.ANTHEM:
					var anthem: SkillStatus = ally.statuses.get(&"anthem")
					if not anthem or anthem.magnitude <= skill.magnitude:
						ally.statuses[&"anthem"] = SkillStatus.new(skill.duration, source, skill.magnitude)
				else:
					var shield := ally.health.maximum * skill.magnitude
					if shield >= ally.health.shield:
						ally.health.shield = shield
						ally.health.shield_source = source
					ally.statuses[&"shield"] = SkillStatus.new(skill.duration, ally.health.shield_source)
			if skill.action == HeroSkill.Action.JUDGMENT:
				for unit: CombatUnit in in_radius(arena._enemies, origin, skill.radius, skill.limit):
					damage(unit, power * skill.damage, source, &"skill_damage", skill)
			effect.emit(&"area", skill, origin, origin, skill.radius)
		HeroSkill.Action.GRASP:
			var group: Array[CombatUnit] = []
			var center := origin
			for candidate: CombatUnit in in_radius(arena._enemies, origin, skill.attack_reach(hero.loadout)):
				var cluster := in_radius(arena._enemies, candidate.global_position, skill.radius, skill.limit)
				if cluster.size() > group.size():
					group = cluster
					center = candidate.global_position
				if group.size() == skill.limit:
					break
			if group.is_empty():
				return false
			hero.velocity = Vector2.ZERO
			hero._face_motion(center.x - origin.x)
			for unit: CombatUnit in group:
				damage(unit, power * skill.damage, source, &"skill_damage", skill)
				if unit.is_targetable():
					var grasp := SkillStatus.new(skill.duration, source)
					grasp.tick_damage = power * skill.secondary
					grasp.next_tick = skill.interval
					grasp.interval = skill.interval
					grasp.ticks = skill.hits
					unit.statuses[&"grasp"] = grasp
			effect.emit(&"grasp_area", skill, center, center, skill.radius)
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
			var setup := HeroLoadout.new()
			setup.hero_class = profile
			setup.max_hp = hero.health.maximum * skill.magnitude
			setup.attack_damage = power * skill.damage
			var point := origin + Vector2(24, -12 if count == 0 else 12)
			if arena.arena.tower.get_footprint().grow(10.0).has_point(point):
				point = origin + Vector2(-24, 0)
			var summon := arena.add_hero(setup, point, source)
			summon.life_remaining = skill.duration
			summon.life_maximum = skill.duration
			action.emit(hero, &"summon")
			effect.emit(&"area", skill, point, point, 24.0)
	return true


func advance_unit(unit: CombatUnit, delta: float) -> void:
	for key: StringName in unit.statuses.keys():
		var status: SkillStatus = unit.statuses[key]
		status.next_tick -= minf(delta, status.remaining)
		status.remaining -= delta
		if key == &"grasp" or key == &"slow":
			if key == &"slow" or not (unit as CombatEnemy).root_immune:
				control.emit(status.source, clampf(delta + status.remaining, 0.0, delta))
		while status.ticks > 0 and status.next_tick <= EPSILON and unit.is_targetable():
			status.next_tick += status.interval
			status.ticks -= 1
			damage(unit, status.tick_damage, status.source, &"dot", HeroSkill.for_class(&"druid"))
			if not unit.is_targetable():
				return
		if status.remaining <= EPSILON or (key == &"shield" and unit.health.shield <= 0.0):
			unit.statuses.erase(key)
			if key == &"shield":
				unit.health.shield = 0.0


func advance_hero(hero: CombatHero, delta: float) -> bool:
	hero.special_remaining = maxf(0.0, hero.special_remaining - delta)
	if hero.skill_apply_remaining > 0.0:
		hero.skill_apply_remaining = maxf(0.0, hero.skill_apply_remaining - delta)
		if hero.skill_apply_remaining <= EPSILON:
			var pending_target := hero.pending_skill_target
			hero.pending_skill_target = null
			hero.skill_apply_remaining = 0.0
			if hero.skill.action in SPECIAL_ACTIONS:
				special(hero, hero.skill, hero.skill_arena)
			elif is_instance_valid(pending_target) and pending_target.is_targetable():
				attack(hero, pending_target, hero.skill, hero.skill_arena)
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
		damage(target, hero.twin_damage, hero.spawn_id, &"skill_damage", hero.skill)
	if hero.twin_hits == 0 or not target.is_targetable():
		hero.twin_hits = 0
		hero.twin_target = null
		hero.finish_combat_action()
	return true


func _refresh_pools(enemies: Array[CombatEnemy]) -> void:
	for enemy: CombatEnemy in enemies:
		_refresh_vulnerability(enemy)


func _refresh_vulnerability(enemy: CombatEnemy) -> void:
	enemy.health.vulnerability = 0.0
	enemy.vulnerability_source = 0
	enemy.vulnerability_remaining = 0.0
	if not enemy.is_targetable():
		return
	for pool: Pool in pools:
		if enemy.global_position.distance_squared_to(pool.center) > pool.skill.radius ** 2:
			continue
		if pool.skill.vulnerability > enemy.health.vulnerability:
			enemy.health.vulnerability = pool.skill.vulnerability
			enemy.vulnerability_source = pool.source
		enemy.vulnerability_remaining = maxf(enemy.vulnerability_remaining, pool.skill.duration - pool.elapsed)


func advance_pools(enemies: Array[CombatEnemy], delta: float) -> void:
	pool_time += delta
	for pool: Pool in pools:
		pool.elapsed += delta
		while pool.next_tick <= minf(pool.elapsed + EPSILON, pool.skill.duration):
			for unit: CombatUnit in in_radius(enemies, pool.center, pool.skill.radius, pool.skill.limit):
				var enemy := unit as CombatEnemy
				var moment := pool_time + pool.next_tick - pool.elapsed
				if moment < enemy.last_corrosion_tick + pool.skill.tick_interval - EPSILON and (
						enemy.global_position.distance_squared_to(enemy.last_corrosion_center) <= enemy.last_corrosion_radius ** 2):
					continue
				enemy.last_corrosion_tick = moment
				enemy.last_corrosion_center = pool.center
				enemy.last_corrosion_radius = pool.skill.radius
				damage(unit, pool.damage, pool.source, &"corrosion_tick", pool.skill)
			pool.next_tick += pool.skill.tick_interval
	for index in range(pools.size() - 1, -1, -1):
		if pools[index].elapsed + EPSILON >= pools[index].skill.duration:
			pools.remove_at(index)
	_refresh_pools(enemies)


func damage(unit: CombatUnit, amount: float, source: int, kind: StringName = &"damage",
		skill: HeroSkill = null) -> void:
	if not unit.is_targetable():
		return
	hit.emit(source, unit)
	unit.health.take_damage(amount, source, kind)
	if skill:
		effect.emit(&"tick" if kind == &"dot" or kind == &"corrosion_tick" else &"impact",
			skill, unit.hit_point.global_position, unit.hit_point.global_position, 0.0)


static func in_radius(units: Array, origin: Vector2, radius: float, limit: int = 0) -> Array[CombatUnit]:
	var result: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit.is_targetable() and origin.distance_squared_to(unit.global_position) <= radius * radius:
			result.append(unit)
	result.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
		var da := origin.distance_squared_to(a.global_position)
		var db := origin.distance_squared_to(b.global_position)
		return a.spawn_id < b.spawn_id if da == db else da < db)
	if limit > 0 and result.size() > limit:
		result.resize(limit)
	return result

