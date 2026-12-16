class_name HeroSkills
extends RefCounted

signal effect(kind: StringName, skill: HeroSkill, origin: Vector2, end: Vector2, radius: float)
signal action(source: CombatHero, kind: StringName)
signal hit(source: int, target: CombatTarget, kind: StringName, amount: float)

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")
const SKELETON := preload("res://data/summons/necro_skeleton.tres")
const EPSILON := 0.000001
const SUPPORT := [HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT]
const VFX := HeroActionEffect.Event

class Execution:
	var skill: HeroSkill
	var target: CombatTarget
	var origin: Vector2
	var point: Vector2
	var direction: Vector2
	var reach: float
	var boss_scale: float
	var power: float
	var fps: float
	var first_frame := 1
	var elapsed := 0.0
	var end_time := 0.0
	var hits: Array[float] = []
	var next_hit := 0
	var special: bool

signal card_area_pulsed(area: PersistentDamageAreas.Area)

var persistent_areas := PersistentDamageAreas.new()


func interval(hero: CombatHero) -> float:
	return hero.basic_interval()


func cast(hero: CombatHero, arena: ArenaCombat, force: bool = false) -> bool:
	var skill := hero.skill
	if not arena.running or not hero.can_start_action() or skill == null:
		return false
	if not force and (not arena.skill_enabled or hero.special_remaining > EPSILON):
		return false
	var target: CombatTarget
	if skill.action == HeroSkill.Action.SUMMON:
		if _summon_count(hero, arena) >= skill.limit:
			return false
	elif skill.action not in SUPPORT:
		target = CombatTarget.closest(arena.enemy_targets(), hero.global_position, hero.global_position,
			hero.skill_reach() + CombatHero.ATTACK_TOLERANCE) if force else hero.detect_skill_target(arena.enemy_targets())
		if target == null:
			return false
	hero.special_remaining = hero.skill_cooldown()
	_begin(hero, arena, target, skill, true)
	return true


func basic_attack(hero: CombatHero, arena: ArenaCombat, target: CombatTarget, force: bool = false) -> bool:
	if not arena.running or not hero.can_start_action():
		return false
	if not force and (not arena.basic_enabled or hero._cooldown > EPSILON):
		return false
	if force:
		target = CombatTarget.closest(arena.enemy_targets(), hero.global_position, hero.global_position,
			hero.effective_reach() + CombatHero.ATTACK_TOLERANCE)
	if not is_instance_valid(target) or not target.is_targetable():
		return false
	if not target.within_reach(hero.global_position, hero.effective_reach() + CombatHero.ATTACK_TOLERANCE):
		return false
	hero._target = target
	hero._cooldown = interval(hero)
	_begin(hero, arena, target, hero.basic, false)
	return true


