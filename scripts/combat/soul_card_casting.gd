class_name SoulCardCasting
extends RefCounted

const Card := SoulChoices.Card
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_rng.seed = seed_value ^ 0x43415244


func activate(combat: ArenaCombat, card: int, choices: SoulChoices) -> void:
	var rule := SoulChoices.active_effect(card)
	var reach := choices.effective_radius(card)
	var duration := choices.effective_duration(card)
	if card == Card.TIME_DISTORTION:
		combat.activate_time_distortion(rule, duration)
		return
	var healing := choices.effective_heal_fraction(card)
	if card in [Card.METEOR, Card.THUNDERSTRIKE]:
		var count := rule.impact_count if card == Card.METEOR else ceili(duration / rule.impact_interval)
		_barrage(combat, rule, reach, choices.effective_damage(card), count)
		return
	if card == Card.ARROW_RAIN:
		_skeleton_army(combat, rule)
		return
	if card == Card.INFERNO:
		var tower := combat.arena.tower.global_position
		var enemy := CombatTarget.closest(combat.enemy_targets(), tower, tower, INF)
		var center := enemy.global_position if enemy != null else tower
		_area(combat, rule, center, reach, duration, choices.effective_damage(card), enemy)
		return
	var target := SoulCardTargeting.resolve_near_tower(combat, rule.target, reach, _rng,
		rule.activation_min_radius, rule.activation_max_radius) if rule.activation_max_radius > 0.0 \
		else SoulCardTargeting.resolve(combat, rule.target, reach, _rng)
	var visual := combat.visuals.card_effects
	match card:
		Card.DIVINE_JUDGMENT:
			combat.freeze_enemies(target.center, reach, duration, rule)
			visual.flash(rule, target.center, reach, null, true)
			visual.play(rule.sprite, target.center)
		Card.ABYSSAL_RIFT:
			if target.center.is_finite():
				_area(combat, rule, target.center, reach, duration, choices.effective_damage(card))
		Card.DIVINE_HEALING:
			for hero in target.heroes:
				var status := SkillStatus.new(duration, 0, healing)
				status.interval = rule.pulse_interval
				status.next_tick = rule.pulse_interval
				status.pulse = _heal_hero.bind(visual, rule)
				hero.set_status(&"divine_healing", status)
		Card.SACRED_GROUND:
			for hero in target.heroes:
				hero.health.heal(hero.health.maximum * healing)
			if target.center.is_finite():
				visual.flash(rule, target.center, reach, null, true)
		Card.BATTLE_FURY:
			for hero in target.heroes:
				var status := SkillStatus.new(duration, 0, rule.attack_bonus)
				status.secondary_magnitude = rule.attack_speed_bonus
				hero.set_status(&"battle_fury", status)
				visual.follow(rule, hero, &"battle_fury")
		Card.GUARDIAN_BLESSING:
			for hero in target.heroes:
				hero.set_status(&"guardian_blessing", SkillStatus.new(duration, 0, rule.damage_reduction))
				visual.follow(rule, hero, &"guardian_blessing")
		Card.TOWER_RESTORATION:
			var tower := combat.arena.tower
			if tower.health.is_alive():
				tower.health.heal(tower.health.maximum * healing)
				visual.flash(rule, target.center, 24.0)
		Card.ARCANE_RENEWAL:
			for hero in target.heroes:
				hero.special_remaining = 0.0
				visual.flash(rule, hero.global_position, 18.0, hero)


func _barrage(combat: ArenaCombat, rule: SoulCardEffect, reach: float, damage: float, count: int) -> void:
	var event_delay := rule.sprite.event_delay() if rule.sprite != null else 0.0
	for index in count:
		var strategy := SoulCardEffect.Target.ENEMY_CLUSTER if index == 0 and rule.first_impact_cluster else rule.target
		var point := SoulCardTargeting.resolve_near_tower(combat, strategy, reach, _rng,
			rule.activation_min_radius, rule.activation_max_radius).center if rule.activation_max_radius > 0.0 \
			else SoulCardTargeting.resolve(combat, strategy, reach, _rng).center
		if not point.is_finite():
			continue
		var delay := index * rule.impact_interval
		combat.visuals.card_effects.play(rule.sprite, point, delay)
		combat.skills.persistent_areas.after(delay + event_delay,
			_impact.bind(combat, rule, point, reach, damage))


