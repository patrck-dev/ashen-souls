class_name BossSpecial
extends RefCounted

enum Phase { COOLDOWN, WARNING, EXECUTION, RECOVERY }

const EPSILON := 0.000001
const HERO_LAYER := 4
const INK := Color("#ff8069")

var spec: LesserBossSpec
var phase := Phase.COOLDOWN
var remaining: float
var origin: Vector2
var direction := Vector2.RIGHT
var centers := PackedVector2Array()
var length: float
var traveled: float
var _hits: Dictionary[int, bool] = {}


var _profiles: Array[LesserBossSpec] = []
var cooldowns := PackedFloat64Array()
var _gap: float
var _gap_duration: float
var _cast_index := -1
var summon_resolutions: int
var spawned_reinforcements: int
var pool_remaining: float
var _pool_clock: float
var _pool_spec: LesserBossSpec
var _pool_centers := PackedVector2Array()
var _priority_target: WeakRef
var _blast_number := 1
var _random: RandomNumberGenerator


func _init(definition: LesserBossSpec) -> void:
	spec = definition
	_profiles.append(definition)
	cooldowns.append(definition.cooldown_seconds)
	if definition.secondary != null:
		_profiles.append(definition.secondary)
		cooldowns.append(definition.secondary.cooldown_seconds)
	if definition.tertiary != null:
		_profiles.append(definition.tertiary)
		cooldowns.append(definition.tertiary.cooldown_seconds)
	_gap_duration = definition.special_gap
	remaining = definition.cooldown_seconds


func elapse_approach(delta: float) -> void:
	for index in cooldowns.size():
		cooldowns[index] -= delta
	remaining = _next_wait()


func seed_random(value: int) -> void:
	_random = RandomNumberGenerator.new()
	_random.seed = value


func advance(boss: CombatBoss, delta: float, heroes: Array[CombatHero]) -> bool:
	var busy := phase != Phase.COOLDOWN
	while boss.is_targetable():
		if phase == Phase.COOLDOWN:
			var wait := _next_wait()
			var cooldown_step := minf(delta, wait)
			_tick(boss, heroes, cooldown_step)
			delta -= cooldown_step
			remaining = _next_wait()
			if remaining <= EPSILON and _try_prepare(boss, heroes):
				busy = true
				continue
			_tick(boss, heroes, delta)
			remaining = _next_wait()
			return busy
		var step := minf(delta, remaining)
		remaining -= step
		delta -= step
		_tick(boss, heroes, step)
		if phase == Phase.EXECUTION and spec.shape == LesserBossSpec.Shape.CHARGE:
			_charge(boss, step, heroes)
		if remaining > EPSILON:
			return true
		match phase:
			Phase.WARNING:
				boss.show_lesser_attack()
				if spec.shape == LesserBossSpec.Shape.CHARGE:
					phase = Phase.EXECUTION
					remaining = minf(spec.charge_seconds, length / spec.charge_speed)
				elif spec.shape == LesserBossSpec.Shape.SEQUENCE:
					_blast(boss, heroes)
				else:
					_impact(boss, heroes)
					_recover()
			Phase.EXECUTION:
				if spec.shape == LesserBossSpec.Shape.SEQUENCE:
					_blast(boss, heroes)
				else:
					_recover()
			Phase.RECOVERY:
				phase = Phase.COOLDOWN
				cooldowns[_cast_index] = spec.cooldown_seconds
				_cast_index = -1
				_gap = _gap_duration
	return busy


func _available(index: int) -> bool:
	var profile := _profiles[index]
	return profile.shape != LesserBossSpec.Shape.REINFORCEMENTS or summon_resolutions < profile.summon_limit


func _next_wait() -> float:
	var earliest := INF
	for index in cooldowns.size():
		if _available(index):
			earliest = minf(earliest, cooldowns[index])
	return maxf(_gap, maxf(0.0, earliest))