func _begin(hero: CombatHero, arena: ArenaCombat, target: CombatTarget, skill: HeroSkill, special: bool) -> void:
	var run := Execution.new()
	run.skill = skill
	run.target = target
	run.origin = hero.global_position
	run.point = target.global_position if target else run.origin
	run.direction = run.origin.direction_to(run.point)
	if run.direction == Vector2.ZERO:
		run.direction = Vector2.LEFT if hero.sprite.flip_h else Vector2.RIGHT
	else:
		hero._face_motion(run.direction.x)
	run.special = special
	run.reach = hero.skill_reach() if special else hero.effective_reach()
	run.power = hero.effective_attack()
	run.boss_scale = hero.boss_damage_scale()
	var animation := hero.animation_player.profile
	var basic_fps := 4.0 / animation.basic_duration if animation else 24.0
	run.fps = animation.skill_fps if animation and special else basic_fps
	if skill and skill.animation_fps > 0.0:
		run.fps = skill.animation_fps
	if skill:
		run.first_frame = clampi(skill.animation_first_frame, 1, 4)
	var frames := skill.hit_frames.duplicate() if skill else PackedInt32Array()
	var use_basic_frames := not special and not frames.is_empty()
	if frames.is_empty():
		frames.append(animation.skill_apply_frame if animation and special else 1)
	frames.sort()
	for frame: int in frames:
		run.hits.append((clampi(frame, run.first_frame, 4) - run.first_frame) / run.fps)
	if skill and skill.action == HeroSkill.Action.SUMMON:
		run.point = _summon_point(hero, arena)
		run.hits[0] = 0.0
		for visual: HeroActionEffect in skill.effects:
			if visual != null and visual.event == VFX.START:
				run.hits[0] = visual.delay + (visual.emission_frame - 1) / maxf(1.0, visual.fps)
				break
	var continuous := skill.execution_duration if skill else 0.0
	run.end_time = run.hits[-1] + continuous
	hero.action_execution = run
	hero.velocity = Vector2.ZERO
	var animated := special or use_basic_frames
	var visual_time := maxf((5 - run.first_frame) / run.fps, run.end_time) if animated else 0.0
	hero.animation_player.play_timed_action(animated, run.fps, visual_time,
		skill != null and skill.loop_animation, skill != null and skill.hold_last_frame, run.first_frame)
	if skill and skill.hide_hero:
		hero.set_action_hidden(true)
	var start_area := _action_area(run, run.point) if skill else null
	var start_point := start_area.origin - skill.area_world_offset if start_area else run.point
	if skill and skill.action == HeroSkill.Action.SUMMON:
		start_point = run.point
	_publish_vfx(arena, hero, run, VFX.START, start_point, start_area)
	action.emit(hero, &"skill" if special else &"attack")
	_update_execution(hero, arena, run)


func _update_execution(hero: CombatHero, arena: ArenaCombat, run: Execution) -> void:
	while run.next_hit < run.hits.size() and run.elapsed + EPSILON >= run.hits[run.next_hit]:
		var first := run.next_hit == 0
		run.next_hit += 1
		_apply(hero, arena, run, first)
		if not arena.running or hero.action_execution != run:
			return
	if run.elapsed + EPSILON >= run.end_time:
		hero.action_execution = null
		if run.skill and run.skill.hide_hero:
			hero.set_action_hidden(false)
		hero.finish_combat_action()


func _apply(hero: CombatHero, arena: ArenaCombat, run: Execution, first: bool) -> void:
	var skill := run.skill
	var source := hero.spawn_id
	var kind := &"skill_damage" if run.special else &"basic_damage"
	var power := run.power
	if not run.special:
		var bonus := hero.mastery_bonus(&"mastery_basic_damage")
		if hero.run_passives != null:
			if hero.loadout.hero_class.attack == HeroConfig.Attack.MELEE:
				bonus += hero.run_passives.relics.amount(&"blade_of_the_fallen", "damage")
			else:
				bonus += hero.run_passives.amount(SoulChoices.Card.MARKSMANS_FOCUS)
		power *= 1.0 + bonus

	var target_valid := is_instance_valid(run.target) and run.target.is_targetable()
	var target_in_range := target_valid and run.target.within_reach(run.origin, run.reach + CombatHero.ATTACK_TOLERANCE)
	var tracks_ground_target := run.special and skill != null and skill.action == HeroSkill.Action.TARGET_AREA
	var point := run.target.global_position if target_in_range or (tracks_ground_target and target_valid) else run.point
	if first and skill and skill.action == HeroSkill.Action.GRASP:
		point = _grasp_center(arena.enemy_targets(), run, point)
	if skill == null:
		if not target_in_range:
			return
		if hero.loadout.hero_class.attack == HeroConfig.Attack.MELEE:
			damage(run.target, power, source, kind, null, false, run.boss_scale)
		else:
			arena._fire_projectile(hero, hero.hit_point.global_position, run.target,
				hero.loadout.projectile_speed, power, true,
				_basic_impact.bind(power, source, run.boss_scale))
		return
	var area := _action_area(run, point)
	var effect_point := run.point if skill.action == HeroSkill.Action.SUMMON else area.origin - skill.area_world_offset
	if first:
		if skill.hold_last_frame:
			hero.animation_player.hold_action_frame()
		_publish_vfx(arena, hero, run, VFX.APPLY, effect_point, area)
	match skill.action:
		HeroSkill.Action.SUMMON:
			_summon(hero, arena, run, power)
		HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT:
			_apply_support(hero, arena, run, area)
		HeroSkill.Action.MISSILE, HeroSkill.Action.FLASK:
			if target_in_range or (skill.action == HeroSkill.Action.FLASK and not target_valid):
				_launch(hero, arena, run, point, power, kind)
		HeroSkill.Action.SINGLE, HeroSkill.Action.TWIN:
			if target_in_range:
				arena.visuals.add_action_impact(skill, run.target.global_position)
				damage(run.target, _amount(skill, power, skill.damage), source, kind, null, false, run.boss_scale)
		_:
			_apply_area(arena, run, area, power, source, kind, first)
	if first and skill.damage_reduction > 0.0:
		hero.set_status(&"shield_bash", SkillStatus.new(skill.duration, source, skill.damage_reduction))


