class_name CombatBoss
extends CombatUnit

enum State { APPROACH, ADVANCE_TO_TOWER, CHASE_HERO, ATTACK_HERO, ATTACK_TOWER, REASSESS }

const SPAWN_WAIT := 1.0
const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")

var spawn_level: int = 1
var species: EnemySpecies
var special: BossSpecial
var special_bounds: Rect2
var special_combat: ArenaCombat
var _pose_remaining: float

var state: State = State.ADVANCE_TO_TOWER
var detection_radius: float
var approach_origin: Vector2
var approach_entry: Vector2
var approach_duration: float
var approach_elapsed: float

var _combat_layer: int
var _combat_mask: int
var _stats: EnemyStats
var _cooldown: float
var _hero_target: CombatHero


func configure(config: EnemyConfig, id: int, lesser: LesserBossSpec = null) -> void:
	if lesser != null:
		config = lesser.config
		special = BossSpecial.new(lesser)
	species = CATALOG.provisional_boss
	_stats = config.stats
	detection_radius = config.detection_radius
	spawn_id = id
	var health_node: CombatHealth = $Health
	health_node.maximum = _stats.max_hp
	var visual: Sprite2D = $Sprite2D
	visual.texture = config.texture
	visual.offset.y = config.sprite_offset_y
	visual.self_modulate = config.tint
	if lesser != null:
		species = lesser.species
		visual.hframes = 2
		visual.vframes = 2
		# O envelope entre a arena e o limite de spawn acomoda uma célula de 96 px.
		visual.scale = Vector2(0.75, 0.75)


func _ready() -> void:
	super()
	if special != null:
		health.nonfatal_damage.connect(_show_lesser_hit)


func get_sprite_rect() -> Rect2:
	if special == null:
		return super()
	var visual: Sprite2D = $Sprite2D
	var extent := visual.texture.get_size() * visual.scale / 2.0
	return Rect2(visual.offset * visual.scale - extent * 0.5, extent)


func show_lesser_attack() -> void:
	if special != null:
		sprite.frame = 1
		_pose_remaining = 0.25


func _show_lesser_hit() -> void:
	sprite.frame = 2
	_pose_remaining = 0.12


func _on_depleted() -> void:
	if special != null:
		special.cancel()
	super()


func plan_approach(origin: Vector2, entry: Vector2) -> void:
	approach_origin = origin
	approach_entry = entry
	approach_duration = SPAWN_WAIT + approach_origin.distance_to(entry) / _stats.move_speed
	_combat_layer = collision_layer
	_combat_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	state = State.APPROACH


func is_targetable() -> bool:
	return state != State.APPROACH and super()


func get_target(tower: CombatTower) -> Node2D:
	if not health.is_alive():
		return null
	var hero := _get_live_hero_target()
	if hero != null:
		return hero
	if is_instance_valid(tower) and tower.health.is_alive():
		return tower
	return null


func _advance_approach(delta: float) -> float:
	var consumed := minf(delta, approach_duration - approach_elapsed)
	approach_elapsed += consumed
	var previous_position := global_position
	if approach_elapsed > SPAWN_WAIT:
		var travel_fraction := (approach_elapsed - SPAWN_WAIT) / (approach_duration - SPAWN_WAIT)
		global_position = approach_origin.lerp(approach_entry, travel_fraction)
		_face_motion(global_position.x - previous_position.x)
	if approach_elapsed >= approach_duration:
		state = State.ADVANCE_TO_TOWER
		collision_layer = _combat_layer
		collision_mask = _combat_mask
		visual_indicators_changed.emit(self)
	return delta - consumed


func advance(delta: float, tower: CombatTower, footprint: Rect2, heroes: Array[CombatHero] = []) -> void:
	if not health.is_alive() or not tower.health.is_alive():
		return
	if state == State.APPROACH:
		var before := delta
		delta = _advance_approach(delta)
		if special != null:
			special.elapse_approach(before - delta)
		if delta <= 0.0:
			return
	_cooldown = maxf(0.0, _cooldown - delta)
	if special != null:
		if _pose_remaining > 0.0:
			_pose_remaining -= delta
			if _pose_remaining <= 0.0:
				sprite.frame = 0
		if special.advance(self, delta, heroes):
			return

	if _get_live_hero_target() == null:
		state = State.REASSESS
		_hero_target = _detect_hero(heroes)
	var hero := _hero_target
	if hero != null:
		_advance_against_hero(delta, hero, footprint)
		return

	var nearest: Vector2 = global_position.clamp(footprint.position, footprint.end)
	var distance: float = global_position.distance_to(nearest)
	if distance <= _stats.attack_reach + 0.001:
		state = State.ATTACK_TOWER
		_attack(tower.health)
		return

	state = State.ADVANCE_TO_TOWER
	var step: float = minf(_stats.move_speed * delta, distance - _stats.attack_reach)
	move_on_ground(nearest, step)


func _get_live_hero_target() -> CombatHero:
	if is_instance_valid(_hero_target) and _is_valid_hero(_hero_target):
		return _hero_target
	return null


func _is_valid_hero(hero: CombatHero) -> bool:
	return is_instance_valid(hero) and hero.is_inside_tree() \
		and not hero.is_queued_for_deletion() and hero.is_targetable()


func _detect_hero(heroes: Array[CombatHero]) -> CombatHero:
	if detection_radius <= 0.0:
		return null
	var nearest: CombatHero = null
	var nearest_squared: float = detection_radius * detection_radius
	var origin: Vector2 = global_position
	for hero: CombatHero in heroes:
		if not _is_valid_hero(hero):
			continue
		var distance_squared: float = origin.distance_squared_to(hero.global_position)
		if distance_squared > nearest_squared:
			continue
		if nearest == null or distance_squared < nearest_squared or hero.spawn_id < nearest.spawn_id:
			nearest = hero
			nearest_squared = distance_squared
	return nearest


func _advance_against_hero(delta: float, hero: CombatHero, footprint: Rect2) -> void:
	var destination: Vector2 = hero.global_position
	var distance: float = global_position.distance_to(destination)
	if distance <= _stats.attack_reach + 0.001:
		state = State.ATTACK_HERO
		_attack(hero.health)
		if _get_live_hero_target() == null:
			_hero_target = null
			state = State.REASSESS
		return

	state = State.CHASE_HERO
	var step: float = minf(_stats.move_speed * delta, distance - _stats.attack_reach)
	var route_bounds := Rect2(global_position, Vector2.ZERO).expand(destination)
	if route_bounds.intersects(footprint.grow(_body_radius() + 1.0), true):
		destination = _route_to(destination, footprint)
	move_on_ground(destination, step)


func _attack(target_health: CombatHealth) -> void:
	if _cooldown <= 0.000001:
		_cooldown = _stats.attack_interval
		show_lesser_attack()
		target_health.take_damage(_stats.attack_damage, -spawn_id)
