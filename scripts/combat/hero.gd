class_name CombatHero
extends CombatUnit

signal progression_changed

enum State { REPOSITION, PATROL, REASSESS, CHASE, ATTACK, DEATH, RECOVERY, HIT }

const PATROL_STEP := 26.0
const PATROL_RADIUS := 260.0
const PATROL_RETURN_FRACTION := 0.65
const PATROL_INTERVAL_MIN_FACTOR := 0.65
const PATROL_INTERVAL_MAX_FACTOR := 1.45
const ATTACK_TOLERANCE := 0.001
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")

var loadout: HeroLoadout
var skill: HeroSkill
var basic: HeroSkill
var skill_cdr: float
var skill_arena: ArenaCombat
var special_remaining: float
var twin_target: CombatTarget
var twin_hits: int
var twin_remaining: float
var twin_damage: float
var twin_boss_scale := 1.0
var pending_skill_target: CombatTarget
var pending_area_power := -1.0
var pending_boss_scale := 1.0
var skill_apply_remaining: float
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

@onready var animation_player: HeroAnimationPlayer = $Sprite2D
var _effective_attack: float
var _basic_clock_rate := 1.0
var _basic_reach: float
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
	if not is_targetable() or summoner_id != 0 or growth.size() != 3:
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
		if health.current < maximum:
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
		if key == &"guardian_blessing":
			health.guardian_reduction = status.magnitude
		super(key, status)


func remove_status(key: StringName) -> void:
	if statuses.has(key) and _update_attack_condition(key, null):
		if key == &"guardian_blessing":
			health.guardian_reduction = 0.0
		super(key)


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
var _patrol_heading: Vector2
var _patrol_destination: Vector2
var _patrol_remaining: float
var _patrol_returning := false
var _patrol_rng := RandomNumberGenerator.new()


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
	return is_targetable() and hit_remaining <= 0.0 and twin_hits <= 0 and skill_apply_remaining <= 0.0


func relocate(destination: Vector2) -> void:
	global_position = destination
	_target = null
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
	if twin_hits > 0 or movement_recovery_remaining > 0.0:
		velocity = Vector2.ZERO
	return movement_delta


func advance(delta: float, enemies: Array, tower_position: Vector2,
		footprint: Rect2, world_bounds: Rect2, max_distance: float) -> void:
	if not health.is_alive():
		return
	var previous := global_position
	_advance_ai(delta, enemies, tower_position, footprint, world_bounds, max_distance)
	animation_player.advance_locomotion(previous.distance_to(global_position), movement_speed(),
		hit_remaining > 0.0)


func _advance_ai(delta: float, enemies: Array, tower_position: Vector2,
		footprint: Rect2, world_bounds: Rect2, max_distance: float) -> void:
	var movement_delta := advance_movement_recovery(delta)
	var executing := advance_action_clock(delta)
	if hit_remaining > 0.0 or executing:
		state = State.HIT if hit_remaining > 0.0 else State.ATTACK
		return
	if skill_arena.skills.cast(self, skill_arena):
		state = State.ATTACK
		return
	var field := world_bounds.grow(-_body_radius())
	var recovering := movement_recovery_remaining > 0.0
	if not is_instance_valid(_target) or not _can_engage(_target, tower_position, field, max_distance):
		_target = null if recovering else _detect_enemy(enemies, tower_position, field, max_distance)
	if _target == null:
		if recovering:
			state = State.RECOVERY
		else:
			_patrol(movement_delta, tower_position, footprint, field, max_distance)
		return

	var enemy_position := _target.global_position
	var distance := global_position.distance_to(enemy_position)
	if distance > effective_reach() + ATTACK_TOLERANCE:
		if recovering:
			state = State.RECOVERY
			return
		state = State.CHASE
		var destination := _bounded_position(enemy_position, tower_position, field, max_distance)
		var step: float = minf(movement_speed() * movement_delta, distance - effective_reach())
		_move_in_field(destination, step, tower_position, footprint, field, max_distance)
		return

	state = State.RECOVERY if recovering else State.ATTACK
	if _cooldown > HeroSkills.EPSILON:
		return
	var target := _target
	if not recovering and basic and basic.action == HeroSkill.Action.SINGLE:
		target = CombatTarget.closest(enemies, global_position, global_position,
			effective_reach() + ATTACK_TOLERANCE)
	if skill_arena.skills.basic_attack(self, skill_arena, target):
		state = State.ATTACK
	if not is_instance_valid(_target) or not _target.is_targetable():
		_target = null
		state = State.RECOVERY