func _grasp_center(enemies: Array, run: Execution, fallback: Vector2) -> Vector2:
	var skill := run.skill
	var best := fallback
	var largest := 0
	var area := _action_area(run, Vector2.ZERO)
	var offset := area.origin
	for candidate: CombatTarget in in_radius(enemies, run.origin, run.reach):
		area.origin = candidate.global_position + offset
		var count := area.count_targets(enemies, skill.limit)
		if count > largest:
			best = candidate.global_position
			largest = count
		if skill.limit > 0 and largest >= skill.limit:
			break
	return best


func _action_area(run: Execution, target_point: Vector2) -> HeroActionArea:
	var skill := run.skill
	var center := run.origin
	if skill.action in [HeroSkill.Action.GRASP, HeroSkill.Action.TARGET_AREA, HeroSkill.Action.FLASK,
			HeroSkill.Action.MISSILE, HeroSkill.Action.SINGLE, HeroSkill.Action.TWIN]:
		center = target_point
	return HeroActionArea.from_skill(skill, center, run.direction, run.reach + CombatHero.ATTACK_TOLERANCE)


func _amount(skill: HeroSkill, power: float, multiplier: float) -> float:
	return maxf(0.0, skill.flat_damage + power * multiplier)


func _apply_area(arena: ArenaCombat, run: Execution, area: HeroActionArea, power: float, source: int,
		kind: StringName, first: bool) -> void:
	var skill := run.skill
	if first and skill.leaves_damage_area():
		if _add_placed_areas(arena, run, area, power, source):
			return
		persistent_areas.add_hero_damage(area, skill, power, source, run.boss_scale)
		arena.visuals.queue_redraw()
	else:
		arena.visuals.add_action_area(skill, area)
	if skill.initial_damage_scale <= 0.0:
		return
	var targets := area.targets(arena.enemy_targets(), skill.limit)
	for index in targets.size():
		if not arena.running:
			break
		var unit := targets[index]
		var multiplier := skill.damage
		if index > 0 and skill.action == HeroSkill.Action.LINE and not skill.leaves_damage_area() and skill.secondary > 0.0:
			multiplier = skill.secondary
		damage(unit, _amount(skill, power, multiplier) * skill.initial_damage_scale, source, kind, null, false, run.boss_scale)


