class_name CombatBoss
extends CombatUnit

enum State { APPROACH, ADVANCE_TO_TOWER, CHASE_HERO, ATTACK_HERO, ATTACK_TOWER, REASSESS }

const SPAWN_WAIT := 1.0
const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")
const DemonLord := preload("res://scripts/combat/demon_lord_spec.gd")
const DEMON_ATTACK_SECONDS := 0.4
const AURA_SHADER := preload("res://scripts/combat/boss_aura.gdshader")
const DEFAULT_VISUAL_SCALE := 1.5

@export_range(0.5, 3.0, 0.05) var visual_scale := DEFAULT_VISUAL_SCALE
## Multiplicador da arte por ID. Chefes sem entrada usam Visual Scale.
@export var visual_scale_by_boss: Dictionary[StringName, float] = {
	&"varkhan": 1.5, &"ghorvak": 1.5, &"morghast": 1.5,
	&"zyrax": 1.5, &"dolmorr": 1.5, &"nethrion": 1.5,
	&"aureth": 1.5, &"thal_zerath": 1.5, &"demon_lord": 3.0,
}
@export_group("Aura")
@export var aura_enabled := true
@export var aura_color := Color("#eb1426")
@export_range(0.0, 1.0, 0.01) var aura_intensity := 0.70
@export_range(1.0, 16.0, 0.25) var aura_thickness := 5.0
@export_range(0.0, 4.0, 0.05) var aura_pulse_speed := 0.65
@export_range(0.0, 1.0, 0.01) var aura_pulse_amplitude := 0.12

var spawn_level: int = 1
var species: EnemySpecies
var special: BossSpecial
var special_bounds: Rect2
var special_combat: ArenaCombat
var _pose_remaining: float
var _demon_idle_time: float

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
var _base_sprite_scale := Vector2.ONE
var _aura_material: ShaderMaterial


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
		if is_demon_lord():
			_base_sprite_scale = Vector2.ONE * DemonLord.ART_SCALE
			$HitPoint.position.y = -108.0 * DemonLord.ART_SCALE
		else:
			visual.hframes = 2
			visual.vframes = 2
			# O envelope entre a arena e o limite de spawn acomoda uma célula de 96 px.
			_base_sprite_scale = Vector2(0.75, 0.75)
	var multiplier: float = visual_scale_by_boss.get(species.id, visual_scale)
	visual.scale = _base_sprite_scale * maxf(0.05, multiplier)


func _ready() -> void:
	super()
	if aura_enabled:
		_aura_material = ShaderMaterial.new()
		_aura_material.shader = AURA_SHADER
		_aura_material.set_shader_parameter(&"aura_color", aura_color)
		_aura_material.set_shader_parameter(&"intensity", aura_intensity)
		# A espessura acompanha o multiplicador individual junto com a silhueta.
		_aura_material.set_shader_parameter(&"thickness_px",
			aura_thickness / (_base_sprite_scale.x * DEFAULT_VISUAL_SCALE))
		_aura_material.set_shader_parameter(&"pulse_speed", aura_pulse_speed)
		_aura_material.set_shader_parameter(&"pulse_amplitude", aura_pulse_amplitude)
		sprite.frame_changed.connect(_sync_aura_frame)
		sprite.texture_changed.connect(_sync_aura_frame)
		_sync_aura_frame()
		sprite.material = _aura_material
	if special != null and not is_demon_lord():
		health.nonfatal_damage.connect(_show_lesser_hit)


func is_demon_lord() -> bool:
	return species != null and species.id == DemonLord.ID


func get_sprite_rect() -> Rect2:
	# Spawn e ocupação usam o mesmo envelope lógico mesmo quando a arte cresce.
	var frame_rect: Rect2 = $Sprite2D.get_rect()
	return Rect2(frame_rect.position * _base_sprite_scale, frame_rect.size * _base_sprite_scale)


func visual_sprite_rect() -> Rect2:
	var frame_rect := sprite.get_rect()
	return Rect2(frame_rect.position * sprite.scale, frame_rect.size * sprite.scale)


func skull_rank() -> int:
	if special == null or is_demon_lord():
		return 0
	if special.spec.level >= 9:
		return 3
	return 2 if special.spec.level >= 6 else 1


func _sync_aura_frame() -> void:
	if _aura_material == null or sprite.texture == null:
		return
	var fraction := Vector2(1.0 / sprite.hframes, 1.0 / sprite.vframes)
	_aura_material.set_shader_parameter(&"frame_origin", Vector2(sprite.frame_coords) * fraction)
	_aura_material.set_shader_parameter(&"frame_fraction", fraction)
	_aura_material.set_shader_parameter(&"frame_size", sprite.texture.get_size() * fraction)
	_aura_material.set_shader_parameter(&"frame_center", sprite.get_rect().get_center())


func show_lesser_attack() -> void:
	if is_demon_lord():
		_pose_remaining = DEMON_ATTACK_SECONDS
		sprite.texture = DemonLord.ATTACK[0]
	elif special != null:
		sprite.frame = 1
		_pose_remaining = 0.25


