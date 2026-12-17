extends CombatTarget

signal defeated
signal damaged

enum Frame { IDLE, ATTACK, HIT, DEAD }
enum Locomotion { MOVING, BLOCKED }

const SWAY := deg_to_rad(3.0)
const BOB := 2.0
const CADENCE := PI * 2.5
const SETTLE_SECONDS := 0.08
const FLASH_SECONDS := 0.10
const HIT_COLOR_SECONDS := 0.20
const FLASH_INTERVAL := 0.12
const HIT_FLASH := preload("res://data/enemies/hit_flash_material.tres")
const COMMON_ENEMY_LAYER := 2
const MIN_PROGRESS_RATIO_SQUARED := 0.15 * 0.15
const BLOCKED_AFTER := 3
const RETRY_SECONDS := 0.20
const RETRY_PHASES := 5
const DIRECTION_CHANGE_COS_SQUARED := 0.75 # 30 graus.
const SPAWN_WAIT := 1.0
# Célula de 80 px centrada no Sprite2D, com offset vertical de -37 px.
const SPAWN_SPRITE_RECT := Rect2(-40, -77, 80, 80)

var spawn_level: int
var stats: EnemyStats
var attack_reach: float
var species: EnemySpecies
var approaching := false
var approach_origin: Vector2
var approach_entry: Vector2
var approach_elapsed: float
var approach_duration: float
var pursuit_target: LightweightEnemyTarget
var detour_corner := -1
var next_attack_at: float
var locomotion := Locomotion.MOVING
var _short_moves: int
var _retry_at: float
var _blocked_direction: Vector2
var _hp: float
var _hit_remaining: float
var _flash_remaining: float
var _attack_remaining: float
var _phase: float
var _weight: float
var _sprite: Sprite2D
var freeze_remaining := 0.0
var freeze_motion := 1.0
var _freeze_damage := 1.0
var _freeze_material: ShaderMaterial


func configure(definition: EnemySpecies, id: int, spawn_stats: EnemyStats, level: int) -> void:
	species = definition
	spawn_id = id
	spawn_level = level
	stats = spawn_stats
	attack_reach = stats.effective_attack_reach()
	_hp = stats.max_hp
	_sprite = $Sprite2D
	_sprite.texture = species.legacy_sheet
	_sprite.scale = Vector2.ONE * species.visual_scale
	if not is_equal_approx(species.visual_scale, 1.0):
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_sprite.frame = Frame.IDLE
	_phase = fposmod(spawn_id * 2.39996323, TAU)


func current_hp() -> float:
	return _hp


func is_targetable() -> bool:
	return not approaching and _hp > 0.0 and is_inside_tree()


func impact_position() -> Vector2:
	return global_position + Vector2(0, -24)


func get_sprite_rect() -> Rect2:
	return _sprite.get_rect()


func receive_damage(amount: float, _source: int = 0, _kind: StringName = &"damage") -> void:
	take_damage(amount)


func visual_sprite() -> Sprite2D:
	return _sprite


func plan_approach(entry: Vector2) -> void:
	approach_origin = global_position
	approach_entry = entry
	approach_duration = SPAWN_WAIT + approach_origin.distance_to(entry) / stats.move_speed
	approaching = true


func advance_approach(delta: float, retry_clock: float, speed := -1.0) -> bool:
	speed = stats.move_speed if speed < 0.0 else speed
	approach_elapsed += delta
	var step := clampf(approach_elapsed - SPAWN_WAIT, 0.0, delta) * speed
	var origin := global_position
	var attempted := advance(origin.move_toward(approach_entry, step) - origin, delta, stats.move_speed, retry_clock)
	if global_position.distance_squared_to(approach_entry) <= 0.000001:
		approaching = false
	return attempted


func freeze(duration: float, movement: float, damage_received: float, ice_material: ShaderMaterial) -> void:
	if duration <= 0.0:
		return
	freeze_remaining = duration
	freeze_motion = movement
	_freeze_damage = damage_received
	_freeze_material = ice_material
	if _attack_remaining > 0.0:
		_attack_remaining = 0.0
		_sprite.frame = Frame.IDLE
	if freeze_motion <= 0.0:
		velocity = Vector2.ZERO
	if _sprite.material != HIT_FLASH:
		_sprite.material = _freeze_material


func advance_freeze(delta: float) -> void:
	freeze_remaining -= delta
	if freeze_remaining <= 0.000001:
		_clear_freeze()


func _clear_freeze() -> void:
	freeze_remaining = 0.0
	freeze_motion = 1.0
	_freeze_damage = 1.0
	if _sprite.material == _freeze_material:
		_sprite.material = null
	_freeze_material = null


## Retorna o dano efetivo. Pode ser chamado por produtores de dano durante a física.
func take_damage(amount: float) -> float:
	if not is_targetable() or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var applied := minf(amount * _freeze_damage, _hp)
	_hp -= applied
	damaged.emit()
	if _hp == 0.0:
		if freeze_remaining > 0.0:
			_clear_freeze()
		pursuit_target = null
		detour_corner = -1
		velocity = Vector2.ZERO
		_hit_remaining = 0.0
		_attack_remaining = 0.0
		hide()
		collision_layer = 0
		collision_mask = 0
		if _flash_remaining > FLASH_INTERVAL - FLASH_SECONDS:
			_sprite.material = null
		_sprite.frame = Frame.DEAD
		_sprite.rotation = 0.0
		_sprite.position.y = 0.0
		defeated.emit()
		reset_congestion()
		queue_free()
	else:
		var starts_flash := _flash_remaining <= 0.0 and _hit_remaining <= 0.0
		if starts_flash:
			_flash_remaining = FLASH_INTERVAL
			_sprite.material = HIT_FLASH
		if _attack_remaining == 0.0 and _hit_remaining == 0.0:
			_hit_remaining = HIT_COLOR_SECONDS
			if starts_flash:
				_hit_remaining += FLASH_SECONDS
			_sprite.frame = Frame.HIT
			_sprite.rotation = 0.0
			_sprite.position.y = 0.0
	return applied