func _add_placed_areas(arena: ArenaCombat, run: Execution, area: HeroActionArea, power: float,
		source: int) -> bool:
	var skill := run.skill
	var has_placements := false
	for visual: HeroActionEffect in skill.effects:
		if (visual == null or visual.event != VFX.APPLY or visual.origin != HeroActionEffect.Origin.GROUND
				or visual.placement_damage_radius_ratio <= 0.0 or visual.placements.is_empty()):
			continue
		has_placements = true
		for index in visual.placements.size():
			var circle := HeroActionArea.new()
			circle.uses_impact_point = area.uses_impact_point
			circle.shape = HeroSkill.Action.CIRCLE
			circle.origin = visual.placement_point(area.origin, skill.radius, index)
			circle.radius = skill.radius * visual.placement_damage_radius_ratio
			var zone := persistent_areas.add_hero_damage(circle, skill, power, source, run.boss_scale)
			zone.starts_at = visual.placement_delay(index)
			zone.duration = zone.starts_at + visual.sequence_duration()
			zone.next_pulse = zone.starts_at
			zone.initial_damage = _amount(skill, power, skill.damage) * skill.initial_damage_scale
	if has_placements:
		advance_damage_areas(arena.enemy_targets(), 0.0)
		arena.visuals.queue_redraw()
	return has_placements


func _launch(hero: CombatHero, arena: ArenaCombat, run: Execution, point: Vector2, power: float,
		kind: StringName) -> void:
	var skill := run.skill
	var speed := skill.projectile_speed if skill.projectile_speed > EPSILON else hero.loadout.projectile_speed
	var fixed_point := Vector2.INF
	if skill.action == HeroSkill.Action.FLASK:
		fixed_point = point + skill.projectile_landing_offset
	# Flasks keep their ground destination even when the original target died during windup.
	var target: CombatTarget
	if is_instance_valid(run.target) and run.target.is_targetable():
		target = run.target
	if target == null and not fixed_point.is_finite():
		return
	var projectile := arena._fire_projectile(hero, hero.hit_point.global_position, target, speed, power,
		hero.loadout.hero_class.attack == HeroConfig.Attack.MAGIC,
		_impact.bind(hero, arena, run, power, kind), fixed_point)
	projectile.skill = skill
	projectile.arc_height = skill.projectile_arc
	projectile.visual_offset = skill.projectile_visual_offset
	for visual: HeroActionEffect in skill.effects:
		if visual != null and visual.event == VFX.FLIGHT and visual.valid_sheet():
			projectile.sprite_effect = true
	_publish_vfx(arena, hero, run, VFX.FLIGHT, point, null, projectile)


func _basic_impact(target: CombatTarget, _position: Vector2, power: float, source: int, boss_scale: float) -> void:
	damage(target, power, source, &"basic_damage", null, false, boss_scale)


func _impact(target: CombatTarget, point: Vector2, hero: CombatHero, arena: ArenaCombat, run: Execution,
		power: float, kind: StringName) -> void:
	if not is_instance_valid(hero) or not hero.health.is_alive() or not arena.running:
		return
	var skill := run.skill
	var source := hero.spawn_id
	var area := _action_area(run, target.global_position if skill.action != HeroSkill.Action.FLASK and
		is_instance_valid(target) else point)
	_publish_vfx(arena, hero, run, VFX.IMPACT, point if skill.action == HeroSkill.Action.MISSILE else area.origin - skill.area_world_offset, area, target)
	if skill.action == HeroSkill.Action.FLASK:
		_apply_area(arena, run, area, power, source, kind, true)
		return
	if is_instance_valid(target) and target.is_targetable():
		arena.visuals.add_action_impact(skill, point)
		damage(target, _amount(skill, power, skill.damage), source, kind, null, false, run.boss_scale)
	if skill.radius > 0.0 and skill.secondary > 0.0 and arena.running:
		arena.visuals.add_action_area(skill, area)
		var others := area.targets(arena.enemy_targets(), 0)
		others.erase(target)
		if skill.limit > 0 and others.size() > skill.limit:
			others.resize(skill.limit)
		for unit: CombatTarget in others:
			damage(unit, _amount(skill, power, skill.secondary), source, kind, null, false, run.boss_scale)


