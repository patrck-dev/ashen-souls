class_name CombatHero
extends CombatUnit

enum State { REPOSITION, PATROL, REASSESS, CHASE, ATTACK, DEATH, RECOVERY, HIT }

const PATROL_STEP := 26.0
const PATROL_RADIUS := 260.0
const PATROL_RETURN_FRACTION := 0.65
const PATROL_INTERVAL_MIN_FACTOR := 0.65
const PATROL_INTERVAL_MAX_FACTOR := 1.45
const ATTACK_TOLERANCE := 0.001

var loadout: HeroLoadout
var skill: HeroSkill
var basic: HeroSkill
var skill_cdr: float
var skill_arena: ArenaCombat
var special_remaining: float
var twin_target: CombatEnemy
var twin_hits: int
var twin_remaining: float
var twin_damage: float
var pending_skill_target: CombatEnemy
var skill_apply_remaining: float
var summoner_id: int
var life_remaining: float
var life_maximum: float
var movement_recovery_remaining: float
var hit_remaining: float
var stagger_protection_remaining: float
var hit_seconds: float

@onready var animation_player: HeroAnimationPlayer = $Sprite2D


func effective_attack() -> float:
	var anthem: SkillStatus = statuses.get(&"blessing")
	return loadout.attack_damage * (1.0 + anthem.magnitude if anthem else 1.0)


func attack_rate_multiplier() -> float:
	var anthem: SkillStatus = statuses.get(&"anthem")
	return 1.0 + anthem.magnitude if anthem else 1.0


func effective_reach() -> float:
	return basic.attack_reach(loadout) if basic else loadout.attack_reach


func skill_cooldown() -> float:
	return skill.cooldown * (1.0 - skill_cdr) if skill else 0.0


func skill_charge() -> float:
	return clampf(1.0 - special_remaining / skill_cooldown(), 0.0, 1.0) if skill else 0.0


func set_skill_cdr(value: float) -> void:
	var charge := skill_charge()
	skill_cdr = clampf(value, 0.0, 0.25)
	special_remaining = skill_cooldown() * (1.0 - charge)


var state: State = State.REASSESS
var _cooldown: float
var _target: CombatEnemy
var _patrol_heading: Vector2
var _patrol_destination: Vector2
var _patrol_remaining: float
var _patrol_returning := false
var _patrol_rng := RandomNumberGenerator.new()


func configure(setup: HeroLoadout, id: int) -> void:
	loadout = setup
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
	animation_player.advance_locomotion(0.0, loadout.move_speed, true)
	animation_player.show_hit(hit_remaining)


func advance_hit_and_animation(delta: float) -> void:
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
	refresh_stagger_reduction()
	animation_player.tick(delta, hit_remaining > 0.0)


func refresh_stagger_reduction() -> void:
	health.residual_damage_reduction = clampf(skill_arena.stagger_protection_damage_reduction, 0.0, 0.25) \
		if stagger_protection_remaining > 0.0 else 0.0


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


func advance(delta: float, enemies: Array[CombatEnemy], tower_position: Vector2,
		footprint: Rect2, world_bounds: Rect2, max_distance: float) -> void:
	if not health.is_alive():
		return
	var previous := global_position
	_advance_ai(delta, enemies, tower_position, footprint, world_bounds, max_distance)
	animation_player.advance_locomotion(previous.distance_to(global_position), loadout.move_speed,
		hit_remaining > 0.0)


func _advance_ai(delta: float, enemies: Array[CombatEnemy], tower_position: Vector2,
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
		var step: float = minf(loadout.move_speed * movement_delta, distance - effective_reach())
		_move_in_field(destination, step, tower_position, footprint, field, max_distance)
		return

	state = State.RECOVERY if recovering else State.ATTACK
	if _cooldown > HeroSkills.EPSILON:
		return
	var target := _target
	if not recovering and basic and basic.action == HeroSkill.Action.SINGLE:
		target = CombatUnit.closest(enemies, global_position, global_position,
			effective_reach() + ATTACK_TOLERANCE) as CombatEnemy
	if skill_arena.skills.basic_attack(self, skill_arena, target):
		state = State.ATTACK
	if not is_instance_valid(_target) or not _target.is_targetable():
		_target = null
		state = State.RECOVERY


func advance_action_clock(delta: float) -> bool:
	_cooldown = maxf(0.0, _cooldown - delta * attack_rate_multiplier())
	return skill_arena.skills.advance_hero(self, delta)


func _can_engage(enemy: CombatEnemy, tower_position: Vector2, field: Rect2,
		max_distance: float) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_targetable():
		return false
	var point := enemy.global_position
	var closest_position := _bounded_position(point, tower_position, field, max_distance)
	var reach := effective_reach() + ATTACK_TOLERANCE
	return point.distance_squared_to(closest_position) <= reach * reach


func _detect_enemy(enemies: Array[CombatEnemy], tower_position: Vector2, field: Rect2,
		max_distance: float) -> CombatEnemy:
	var radius := loadout.hero_class.detection_radius
	var nearest_squared := radius * radius
	var nearest: CombatEnemy = null
	var origin := global_position
	for enemy: CombatEnemy in enemies:
		if not is_instance_valid(enemy):
			continue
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
	skill_apply_remaining = 0.0
	movement_recovery_remaining = 0.0
	hit_remaining = 0.0
	stagger_protection_remaining = 0.0
	health.residual_damage_reduction = 0.0
	state = State.DEATH
	animation_player.show_faint()
	super()