func _advance_demon_pose(delta: float) -> void:
	_pose_remaining = maxf(0.0, _pose_remaining - delta)
	if _pose_remaining > 0.0:
		var elapsed := DEMON_ATTACK_SECONDS - _pose_remaining
		var index := mini(DemonLord.ATTACK.size() - 1, floori(elapsed * DemonLord.ATTACK.size() / DEMON_ATTACK_SECONDS))
		sprite.texture = DemonLord.ATTACK[index]
		return
	_demon_idle_time = fposmod(_demon_idle_time + delta, 1.0)
	sprite.texture = DemonLord.IDLE[floori(_demon_idle_time * DemonLord.IDLE.size())]


func _show_lesser_hit() -> void:
	sprite.frame = 2
	_pose_remaining = 0.12


func _on_depleted() -> void:
	if _aura_material != null:
		sprite.material = null
		_aura_material = null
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


func _advance_approach(delta: float, speed_factor: float) -> float:
	var wait := minf(delta, maxf(0.0, SPAWN_WAIT - approach_elapsed))
	approach_elapsed += wait
	var speed := _stats.move_speed * speed_factor
	var travel := minf(delta - wait, global_position.distance_to(approach_entry) / speed)
	approach_elapsed += travel
	var previous_position := global_position
	global_position = global_position.move_toward(approach_entry, speed * travel)
	_face_motion(global_position.x - previous_position.x)
	if global_position.distance_squared_to(approach_entry) <= 0.000001 and approach_elapsed >= SPAWN_WAIT:
		state = State.ADVANCE_TO_TOWER
		collision_layer = _combat_layer
		collision_mask = _combat_mask
		visual_indicators_changed.emit(self)
	return delta - wait - travel


func advance(delta: float, tower: CombatTower, footprint: Rect2, heroes: Array[CombatHero] = [],
		speed_factor := 1.0, can_attack := true) -> void:
	if not health.is_alive() or not tower.health.is_alive():
		return
	var final_boss := is_demon_lord()
	if final_boss:
		_advance_demon_pose(delta)
	if state == State.APPROACH:
		var before := delta
		delta = _advance_approach(delta, speed_factor)
		if special != null and not final_boss:
			special.elapse_approach(before - delta)
		if delta <= 0.0:
			return
	_cooldown = maxf(0.0, _cooldown - delta)
	if final_boss:
		_hero_target = _detect_hero(heroes)
	if special != null:
		if not final_boss and _pose_remaining > 0.0:
			_pose_remaining -= delta
			if _pose_remaining <= 0.0:
				sprite.frame = 0
		if can_attack and special.advance(self, delta, heroes):
			return

	if not final_boss and _get_live_hero_target() == null:
		state = State.REASSESS
		_hero_target = _detect_hero(heroes)
	var hero := _hero_target
	if hero != null:
		_advance_against_hero(delta, hero, footprint, speed_factor, can_attack)
		return

	var nearest: Vector2 = global_position.clamp(footprint.position, footprint.end)
	var distance: float = global_position.distance_to(nearest)
	if distance <= _stats.attack_reach + 0.001:
		state = State.ATTACK_TOWER
		if can_attack:
			_attack(tower.health)
		return

	state = State.ADVANCE_TO_TOWER
	var step: float = minf(_stats.move_speed * speed_factor * delta, distance - _stats.attack_reach)
	move_on_ground(nearest, step)


func _get_live_hero_target() -> CombatHero:
	if is_instance_valid(_hero_target) and _is_valid_hero(_hero_target):
		return _hero_target
	return null


func _is_valid_hero(hero: CombatHero) -> bool:
	return is_instance_valid(hero) and hero.is_inside_tree() \
		and not hero.is_queued_for_deletion() and hero.is_targetable()


func _detect_hero(heroes: Array[CombatHero]) -> CombatHero:
	var final_boss := is_demon_lord()
	if not final_boss and detection_radius <= 0.0:
		return null
	var nearest: CombatHero = null
	var nearest_squared: float = INF if final_boss else detection_radius * detection_radius
	var origin: Vector2 = global_position
	for hero: CombatHero in heroes:
		if not _is_valid_hero(hero) or (final_boss and hero.summoner_id != 0):
			continue
		var distance_squared: float = origin.distance_squared_to(hero.global_position)
		if distance_squared > nearest_squared:
			continue
		if nearest == null or distance_squared < nearest_squared or hero.spawn_id < nearest.spawn_id:
			nearest = hero
			nearest_squared = distance_squared
	return nearest


func _advance_against_hero(delta: float, hero: CombatHero, footprint: Rect2, speed_factor: float, can_attack: bool) -> void:
	var destination: Vector2 = hero.global_position
	var distance: float = global_position.distance_to(destination)
	if distance <= _stats.attack_reach + 0.001:
		state = State.ATTACK_HERO
		if can_attack:
			_attack(hero.health)
		if _get_live_hero_target() == null:
			_hero_target = null
			state = State.REASSESS
		return

	state = State.CHASE_HERO
	var step: float = minf(_stats.move_speed * speed_factor * delta, distance - _stats.attack_reach)
	var route_bounds := Rect2(global_position, Vector2.ZERO).expand(destination)
	if route_bounds.intersects(footprint.grow(_body_radius() + 1.0), true):
		destination = _route_to(destination, footprint)
	move_on_ground(destination, step)


func _attack(target_health: CombatHealth) -> void:
	if _cooldown <= 0.000001:
		_cooldown = _stats.attack_interval
		show_lesser_attack()
		target_health.take_damage(_stats.attack_damage, -spawn_id)