func _apply_support(hero: CombatHero, arena: ArenaCombat, run: Execution, area: HeroActionArea) -> void:
	var skill := run.skill
	var source := hero.spawn_id
	arena.visuals.add_action_area(skill, area)
	for ally: CombatHero in area.targets(arena._heroes, skill.limit):
		var applied := false
		match skill.action:
			HeroSkill.Action.HEAL:
				var devotion := hero.run_passives.amount(SoulChoices.Card.SACRED_DEVOTION) if hero.run_passives != null else 0.0
				var before := ally.health.current
				ally.health.heal(ally.health.maximum * skill.magnitude * (1.0 + devotion), source)
				var blessing := _grant_buff(ally, &"blessing", skill.duration, source, skill.blessing_power)
				applied = blessing or ally.health.current > before
			HeroSkill.Action.ANTHEM:
				applied = _grant_buff(ally, &"anthem", skill.duration, source, skill.magnitude)
			HeroSkill.Action.JUDGMENT:
				var shield := ally.health.maximum * skill.magnitude
				if shield > 0.0 and shield >= ally.health.shield:
					ally.health.shield = shield
					ally.health.shield_source = source
					ally.set_status(&"shield", SkillStatus.new(skill.duration, source))
					applied = true
		if applied:
			_publish_vfx(arena, hero, run, VFX.ALLY, ally.global_position, null, ally)


func _grant_buff(ally: CombatHero, key: StringName, duration: float, source: int, value: float) -> bool:
	var previous: SkillStatus = ally.statuses.get(key)
	if previous and previous.magnitude > value:
		return false
	ally.set_status(key, SkillStatus.new(duration, source, value))
	return true


func _summon_count(hero: CombatHero, arena: ArenaCombat) -> int:
	var count := 0
	for ally: CombatHero in arena._heroes:
		if ally.summoner_id == hero.spawn_id:
			count += 1
	return count


func _summon_point(hero: CombatHero, arena: ArenaCombat) -> Vector2:
	var origin := hero.global_position
	var point := origin + Vector2(24, -12 if _summon_count(hero, arena) == 0 else 12)
	return origin + Vector2(-24, 0) if arena.arena.tower.get_footprint().grow(10.0).has_point(point) else point


func _summon(hero: CombatHero, arena: ArenaCombat, run: Execution, power: float) -> void:
	if _summon_count(hero, arena) >= run.skill.limit:
		return
	var summon := spawn_skeleton(arena, run.point, hero.spawn_id, hero.health.maximum, power, run.skill,
		hero.mastery_bonus(&"mastery_summon_frequency"))
	if summon != null:
		action.emit(hero, &"summon")


func spawn_skeleton(arena: ArenaCombat, point: Vector2, owner_id: int, max_hp: float,
		power: float, skill: HeroSkill, frequency := 0.0) -> CombatHero:
	var summon := arena.add_hero(skeleton_loadout(max_hp, power, skill, frequency), point, owner_id)
	if summon != null:
		summon.life_remaining = skill.duration
		summon.life_maximum = skill.duration
		summon.visual_indicators_changed.emit(summon)
	return summon


func skeleton_loadout(max_hp: float, power: float, skill: HeroSkill, frequency := 0.0) -> HeroLoadout:
	var inheritance := ADAPTER.summon_inheritance(max_hp, power, skill)
	inheritance.basic_frequency = frequency
	return HeroLoadout.for_summon(SKELETON, inheritance)


