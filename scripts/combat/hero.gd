class_name CombatHero
extends CombatUnit

signal progression_changed

enum State { REPOSITION, PATROL, REASSESS, CHASE, ATTACK, DEATH, RECOVERY, HIT, RETURN }

const ATTACK_TOLERANCE := 0.001
const PATROL_STEP := 26.0
const PATROL_INTERVAL_MIN_FACTOR := 0.65
const PATROL_INTERVAL_MAX_FACTOR := 1.45
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")

var loadout: HeroLoadout
var skill: HeroSkill
var basic: HeroSkill
var skill_cdr: float
var skill_arena: ArenaCombat
var special_remaining: float
var action_execution: HeroSkills.Execution
var action_hidden := false
var summoner_id: int
var life_remaining: float
var life_maximum: float
var movement_recovery_remaining: float
var hit_remaining: float
var stagger_protection_remaining: float
var hit_seconds: float
var run_level := 1
var run_xp := 0.0
var level_flash := 0.0
var awakening_flash := 0.0
var level_badge: HeroLevelBadge

@onready var animation_player: HeroAnimationPlayer = $Sprite2D
var _effective_attack: float
var _basic_clock_rate := 1.0
var _basic_range_squared := ATTACK_TOLERANCE * ATTACK_TOLERANCE
var _basic_reach: float:
	set(value):
		_basic_reach = value
		var reach := value + ATTACK_TOLERANCE
		_basic_range_squared = reach * reach
var _skill_reach: float
var _skill_cooldown: float
var _level_values: AttributeResolver.Resolution


var run_passives: SoulChoices
var _bloodstained := false
var _level_growth := PackedFloat64Array([0.10, 0.05, 0.05])
var _legacy_skill_cdr := 0.0


func basic_interval() -> float:
	var interval := _level_values.value(AttributeResolver.Scope.ATTRIBUTE, &"attack_interval") \
		if _level_values != null else loadout.attack_interval
	return maxf(interval, run_passives.basic_interval_floor * _basic_clock_rate) if run_passives != null else interval


func movement_speed() -> float:
	return _level_values.value(AttributeResolver.Scope.ATTRIBUTE, &"move_speed") \
		if _level_values != null else loadout.move_speed


func apply_run_level(level: int, xp: float, growth: PackedFloat64Array) -> bool:
	if not health.is_alive() or summoner_id != 0 or growth.size() != 3:
		return false
	if level > run_level:
		_level_growth = growth.duplicate()
		var previous_level := run_level
		run_level = level
		if not _resolve_run_attributes(level, true):
			run_level = previous_level
			return false
		if run_passives != null:
			_update_passive_reduction()
		level_flash = 0.6
	run_xp = xp
	progression_changed.emit()
	return true


func apply_run_passives(passives: SoulChoices) -> void:
	run_passives = passives
	health.healing_received_bonus = passives.relics.amount(&"ashen_chalice", "heal_received")
	if passives.relics.amount(&"heart_of_the_phoenix", "heal_to") > 0.0:
		health.intercept_fatal_damage = passives.relics.intercept_fatal_damage
	if passives.relics.amount(&"bloodstained_banner", "hp_below") > 0.0:
		if not health.changed.is_connected(_update_bloodstained):
			health.changed.connect(_update_bloodstained)
		_update_bloodstained(health.current, health.maximum)
	_resolve_run_attributes(run_level, false)
	var cdr := minf(passives.cdr_cap, _legacy_skill_cdr + mastery_bonus(&"mastery_skill_cdr_bonus")
		+ passives.amount(SoulChoices.Card.ARCANE_MASTERY)
		+ passives.relics.amount(&"runic_talisman", "cooldown_reduction_pp"))
	if cdr != skill_cdr:
		set_skill_cdr(_legacy_skill_cdr)
	var reach_bonus := passives.amount(SoulChoices.Card.EXTENDED_REACH)
	var permanent := loadout.resolved_profile()
	if reach_bonus == 0.0:
		_basic_reach = permanent.basic_reach
		_skill_reach = permanent.skill_reach
	else:
		var reach := loadout.attack_reach * (1.0 + reach_bonus)
		var base := loadout.hero_class.attack_reach
		var basic_reference := basic.attack_reach_for(loadout.attack_reach, base) if basic else loadout.attack_reach
		_basic_reach = (basic.attack_reach_for(reach, base) if basic else reach) \
			+ basic_reference * mastery_bonus(&"mastery_basic_reach")
		_skill_reach = skill.attack_reach_for(reach, base) if skill else reach
	var base_reach := basic.attack_reach_for(loadout.attack_reach, loadout.hero_class.attack_reach) \
		if basic else loadout.attack_reach
	_basic_reach += base_reach * _ranged_relic_bonus("reach")
	_update_passive_reduction()
	health.damage_reduction_cap = passives.damage_reduction_cap