func _try_prepare(boss: CombatBoss, heroes: Array[CombatHero]) -> bool:
	var ready: Array[int] = []
	for index in cooldowns.size():
		if _available(index) and cooldowns[index] <= EPSILON:
			ready.append(index)
	ready.sort_custom(func(a: int, b: int) -> bool:
		return a < b if is_equal_approx(cooldowns[a], cooldowns[b]) else cooldowns[a] < cooldowns[b])
	for index in ready:
		spec = _profiles[index]
		if _prepare(boss, heroes):
			_cast_index = index
			return true
	return false


func _tick(boss: CombatBoss, heroes: Array[CombatHero], delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	for index in cooldowns.size():
		if index != _cast_index:
			cooldowns[index] -= delta
	if pool_remaining <= 0.0:
		return
	var step := minf(pool_remaining, delta)
	pool_remaining = maxf(0.0, pool_remaining - step)
	_pool_clock -= step
	var radius_squared := _pool_spec.radius * _pool_spec.radius
	while _pool_clock <= EPSILON:
		_pool_clock += _pool_spec.pool_interval
		for hero: CombatHero in heroes.duplicate():
			if hero.summoner_id == 0 and hero.is_targetable() \
					and _inside_areas(hero.global_position, _pool_centers, radius_squared):
				hero.health.take_damage(_pool_spec.damage, -boss.spawn_id)


func _impact(boss: CombatBoss, heroes: Array[CombatHero]) -> void:
	match spec.shape:
		LesserBossSpec.Shape.POOL:
			_pool_spec = spec
			_pool_centers = centers.duplicate()
			pool_remaining = spec.pool_seconds
			_pool_clock = spec.pool_interval
		LesserBossSpec.Shape.REINFORCEMENTS:
			summon_resolutions += 1
			spawned_reinforcements += boss.special_combat.spawn_boss_reinforcements(centers, spec.reinforcement_ids)
		_:
			_hit(boss, heroes, 0.0, length)


func _blast(boss: CombatBoss, heroes: Array[CombatHero]) -> void:
	var center := centers[0]
	centers.remove_at(0)
	var radius_squared := spec.radius * spec.radius
	for hero: CombatHero in heroes.duplicate():
		if hero.summoner_id == 0 and hero.is_targetable() \
				and GroundArea.contains(hero.global_position, center, radius_squared):
			hero.health.take_damage(spec.damage, -boss.spawn_id)
	_blast_number += 1
	if centers.is_empty():
		_recover()
	else:
		phase = Phase.EXECUTION
		remaining = spec.sequence_interval


func cancel() -> void:
	phase = Phase.COOLDOWN
	remaining = spec.cooldown_seconds
	pool_remaining = 0.0
	_hits.clear()
	centers.clear()
	_pool_centers.clear()
	_priority_target = null

func _prepare(boss: CombatBoss, heroes: Array[CombatHero]) -> bool:
	var targets: Array[CombatHero] = []
	for hero in heroes:
		if hero.summoner_id == 0 and hero.is_targetable():
			targets.append(hero)
	if targets.is_empty():
		return false
	origin = boss.global_position
	centers.clear()
	_priority_target = null
	_blast_number = 1
	if not boss.is_demon_lord():
		targets.sort_custom(func(a: CombatHero, b: CombatHero) -> bool:
			var da := origin.distance_squared_to(a.global_position)
			var db := origin.distance_squared_to(b.global_position)
			return a.spawn_id < b.spawn_id if da == db else da < db)
		direction = origin.direction_to(targets[0].global_position)
		if direction == Vector2.ZERO:
			direction = Vector2.LEFT if boss.sprite.flip_h else Vector2.RIGHT
		boss._face_motion(direction.x)
	length = spec.length
	traveled = 0.0
	_hits.clear()
	if spec.shape == LesserBossSpec.Shape.ROOTS:
		for index in mini(spec.target_count, targets.size()):
			centers.append(targets[index].global_position)
	elif spec.shape in [LesserBossSpec.Shape.POOL, LesserBossSpec.Shape.SEQUENCE]:
		for hero in targets:
			if not centers.has(hero.global_position):
				centers.append(hero.global_position)
				if centers.size() == spec.target_count:
					break
	elif spec.shape in [LesserBossSpec.Shape.SELF_CIRCLE, LesserBossSpec.Shape.ANNULUS]:
		centers.append(origin)
	elif spec.shape == LesserBossSpec.Shape.RANDOM_CIRCLE:
		var bounds := boss.special_bounds
		if not bounds.has_area():
			return false
		if _random == null:
			_random = RandomNumberGenerator.new()
		centers.append(Vector2(_random.randf_range(bounds.position.x, bounds.end.x),
			_random.randf_range(bounds.position.y, bounds.end.y)))
	elif spec.shape == LesserBossSpec.Shape.PRIORITY:
		var priority := targets[0]
		for hero in targets:
			if hero.effective_attack() > priority.effective_attack():
				priority = hero
		_priority_target = weakref(priority)
		centers.append(priority.global_position)
	elif spec.shape == LesserBossSpec.Shape.CLUSTER_CIRCLE:
		var best := -1
		var radius_squared := spec.radius * spec.radius
		for candidate in targets:
			var count := 0
			for target in targets:
				if GroundArea.contains(target.global_position, candidate.global_position, radius_squared):
					count += 1
			if count > best:
				best = count
				centers = PackedVector2Array([candidate.global_position])
	elif spec.shape == LesserBossSpec.Shape.REINFORCEMENTS:
		centers = boss.special_combat.plan_boss_reinforcements(boss, spec.spawn_inner,
			spec.spawn_outer, spec.reinforcement_ids.size())
	elif spec.shape == LesserBossSpec.Shape.CHARGE:
		length = _charge_length(boss)
		if length <= EPSILON:
			return false
	phase = Phase.WARNING
	remaining = spec.warning_seconds
	return true


func _charge_length(boss: CombatBoss) -> float:
	var bounds := boss.special_bounds.grow(-boss._body_radius())
	var distance := minf(spec.length, spec.charge_speed * spec.charge_seconds)
	for axis in 2:
		if absf(direction[axis]) > EPSILON:
			var edge := bounds.end[axis] if direction[axis] > 0.0 else bounds.position[axis]
			distance = minf(distance, maxf(0.0, (edge - origin[axis]) / direction[axis]))
	var collision := KinematicCollision2D.new()
	var base_mask := boss.collision_mask
	# Heróis são alvos da varredura. Torre e demais corpos de obstáculo conservam colisão.
	boss.collision_mask = base_mask & ~HERO_LAYER
	var blocked := boss.test_move(boss.global_transform, direction * distance, collision)
	boss.collision_mask = base_mask
	return clampf(collision.get_travel().dot(direction), 0.0, distance) if blocked else distance


func _charge(boss: CombatBoss, delta: float, heroes: Array[CombatHero]) -> void:
	var previous := boss.global_position
	var distance := minf(length - traveled, spec.charge_speed * delta)
	var base_mask := boss.collision_mask
	boss.collision_mask = base_mask & ~HERO_LAYER
	var collision := boss.move_and_collide(direction * distance)
	boss.collision_mask = base_mask
	var next := clampf((boss.global_position - origin).dot(direction), traveled, length)
	if next > traveled:
		_hit(boss, heroes, traveled, next)
	traveled = next
	boss._face_motion(boss.global_position.x - previous.x)
	if collision != null:
		length = traveled
		remaining = 0.0


func _hit(boss: CombatBoss, heroes: Array[CombatHero], start: float, end: float) -> void:
	var radius_squared := spec.radius * spec.radius
	var inner_squared := spec.inner_radius * spec.inner_radius
	for hero: CombatHero in heroes.duplicate():
		if not hero.is_targetable() or hero.summoner_id != 0 or _hits.has(hero.spawn_id):
			continue
		if spec.shape == LesserBossSpec.Shape.PRIORITY and hero != _priority_target.get_ref():
			continue
		var offset := hero.global_position - origin
		var projection := offset.dot(direction)
		var inside := projection >= start - EPSILON and projection <= end + EPSILON \
			and absf(offset.cross(direction)) <= spec.width * 0.5
		if not centers.is_empty():
			inside = _inside_areas(hero.global_position, centers, radius_squared)
		if spec.shape == LesserBossSpec.Shape.ANNULUS:
			inside = inside and GroundArea.distance_squared(offset) >= inner_squared
		if inside:
			_hits[hero.spawn_id] = true
			hero.health.take_damage(spec.damage, -boss.spawn_id)


static func _inside_areas(position: Vector2, points: PackedVector2Array, radius_squared: float) -> bool:
	for point in points:
		if GroundArea.contains(position, point, radius_squared):
			return true
	return false


func _recover() -> void:
	phase = Phase.RECOVERY
	remaining = spec.recovery_seconds


func draw_on(canvas: Node2D) -> void:
	if pool_remaining > 0.0:
		for point in _pool_centers:
			GroundArea.draw_fill(canvas, point, _pool_spec.radius, Color(_pool_spec.pool_ink, 0.31))
			GroundArea.draw_ring(canvas, point, _pool_spec.radius, _pool_spec.pool_ink, 1.5)
	if phase == Phase.RECOVERY and spec.shape in [LesserBossSpec.Shape.SELF_CIRCLE, LesserBossSpec.Shape.RANDOM_CIRCLE]:
		var wave := (spec.recovery_seconds - remaining) / 0.35
		if wave < 1.0:
			GroundArea.draw_ring(canvas, centers[0], maxf(1.0, spec.radius * wave),
				Color(INK, 1.0 - wave), 2.0)
	if phase not in [Phase.WARNING, Phase.EXECUTION]:
		return
	if spec.shape == LesserBossSpec.Shape.ANNULUS:
		GroundArea.draw_ring(canvas, origin, (spec.radius + spec.inner_radius) * 0.5,
			Color(INK, 0.20), spec.radius - spec.inner_radius)
		for radius: float in [spec.inner_radius, spec.radius]:
			GroundArea.draw_ring(canvas, origin, radius, INK, 1.5)
		return
	if spec.shape not in [LesserBossSpec.Shape.CLEAVE, LesserBossSpec.Shape.CHARGE]:
		var reach := 7.0 if spec.shape == LesserBossSpec.Shape.REINFORCEMENTS else spec.radius
		for point in centers:
			if spec.shape == LesserBossSpec.Shape.REINFORCEMENTS:
				canvas.draw_circle(point, reach, Color(INK, 0.20))
				canvas.draw_arc(point, reach, 0, TAU, 48, INK, 1.5, true)
			else:
				GroundArea.draw_fill(canvas, point, reach, Color(INK, 0.20))
				GroundArea.draw_ring(canvas, point, reach, INK, 1.5)
		if spec.shape == LesserBossSpec.Shape.SEQUENCE:
			for index in centers.size():
				canvas.draw_string(ThemeDB.fallback_font, centers[index] + Vector2(-4, 6),
					str(_blast_number + index), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		elif spec.shape == LesserBossSpec.Shape.PRIORITY:
			var target := _priority_target.get_ref() as CombatHero
			if is_instance_valid(target) and target.is_targetable():
				canvas.draw_string(ThemeDB.fallback_font, target.hit_point.global_position + Vector2(-4, -12),
					"!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	elif length > EPSILON:
		var side := direction.orthogonal() * spec.width * 0.5
		var end := origin + direction * length
		var polygon := PackedVector2Array([origin - side, end - side, end + side, origin + side])
		canvas.draw_colored_polygon(polygon, Color(INK, 0.20))
		polygon.append(polygon[0])
		canvas.draw_polyline(polygon, INK, 1.5, true)