func _publish_vfx(arena: ArenaCombat, hero: CombatHero, run: Execution, event: HeroActionEffect.Event,
		point: Vector2, area: HeroActionArea = null, subject: Node2D = null) -> void:
	if run.skill == null:
		return
	for visual: HeroActionEffect in run.skill.effects:
		if visual == null or visual.event != event:
			continue
		var base := point
		var anchor: Node2D
		match visual.origin:
			HeroActionEffect.Origin.HERO:
				base = hero.global_position
				anchor = hero if visual.follow else null
			HeroActionEffect.Origin.TARGET:
				var unit := subject if subject is CombatUnit else run.target
				if is_instance_valid(unit) and event != VFX.IMPACT:
					base = unit.global_position
					anchor = unit if visual.follow else null
			HeroActionEffect.Origin.TARGET_CENTER:
				var unit := subject as CombatTarget if is_instance_valid(subject) else null
				if unit == null and is_instance_valid(run.target):
					unit = run.target
				if unit != null:
					base = unit.to_global(unit.get_sprite_rect().get_center())
					anchor = unit if visual.follow else null
			HeroActionEffect.Origin.WEAPON:
				var animation := hero.animation_player.profile
				var offset := animation.thrust_origin if animation else Vector2(0, -26)
				if hero.sprite.flip_h:
					offset.x = -offset.x
				base = hero.to_global(offset)
				anchor = hero if visual.follow else null
			HeroActionEffect.Origin.PROJECTILE:
				anchor = subject as CombatProjectile
		if is_instance_valid(anchor) and not anchor is CombatProjectile:
			base -= anchor.global_position
		var delay := 0.0
		if event == VFX.START and run.skill.action != HeroSkill.Action.SUMMON:
			delay = maxi(0, visual.emission_frame - run.first_frame) / run.fps
		arena.visuals.action_visuals.emit_effect(visual, hero, base, run.direction, anchor,
			run.skill.radius if area else 0.0, delay, run.skill.duration)


func advance_unit(hero: CombatHero, delta: float) -> void:
	for key: StringName in hero.statuses.keys():
		var status: SkillStatus = hero.statuses[key]
		if status.interval > 0.0 and status.pulse.is_valid():
			status.next_tick -= minf(delta, status.remaining)
			while status.next_tick <= EPSILON:
				if not hero.is_held():
					status.pulse.call(hero, status.magnitude)
				status.next_tick += status.interval
		status.remaining -= delta
		if status.remaining <= EPSILON or (key == &"shield" and hero.health.shield <= 0.0):
			if key == &"shield":
				hero.health.shield = 0.0
			hero.remove_status(key)


func advance_hero(hero: CombatHero, delta: float) -> bool:
	hero.special_remaining = maxf(0.0, hero.special_remaining - delta)
	var run := hero.action_execution
	if run == null:
		return false
	run.elapsed += delta
	_update_execution(hero, hero.skill_arena, run)
	return true


func advance_damage_areas(enemies: Array, delta: float) -> void:
	persistent_areas.advance(delta, _pulse_damage_area.bind(enemies))


func _pulse_damage_area(area: PersistentDamageAreas.Area, amount: float, periodic: bool,
		enemies: Array) -> void:
	if area.pulse_callback.is_valid():
		area.pulse_callback.call()
		return
	var targets := area.geometry.targets(enemies, area.limit) if area.geometry else in_radius(enemies, area.center, area.radius, area.limit)
	for unit: CombatTarget in targets:
		damage(unit, amount, area.source, &"skill_damage", null, periodic, area.boss_scale)
	if area.card_effect != null:
		card_area_pulsed.emit(area)
	elif area.geometry == null:
		effect.emit(&"area", area.skill, area.center, area.center, area.radius)


func damage(unit: CombatTarget, amount: float, source: int, kind: StringName = &"damage",
		skill: HeroSkill = null, periodic := false, boss_scale := 1.0) -> void:
	if not is_instance_valid(unit) or not unit.is_targetable() or amount <= 0.0:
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
			hit.emit(source, unit, &"dot" if periodic else kind, 0.0)
	if skill:
		var point := unit.impact_position()
		effect.emit(&"tick" if kind == &"dot" else &"impact", skill, point, point, 0.0)


static func in_radius(units: Array, origin: Vector2, radius: float, limit: int = 0) -> Array[CombatTarget]:
	var geometry := HeroActionArea.new()
	geometry.origin = origin
	geometry.radius = radius
	return geometry.targets(units, limit)