func _update_passive_reduction() -> void:
	health.passive_reduction = mastery_bonus(&"mastery_damage_reduction") + run_passives.amount(SoulChoices.Card.IRON_WILL)
	if run_level == int(run_passives.relics.amount(&"black_iron_idol", "level")):
		health.passive_reduction += run_passives.relics.amount(&"black_iron_idol", "damage_reduction")


func _update_bloodstained(current: float, maximum: float) -> void:
	var active := current > 0.0 and current < maximum * run_passives.relics.amount(&"bloodstained_banner", "hp_below")
	if active == _bloodstained:
		return
	_bloodstained = active
	var attack := _resolve_attack(loadout.attack_damage, statuses.get(&"blessing"),
		statuses.get(&"anthem"), statuses.get(&"battle_fury"))
	if attack.errors.is_empty():
		_publish_attack(attack)


func _ranged_relic_bonus(field: String) -> float:
	if run_passives == null or loadout.hero_class.attack == HeroConfig.Attack.MELEE:
		return 0.0
	return run_passives.relics.amount(&"eye_of_the_hunt", field)


func _resolve_run_attributes(level: int, full_heal: bool) -> bool:
	var extra: Dictionary[StringName, float] = {}
	if run_passives != null:
		var hp_bonus := run_passives.amount(SoulChoices.Card.VITALITY) \
			+ float(run_passives.monster_bonuses.get(&"hero_vitality", 0.0))
		if loadout.hero_class.attack == HeroConfig.Attack.MELEE:
			hp_bonus += run_passives.amount(SoulChoices.Card.VANGUARD)
		extra[&"max_hp"] = hp_bonus
		extra[&"move_speed"] = run_passives.amount(SoulChoices.Card.SWIFT_SOULS)
	var candidate := ADAPTER.resolve_hero_level(loadout.resolved_profile(), level - 1,
		_level_growth[0], _level_growth[1], _level_growth[2], extra)
	var maximum := candidate.value(AttributeResolver.Scope.ATTRIBUTE, &"max_hp")
	var attack := _resolve_attack(candidate.value(AttributeResolver.Scope.ATTRIBUTE, &"attack_damage"),
		statuses.get(&"blessing"), statuses.get(&"anthem"), statuses.get(&"battle_fury"), level)
	if not candidate.errors.is_empty() or not attack.errors.is_empty() or maximum <= 0.0 \
			or candidate.value(AttributeResolver.Scope.ATTRIBUTE, &"attack_interval") <= 0.0 \
			or candidate.value(AttributeResolver.Scope.ATTRIBUTE, &"move_speed") <= 0.0:
		return false
	_level_values = candidate
	_publish_attack(attack)
	if full_heal:
		health.maximum = maximum
		if _held:
			_held_level_heal = true
			health.changed.emit(health.current, maximum)
		elif health.current < maximum:
			health.heal(maximum, 0, false)
		else:
			health.current = maximum
			health.changed.emit(maximum, maximum)
	elif health.maximum != maximum:
		health.resize_preserving_loss(maximum)
	return true

func effective_attack() -> float:
	return _effective_attack


func boss_damage_scale() -> float:
	if run_passives == null:
		return 1.0
	return 1.0 + run_passives.amount(SoulChoices.Card.GIANT_SLAYER) \
		+ run_passives.relics.amount(&"demon_hunters_sigil", "damage")


func attack_rate_multiplier() -> float:
	return _basic_clock_rate