func _impact(combat: ArenaCombat, rule: SoulCardEffect, point: Vector2, reach: float, damage: float) -> void:
	for unit in HeroSkills.in_radius(combat.enemy_targets(), point, reach):
		combat.skills.damage(unit, damage, 0, &"skill_damage")
	if combat.running:
		combat.visuals.card_effects.flash(rule, point, reach, null, true)


func _skeleton_army(combat: ArenaCombat, rule: SoulCardEffect) -> void:
	var baseline := HeroLoadout.new()
	baseline.hero_class = rule.summon_reference
	var skill := baseline.effective_skill
	var setup := combat.skills.skeleton_loadout(baseline.max_hp, baseline.attack_damage, skill)
	var points := combat.find_skeleton_ring(setup, rule.summon_ring_radius)
	for index in points.size():
		var point := points[index]
		var z_offset := rule.sprite.z_index if rule.sprite != null else 0
		var portal_z := combat.arena.tower.z_index + (-1 if index < 2 else 1) + z_offset
		combat.visuals.card_effects.play(rule.sprite, point, 0.0, 0.0, null, portal_z)
		var delay := rule.sprite.event_delay() if rule.sprite != null else 0.0
		combat.skills.persistent_areas.after(delay,
			_materialize.bind(combat, point, baseline, skill))


func _materialize(combat: ArenaCombat, point: Vector2, baseline: HeroLoadout, skill: HeroSkill) -> void:
	# Negative ownership identifies card summons without touching any hero's summon cap.
	combat.skills.spawn_skeleton(combat, point, -1, baseline.max_hp, baseline.attack_damage, skill)


func _area(combat: ArenaCombat, rule: SoulCardEffect, point: Vector2, reach: float,
		duration: float, damage: float, target: CombatTarget = null) -> void:
	var skill := HeroSkill.new()
	skill.radius = reach
	skill.duration = duration
	skill.tick_interval = rule.pulse_interval
	skill.secondary = damage
	skill.limit = 0
	var area := combat.skills.persistent_areas.add(point, skill, 1.0, 0)
	if area != null:
		area.card_effect = rule
		if rule.pulse_limit > 0:
			area.pulses_left = floori(rule.pulse_limit * duration / rule.duration + PersistentDamageAreas.EPSILON)
		if rule.pull_speed > 0.0 and rule.visual == SoulCardEffect.Visual.BLACK_HOLE:
			combat.lightweight_enemies.black_holes.append(area)
		if rule.travel_speed > 0.0:
			area.move_callback = _move_tornado.bind(combat)
			area.tracked_target = target
			area.retarget_remaining = rule.retarget_interval
		if rule.sprite != null:
			combat.visuals.card_effects.play(rule.sprite, point, 0.0,
				duration + rule.sprite.scale_out, area)
		combat.visuals.card_effects.area(area)


func _move_tornado(area: PersistentDamageAreas.Area, delta: float, combat: ArenaCombat) -> void:
	area.retarget_remaining -= delta
	if area.retarget_remaining <= 0.0:
		area.tracked_target = CombatTarget.closest(combat.enemy_targets(), area.center, area.center,
			area.card_effect.retarget_radius)
		area.retarget_remaining = maxf(0.05, area.card_effect.retarget_interval)
	if is_instance_valid(area.tracked_target) and area.tracked_target.is_targetable():
		area.center = area.center.move_toward(area.tracked_target.global_position, area.card_effect.travel_speed * delta)


func _heal_hero(hero: CombatHero, fraction: float, visual: SoulCardVisuals, rule: SoulCardEffect) -> void:
	hero.health.heal(hero.health.maximum * fraction)
	visual.flash(rule, hero.global_position, 18.0, hero)