func advance_action_clock(delta: float) -> bool:
	_cooldown = maxf(0.0, _cooldown - delta * attack_rate_multiplier())
	return skill_arena.skills.advance_hero(self, delta)


func _can_engage(enemy: CombatTarget, tower_position: Vector2, field: Rect2,
		max_distance: float) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_targetable():
		return false
	var point := enemy.global_position
	var closest_position := _bounded_position(point, tower_position, field, max_distance)
	var reach := effective_reach() + ATTACK_TOLERANCE
	return point.distance_squared_to(closest_position) <= reach * reach


func _detect_enemy(enemies: Array, tower_position: Vector2, field: Rect2,
		max_distance: float) -> CombatTarget:
	var radius := loadout.hero_class.detection_radius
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
		if _can_engage(enemy, tower_position, field, max_distance):
			nearest = enemy
			nearest_squared = distance_squared
	return nearest


func _patrol(delta: float, tower_position: Vector2, footprint: Rect2, field: Rect2,
		max_distance: float) -> void:
	var profile := loadout.hero_class
	var entering := state != State.PATROL
	state = State.PATROL
	var radius := minf(PATROL_RADIUS, max_distance)
	var offset := global_position - tower_position
	var distance := offset.length()
	var return_radius := radius * PATROL_RETURN_FRACTION
	if entering:
		_patrol_returning = false
	if distance >= radius - 0.5:
		_patrol_returning = true
	if _patrol_returning:
		if distance > return_radius + 0.5:
			var toward_band := tower_position + offset.limit_length(return_radius)
			_move_in_field(toward_band, profile.patrol_speed * delta, tower_position, footprint, field, max_distance)
			return
		_patrol_returning = false
		_patrol_heading = Vector2.ZERO
		_patrol_remaining = 0.0

	_patrol_remaining -= delta
	if entering or _patrol_remaining <= 0.0:
		if _patrol_heading.is_zero_approx():
			_patrol_heading = Vector2.from_angle(_patrol_rng.randf_range(0.0, TAU))
		else:
			_patrol_heading = _patrol_heading.rotated(_patrol_rng.randf_range(-0.8, 0.8))
		_patrol_destination = _bounded_position(global_position + _patrol_heading * PATROL_STEP,
			tower_position, field, radius)
		if footprint.grow(_body_radius() + 1.0).has_point(_patrol_destination):
			_patrol_destination = global_position
		_patrol_remaining = profile.patrol_interval * _patrol_rng.randf_range(
			PATROL_INTERVAL_MIN_FACTOR, PATROL_INTERVAL_MAX_FACTOR)
	_move_in_field(_patrol_destination, profile.patrol_speed * delta, tower_position,
		footprint, field, max_distance)


func _move_in_field(destination: Vector2, step: float, tower_position: Vector2,
		footprint: Rect2, field: Rect2, max_distance: float) -> void:
	if step <= 0.0 or destination.is_equal_approx(global_position):
		return
	var waypoint := _route_to(destination, footprint)
	var previous := global_position
	var was_flipped := sprite.flip_h
	move_on_ground(_bounded_position(waypoint, tower_position, field, max_distance), step)
	# O deslizamento de colisão também precisa respeitar os limites.
	if not global_position.is_equal_approx(
			_bounded_position(global_position, tower_position, field, max_distance)):
		global_position = previous
		sprite.flip_h = was_flipped


func _bounded_position(point: Vector2, tower_position: Vector2, field: Rect2,
		max_distance: float) -> Vector2:
	var bounded := point.clamp(field.position, field.end)
	return tower_position + (bounded - tower_position).limit_length(max_distance)


func _on_depleted() -> void:
	_target = null
	twin_target = null
	twin_hits = 0
	pending_skill_target = null
	pending_area_power = -1.0
	skill_apply_remaining = 0.0
	movement_recovery_remaining = 0.0
	hit_remaining = 0.0
	stagger_protection_remaining = 0.0
	health.residual_damage_reduction = 0.0
	state = State.DEATH
	animation_player.show_faint()
	super()