func effective_reach() -> float:
	return _basic_reach


func skill_reach() -> float:
	return _skill_reach


func skill_cooldown() -> float:
	return _skill_cooldown


func skill_charge() -> float:
	return ADAPTER.skill_charge(_skill_cooldown, special_remaining)


func mastery_bonus(field: StringName) -> float:
	return loadout.resolved_profile().attributes.value(AttributeResolver.Scope.ATTRIBUTE, field)


func set_skill_cdr(value: float) -> void:
	if not is_finite(value):
		push_warning("Skill CDR inválido para %s." % loadout.hero_class.id)
		return
	var charge := skill_charge()
	_legacy_skill_cdr = clampf(value, 0.0, ADAPTER.SKILL_CDR_MAX)
	skill_cdr = _legacy_skill_cdr + mastery_bonus(&"mastery_skill_cdr_bonus")
	if run_passives != null:
		skill_cdr = minf(run_passives.cdr_cap, skill_cdr + run_passives.amount(SoulChoices.Card.ARCANE_MASTERY)
			+ run_passives.relics.amount(&"runic_talisman", "cooldown_reduction_pp"))
	_skill_cooldown = skill.cooldown * (1.0 - skill_cdr) if skill else 0.0
	special_remaining = ADAPTER.remaining_at_charge(_skill_cooldown, charge)


func set_status(key: StringName, status: SkillStatus) -> void:
	if _update_attack_condition(key, status):
		super(key, status)
		if key in [&"guardian_blessing", &"shield_bash"]:
			_refresh_guard()


func remove_status(key: StringName) -> void:
	if statuses.has(key) and _update_attack_condition(key, null):
		super(key)
		if key in [&"guardian_blessing", &"shield_bash"]:
			_refresh_guard()


func _refresh_guard() -> void:
	var blessing: SkillStatus = statuses.get(&"guardian_blessing")
	var bash: SkillStatus = statuses.get(&"shield_bash")
	health.guardian_reduction = (blessing.magnitude if blessing else 0.0) + (bash.magnitude if bash else 0.0)


func _update_attack_condition(key: StringName, status: SkillStatus) -> bool:
	if key not in [&"blessing", &"anthem", &"battle_fury"]:
		return true
	var previous: SkillStatus = statuses.get(key)
	if previous != null and status != null and previous.magnitude == status.magnitude \
			and previous.secondary_magnitude == status.secondary_magnitude:
		return true
	var blessing: SkillStatus = status if key == &"blessing" else statuses.get(&"blessing")
	var anthem: SkillStatus = status if key == &"anthem" else statuses.get(&"anthem")
	var fury: SkillStatus = status if key == &"battle_fury" else statuses.get(&"battle_fury")
	var power := _level_values.value(AttributeResolver.Scope.ATTRIBUTE, &"attack_damage") \
		if _level_values != null else loadout.attack_damage
	var resolved := _resolve_attack(power, blessing, anthem, fury)
	if not resolved.errors.is_empty():
		push_warning("Modificador temporário rejeitado: %s" % str(resolved.errors))
		return false
	_publish_attack(resolved)
	return true


func _resolve_attack(power: float, blessing: SkillStatus, anthem: SkillStatus,
		fury: SkillStatus, level := 0) -> AttributeResolver.Resolution:
	if run_passives != null:
		var current_level := run_level if level == 0 else level
		var evolutions := current_level - 1
		var relic_attack := run_passives.relics.amount(&"bloodstained_banner", "attack") if _bloodstained else 0.0
		if current_level == int(run_passives.relics.amount(&"soul_of_the_ancients", "level")):
			relic_attack += run_passives.relics.amount(&"soul_of_the_ancients", "attack")
		return ADAPTER.resolve_attack_conditions(loadout.attack_damage,
			_level_growth[0] * evolutions + run_passives.amount(SoulChoices.Card.WARRIORS_MIGHT)
				+ relic_attack + (blessing.magnitude if blessing else 0.0),
			mastery_bonus(&"mastery_basic_frequency") + run_passives.amount(SoulChoices.Card.BATTLE_TEMPO)
				+ _ranged_relic_bonus("frequency") + (anthem.magnitude if anthem else 0.0),
			fury.magnitude if fury else 0.0, fury.secondary_magnitude if fury else 0.0)
	return ADAPTER.resolve_attack_conditions(power, blessing.magnitude if blessing else 0.0,
		mastery_bonus(&"mastery_basic_frequency") + (anthem.magnitude if anthem else 0.0),
		fury.magnitude if fury else 0.0,
		fury.secondary_magnitude if fury else 0.0)