func start_attack(horizontal: float, pose_seconds: float, ready_at: float) -> void:
	next_attack_at = ready_at
	if not is_zero_approx(horizontal):
		_sprite.flip_h = horizontal < 0.0
	if _attack_remaining == 0.0:
		_hit_remaining = 0.0
		_sprite.frame = Frame.ATTACK
		_sprite.rotation = 0.0
		_sprite.position.y = 0.0
	_attack_remaining = pose_seconds


func reset_congestion() -> void:
	if _short_moves == 0:
		return
	_short_moves = 0
	if locomotion == Locomotion.BLOCKED:
		locomotion = Locomotion.MOVING


func advance(motion: Vector2, delta: float, nominal_speed: float, retry_clock := -1.0) -> bool:
	if freeze_motion != 1.0:
		motion *= lerpf(freeze_motion, 1.0, clampf(1.0 - freeze_remaining / maxf(delta, 0.000001), 0.0, 1.0))
	if motion.is_zero_approx():
		reset_congestion()
		_advance_walk(0.0, delta, nominal_speed)
		return false
	if locomotion == Locomotion.BLOCKED:
		if retry_clock < 0.0 or _changed_direction(motion):
			reset_congestion()
		elif retry_clock + 0.000001 < _retry_at:
			_advance_walk(0.0, delta, nominal_speed)
			return false
	var origin := global_position
	var travel := _move_on_ground(motion, origin, delta, retry_clock)
	var horizontal := global_position.x - origin.x
	_advance_walk(travel, delta, nominal_speed)
	if locomotion != Locomotion.BLOCKED and _attack_remaining == 0.0 and not is_zero_approx(horizontal):
		_sprite.flip_h = horizontal < 0.0
	return true


# Benchmark D: um movimento e, em caso de bloqueio, um deslizamento tangencial.
func _move_on_ground(motion: Vector2, origin: Vector2, delta: float, retry_clock: float) -> float:
	var collision := move_and_collide(motion)
	var slide_collision: KinematicCollision2D
	var travel := motion
	if collision != null:
		var remainder := collision.get_remainder()
		var slide := remainder.slide(collision.get_normal())
		travel -= remainder
		slide_collision = move_and_collide(slide)
		travel += slide if slide_collision == null else slide - slide_collision.get_remainder()
	if retry_clock >= 0.0:
		if collision != null and minf(travel.length_squared(), origin.distance_squared_to(global_position)) \
				< motion.length_squared() * MIN_PROGRESS_RATIO_SQUARED \
				and (_hit_common(collision) or (slide_collision != null and _hit_common(slide_collision))):
			_record_short_move(motion, delta, retry_clock)
			if locomotion == Locomotion.BLOCKED:
				return 0.0
		elif _short_moves > 0:
			reset_congestion()
	return travel.length()


func _hit_common(collision: KinematicCollision2D) -> bool:
	var body := collision.get_collider() as CollisionObject2D
	return body != null and body.get_collision_layer_value(COMMON_ENEMY_LAYER)


func _record_short_move(motion: Vector2, delta: float, retry_clock: float) -> void:
	if locomotion != Locomotion.BLOCKED:
		_short_moves += 1
		if _short_moves < BLOCKED_AFTER:
			return
		locomotion = Locomotion.BLOCKED
	_blocked_direction = motion.normalized()
	var phase := spawn_id % RETRY_PHASES - 2
	_retry_at = retry_clock + RETRY_SECONDS + phase * minf(delta, 1.0 / 60.0)


func _changed_direction(motion: Vector2) -> bool:
	var projection := motion.dot(_blocked_direction)
	return projection <= 0.0 or projection * projection < motion.length_squared() * DIRECTION_CHANGE_COS_SQUARED


func _advance_walk(distance: float, delta: float, nominal_speed: float) -> void:
	if _flash_remaining > 0.0:
		var was_flashing := _flash_remaining > FLASH_INTERVAL - FLASH_SECONDS
		_flash_remaining = maxf(0.0, _flash_remaining - delta)
		if was_flashing and _flash_remaining <= FLASH_INTERVAL - FLASH_SECONDS:
			_sprite.material = _freeze_material
	if delta <= 0.0:
		return
	var walking := distance > delta and nominal_speed > 0.0
	if walking:
		var ratio := minf(distance / (delta * nominal_speed), 2.0)
		_phase = fposmod(_phase + CADENCE * ratio * delta, TAU)
	if _attack_remaining > 0.0:
		_attack_remaining -= delta
		if _attack_remaining > 0.000001:
			return
		_attack_remaining = 0.0
		_sprite.frame = Frame.IDLE
		_weight = 0.0
	elif _hit_remaining > 0.0:
		_hit_remaining -= delta
		if _hit_remaining > 0.000001:
			return
		_hit_remaining = 0.0
		_sprite.frame = Frame.IDLE
		_weight = 0.0
	if not walking and _weight == 0.0:
		return
	_weight = move_toward(_weight, 1.0 if walking else 0.0, delta / SETTLE_SECONDS)
	var sway := sin(_phase) * smoothstep(0.0, 1.0, _weight)
	# O offset da célula posiciona os pés na origem local do Sprite2D.
	_sprite.rotation = SWAY * sway
	_sprite.position.y = -BOB * absf(sway)