func _publish_attack(resolved: AttributeResolver.Resolution) -> void:
	_effective_attack = resolved.values[&"ATTRIBUTE.attack_damage"]
	_basic_clock_rate = resolved.values[&"ATTRIBUTE.basic_clock_rate"]


var state: State = State.REASSESS
var _cooldown: float
var _target: CombatTarget
var _returning := false
var _patrol_heading: Vector2
var _patrol_destination: Vector2
var _patrol_remaining: float
var _patrol_rng := RandomNumberGenerator.new()
var _held := false
var _held_layer: int
var _held_mask: int
var _held_damage_enabled: bool
var _held_level_heal := false


func configure(setup: HeroLoadout, id: int) -> void:
	loadout = setup
	var profile := setup.resolved_profile()
	basic = profile.basic.copy() if profile.basic else null
	skill = profile.skill.copy() if profile.skill else null
	_basic_reach = profile.basic_reach
	_skill_reach = profile.skill_reach
	_effective_attack = setup.attack_damage
	spawn_id = id
	_patrol_rng.seed = id
	var health_node: CombatHealth = $Health
	health_node.maximum = setup.max_hp
	var visual: HeroAnimationPlayer = $Sprite2D
	visual.setup(setup.hero_class)
	var mark: Line2D = $RankMark
	mark.default_color = setup.rank_color()


func _ready() -> void:
	super()
	health.passive_reduction = mastery_bonus(&"mastery_damage_reduction")
	health.nonfatal_damage.connect(_react_to_hit)


func get_sprite_rect() -> Rect2:
	var size := loadout.hero_class.texture.get_size()
	return Rect2(Vector2(0.0, loadout.hero_class.sprite_offset_y) - size * 0.5, size)


func _react_to_hit() -> void:
	if not animation_player.profile or hit_remaining > 0.0 or stagger_protection_remaining > 0.0 \
			or skill_arena.hit_duration <= 0.0:
		return
	hit_remaining = skill_arena.hit_duration
	state = State.HIT
	velocity = Vector2.ZERO
	animation_player.advance_locomotion(0.0, movement_speed(), true)
	animation_player.show_hit(hit_remaining)


func advance_hit_and_animation(delta: float) -> void:
	if level_badge != null and level_badge.advance(delta):
		var action_visuals := skill_arena.visuals.action_visuals
		action_visuals.cancel_effect(self, HeroLevelBadge.EFFECT)
		action_visuals.emit_effect(HeroLevelBadge.EFFECT, self, Vector2.ZERO, Vector2.RIGHT, self)
	if level_flash > 0.0:
		level_flash = maxf(0.0, level_flash - delta)
	if awakening_flash > 0.0:
		awakening_flash = maxf(0.0, awakening_flash - delta)
	var was_protected := stagger_protection_remaining > 0.0
	var interrupted := minf(delta, hit_remaining)
	hit_seconds += interrupted
	if hit_remaining > 0.0:
		hit_remaining -= interrupted
		if hit_remaining <= HeroSkills.EPSILON:
			hit_remaining = 0.0
			stagger_protection_remaining = skill_arena.stagger_protection_duration
			if state == State.HIT:
				state = State.REASSESS
	stagger_protection_remaining = maxf(0.0, stagger_protection_remaining - (delta - interrupted))
	if stagger_protection_remaining <= HeroSkills.EPSILON:
		stagger_protection_remaining = 0.0
	if was_protected != (stagger_protection_remaining > 0.0):
		refresh_stagger_reduction()
	animation_player.tick(delta, hit_remaining > 0.0)


func refresh_stagger_reduction() -> void:
	health.residual_damage_reduction = ADAPTER.stagger_reduction(skill_arena.stagger_protection_damage_reduction,
		stagger_protection_remaining > 0.0)


func can_start_action() -> bool:
	return is_targetable() and hit_remaining <= 0.0 and action_execution == null


var recruit_invocation: Node2D
var _recruit_hidden := false


func begin_recruit_invocation() -> void:
	recruit_invocation = preload("res://scripts/combat/recruit_invocation.gd").new()
	add_child(recruit_invocation)
	recruit_invocation.setup(loadout.hero_class.tier, sprite)
	_recruit_hidden = true
	set_action_hidden(true)


func advance_recruit_invocation(delta: float) -> bool:
	var revealed := recruit_invocation.advance(delta)
	var activate := _recruit_hidden and revealed
	if activate:
		_recruit_hidden = false
		set_action_hidden(false)
	if recruit_invocation.finished:
		recruit_invocation.queue_free()
		recruit_invocation = null
	return activate


func is_targetable() -> bool:
	return not _held and not _recruit_hidden and super()


func is_held() -> bool:
	return _held


func drop_collision_mask() -> int:
	return (_held_mask | _held_layer) if _held else (collision_mask | collision_layer)


func begin_hold() -> void:
	_held = true
	_held_layer = collision_layer
	_held_mask = collision_mask
	_held_damage_enabled = health.damage_enabled
	health.damage_enabled = false
	collision_layer = 0
	collision_mask = 0
	# Golpes ainda em preparação não são emitidos ao voltar do arraste.
	if action_execution != null:
		cancel_action()
		movement_recovery_remaining = maxf(movement_recovery_remaining, skill_arena.combat_movement_recovery)
	velocity = Vector2.ZERO
	hide()


func end_hold(resume_combat: bool) -> void:
	_held = false
	show()
	if resume_combat:
		collision_layer = _held_layer
		collision_mask = _held_mask
		health.damage_enabled = _held_damage_enabled
		if _held_level_heal:
			health.heal(health.maximum, 0, false)
	_held_level_heal = false


func time_to_action_hit() -> float:
	var run := action_execution
	if run == null or run.next_hit >= run.hits.size():
		return 0.0
	return maxf(0.0, run.hits[run.next_hit] - run.elapsed)


func locks_reposition() -> bool:
	if _recruit_hidden:
		return true
	return action_execution != null and action_execution.skill != null \
		and action_execution.skill.execution_duration > 0.0


func set_action_hidden(value: bool) -> void:
	action_hidden = value
	sprite.visible = not value and skill_arena.visuals.enabled(&"sprites")
	$RankMark.visible = not value


func cancel_action() -> void:
	action_execution = null
	animation_player.stop_timed_action()
	if action_hidden:
		set_action_hidden(false)


func relocate(destination: Vector2) -> void:
	global_position = destination
	_target = null
	_returning = false
	_patrol_heading = Vector2.ZERO
	if hit_remaining <= 0.0:
		state = State.REPOSITION


func finish_combat_action() -> void:
	if health.is_alive():
		velocity = Vector2.ZERO
		movement_recovery_remaining = skill_arena.combat_movement_recovery


func move_on_ground(destination: Vector2, distance: float) -> void:
	if not can_start_action() or movement_recovery_remaining > 0.0:
		velocity = Vector2.ZERO
		return
	super(destination, distance)


func advance_movement_recovery(delta: float) -> float:
	var movement_delta := maxf(0.0, delta - movement_recovery_remaining)
	movement_recovery_remaining = maxf(0.0, movement_recovery_remaining - delta)
	if movement_recovery_remaining <= HeroSkills.EPSILON:
		movement_recovery_remaining = 0.0
	if action_execution != null or movement_recovery_remaining > 0.0:
		velocity = Vector2.ZERO
	return movement_delta


func advance(delta: float, enemies: Array, tower_position: Vector2,
		footprint: Rect2, world_bounds: Rect2) -> void:
	if not is_targetable():
		return
	var previous := global_position
	_advance_ai(delta, enemies, tower_position, footprint, world_bounds)
	animation_player.advance_locomotion(previous.distance_to(global_position), movement_speed(),
		hit_remaining > 0.0)


func _advance_ai(delta: float, enemies: Array, tower_position: Vector2,
		footprint: Rect2, world_bounds: Rect2) -> void:
	var movement_delta := advance_movement_recovery(delta)
	var executing := advance_action_clock(delta)
	if hit_remaining > 0.0 or executing:
		state = State.HIT if hit_remaining > 0.0 else State.ATTACK
		return
	var field := world_bounds
	var chase := skill_arena.hero_pursuit_axes
	var recovering := movement_recovery_remaining > 0.0
	if not is_instance_valid(_target) or not _can_engage(_target, tower_position, chase):
		_target = null
	var defense := skill_arena.hero_defense_axes
	var offset_from_tower := global_position - tower_position
	var inside_edge := (defense - Vector2.ONE * skill_arena.hero_return_margin).max(Vector2.ONE)
	var return_boundary := inside_edge if _returning else defense
	_returning = _target == null and GroundArea.ellipse_distance_squared(offset_from_tower, return_boundary) > 1.00001
	if skill_arena.skills.cast(self, skill_arena):
		state = State.ATTACK
		return
	if _returning:
		state = State.RETURN
		var destination := tower_position + (offset_from_tower / inside_edge).normalized() * inside_edge
		# Um drop externo autoriza a volta a partir da posição atual, sem ampliar a perseguição.
		_move_in_field(destination, movement_speed() * movement_delta, tower_position,
			footprint, field, chase * maxf(1.0, (offset_from_tower / chase).length()))
		return
	if _target == null:
		_target = _detect_enemy(enemies, tower_position, chase, effective_reach() if recovering else 0.0)
	if _target == null:
		velocity = Vector2.ZERO
		if recovering:
			state = State.RECOVERY
		else:
			_patrol(movement_delta, tower_position, footprint, field, defense)
		return

	var enemy_position := _target.global_position
	var offset := enemy_position - global_position
	var distance_squared := GroundArea.distance_squared(offset)
	if distance_squared > _basic_range_squared:
		if recovering:
			state = State.RECOVERY
			return
		state = State.CHASE
		var destination := _bounded_position(enemy_position, tower_position, field, chase)
		var distance_to_range := offset.length() * (1.0 - effective_reach() / sqrt(distance_squared))
		var step := minf(movement_speed() * movement_delta, distance_to_range)
		_move_in_field(destination, step, tower_position, footprint, field, chase)
		return

	state = State.RECOVERY if recovering else State.ATTACK
	if _cooldown > HeroSkills.EPSILON:
		return
	var target := _target
	if not recovering and basic and basic.action == HeroSkill.Action.SINGLE and skill_arena.tower_defender_for(target) != self:
		target = _detect_enemy(enemies, tower_position, chase, effective_reach())
	if skill_arena.skills.basic_attack(self, skill_arena, target):
		state = State.ATTACK
	if not is_instance_valid(_target) or not _target.is_targetable():
		_target = null
		state = State.RECOVERY


func advance_action_clock(delta: float) -> bool:
	_cooldown = maxf(0.0, _cooldown - delta * attack_rate_multiplier())
	return skill_arena.skills.advance_hero(self, delta)


func _can_engage(enemy: CombatTarget, tower_position: Vector2, chase: Vector2) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.is_targetable() \
		and GroundArea.ellipse_distance_squared(enemy.global_position - tower_position, chase) <= 1.0


func detect_skill_target(enemies: Array) -> CombatTarget:
	if _returning:
		return null
	if is_instance_valid(_target) and skill_arena.tower_defender_for(_target) == self:
		return _target if _target.within_reach(global_position, skill_reach() + ATTACK_TOLERANCE) else null
	return _detect_enemy(enemies, skill_arena.arena.tower.global_position,
		skill_arena.hero_pursuit_axes, skill_reach())


func _detect_enemy(enemies: Array, tower_position: Vector2, chase: Vector2,
		attack_reach := 0.0) -> CombatTarget:
	var radius := maxf(loadout.hero_class.detection_radius, maxf(effective_reach(), attack_reach))
	var nearest_squared := radius * radius
	var nearest: CombatTarget = null
	var origin := global_position
	for candidate: Variant in enemies:
		if not is_instance_valid(candidate):
			continue
		var enemy: CombatTarget = candidate
		var distance_squared := origin.distance_squared_to(enemy.global_position)
		if distance_squared > nearest_squared:
			continue
		if nearest != null and distance_squared == nearest_squared and enemy.spawn_id >= nearest.spawn_id:
			continue
		var defender := skill_arena.tower_defender_for(enemy)
		if is_instance_valid(defender) and defender != self:
			continue
		if _can_engage(enemy, tower_position, chase) and (attack_reach <= 0.0
				or enemy.within_reach(origin, attack_reach + ATTACK_TOLERANCE)):
			nearest = enemy
			nearest_squared = distance_squared
	return nearest


func _patrol(delta: float, tower_position: Vector2, footprint: Rect2, field: Rect2, axes: Vector2) -> void:
	var entering := state != State.PATROL
	state = State.PATROL
	var profile := loadout.hero_class
	_patrol_remaining -= delta
	if entering or _patrol_remaining <= 0.0:
		_patrol_destination = _choose_patrol_destination(tower_position, footprint, field)
		_patrol_remaining = profile.patrol_interval * _patrol_rng.randf_range(
			PATROL_INTERVAL_MIN_FACTOR, PATROL_INTERVAL_MAX_FACTOR)
	_move_in_field(_patrol_destination, profile.patrol_speed * delta, tower_position, footprint, field, axes)


func _choose_patrol_destination(center: Vector2, footprint: Rect2, field: Rect2) -> Vector2:
	var axes := skill_arena.hero_patrol_axes
	var base := footprint.grow(_body_radius() + 1.0)
	var offset := global_position - center
	var entering := GroundArea.ellipse_distance_squared(offset, axes) > 1.0
	var inward := -(offset / (axes * axes)).normalized()
	for attempt in 8:
		var direction := Vector2.from_angle(_patrol_rng.randf_range(0.0, TAU))
		var distance := _patrol_rng.randf_range(PATROL_STEP * 0.55, PATROL_STEP)
		if entering:
			direction = inward.rotated(_patrol_rng.randf_range(-0.8, 0.8))
			distance += skill_arena.patrol_margin
		elif attempt < 3 and not _patrol_heading.is_zero_approx():
			direction = _patrol_heading.rotated(_patrol_rng.randf_range(-1.15, 1.15))
		var point := global_position + direction * distance
		if field.has_point(point) and not base.has_point(point) \
				and GroundArea.ellipse_distance_squared(point - center, axes) < 1.0:
			_patrol_heading = direction
			return point
	if entering:
		var point := center + (offset / axes).normalized() * axes * 0.94
		if field.has_point(point) and not base.has_point(point):
			_patrol_heading = global_position.direction_to(point)
			return point
	return global_position


func _move_in_field(destination: Vector2, step: float, tower_position: Vector2,
		footprint: Rect2, field: Rect2, axes: Vector2) -> void:
	if step <= 0.0 or destination.is_equal_approx(global_position):
		return
	var waypoint := _route_to(destination, footprint)
	var previous := global_position
	var was_flipped := sprite.flip_h
	move_on_ground(_bounded_position(waypoint, tower_position, field, axes), step)
	# O deslizamento de colisão também precisa respeitar os limites.
	if not global_position.is_equal_approx(
			_bounded_position(global_position, tower_position, field, axes)):
		global_position = previous
		sprite.flip_h = was_flipped


func _bounded_position(point: Vector2, tower_position: Vector2, field: Rect2,
		axes: Vector2) -> Vector2:
	var bounded := point.clamp(field.position, field.end)
	return tower_position + ((bounded - tower_position) / axes).limit_length() * axes


func _on_depleted() -> void:
	if is_instance_valid(recruit_invocation):
		recruit_invocation.queue_free()
		recruit_invocation = null
	_recruit_hidden = false
	_target = null
	cancel_action()
	movement_recovery_remaining = 0.0
	hit_remaining = 0.0
	stagger_protection_remaining = 0.0
	health.residual_damage_reduction = 0.0
	state = State.DEATH
	animation_player.show_faint()
	super()
