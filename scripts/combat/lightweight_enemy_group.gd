extends Node2D

const ENEMY := preload("res://scenes/lightweight_enemy.tscn")
const Enemy := preload("res://scripts/combat/lightweight_enemy.gd")
const FOOTPRINT: CircleShape2D = preload("res://data/enemies/lightweight_footprint.tres")
const SPAWN_QUERY_MASK := 15
const CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")

signal target_defeated(target: LightweightEnemyTarget)
signal enemy_defeated(enemy: Enemy)
signal enemy_added(enemy: Enemy)
signal enemy_removed(enemy: Enemy)
signal ranged_attack(enemy: Enemy, target: LightweightEnemyTarget)

@export var profile: LightweightEnemyProfile = preload("res://data/enemies/lightweight_common.tres")

var hits_caused: int
var hits_received: int
var deaths: int
var running := true
## Zero deixa a população a cargo dos presets de diagnóstico.
var live_limit: int
var ashen_fade_enabled := true
var crystal_drop_enabled := true
var death_effects: DeathEffects
var crystals: CrystalCollection
var common_collisions := false:
	set(value):
		if common_collisions == value:
			return
		common_collisions = value
		for enemy: Enemy in _enemies:
			enemy.set_collision_mask_value(Enemy.COMMON_ENEMY_LAYER, value)
			if not value:
				enemy.reset_congestion()
		blocked_enemies = 0
		movement_attempts_per_second = 0.0
		_sample_attempts = 0
		_sample_started = _simulation_time
var congestion_aware := false:
	set(value):
		if congestion_aware == value:
			return
		congestion_aware = value
		if not value:
			for enemy: Enemy in _enemies:
				enemy.reset_congestion()
			blocked_enemies = 0
var blocked_enemies: int
var movement_attempts_per_second: float
var _sample_attempts: int
var _sample_started: float
var _spawn_points: PackedVector2Array
var _population: int
var _spawn_query: PhysicsShapeQueryParameters2D
var _spawn_cursor: int
var _enemies: Array[Enemy] = []
var _targets: Array[LightweightEnemyTarget] = []
var _spawn_id: int
var _search_tick: int
var _simulation_time: float
var _tower: Rect2
var _tower_target: LightweightEnemyTarget
var _blocked: Rect2
var _corners := PackedVector2Array()
var _edges := PackedVector2Array()


func _ready() -> void:
	y_sort_enabled = true
	child_exiting_tree.connect(_unregister)


func _exit_tree() -> void:
	if _tower_target != null:
		_tower_target.active = false
	for target: LightweightEnemyTarget in _targets:
		target.active = false
	_targets.clear()


func spawn(species: EnemySpecies, point: Vector2, level := 1, stats: EnemyStats = null, id := 0) -> Enemy:
	if common_collisions:
		var world_point := to_global(point)
		if not is_spawn_clear(world_point):
			return null
		var diameter_squared := (2.0 * FOOTPRINT.radius) ** 2
		for enemy: Enemy in _enemies:
			if enemy.global_position.distance_squared_to(world_point) < diameter_squared:
				return null
	return _add_enemy(species, point, level, stats, id)


func _add_enemy(species: EnemySpecies, point: Vector2, level: int, stats: EnemyStats = null, id := 0) -> Enemy:
	if live_limit > 0 and count() >= live_limit:
		return null
	_spawn_id = maxi(_spawn_id + 1, id)
	var enemy: Enemy = ENEMY.instantiate()
	enemy.configure(species, _spawn_id, stats if stats != null else profile, level)
	enemy.set_collision_mask_value(Enemy.COMMON_ENEMY_LAYER, common_collisions)
	enemy.position = point
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy), CONNECT_ONE_SHOT)
	enemy.damaged.connect(_on_enemy_damaged)
	_enemies.append(enemy)
	add_child(enemy)
	enemy_added.emit(enemy)
	return enemy


func despawn(enemy: Enemy) -> void:
	if is_instance_valid(enemy) and enemy.get_parent() == self:
		remove_child(enemy)
		enemy.queue_free()


func count() -> int:
	return _enemies.size()


func live_targets() -> Array[Enemy]:
	return _enemies


func prepare_population(points: PackedVector2Array, population: int) -> void:
	_spawn_points = points
	_population = mini(population, points.size())


func sheet_count() -> int:
	return CATALOG.lightweight_pool.size()


func spawn_diagnostic(point: Vector2, stats: EnemyStats, id: int, level := 1) -> Enemy:
	var pool := CATALOG.lightweight_pool
	return spawn(pool[_spawn_id % pool.size()], to_local(point), level, stats, id)


func spawn_wave(sheet_index: int, origin: Vector2, entry: Vector2, level: int, stats: EnemyStats, id: int) -> Enemy:
	return spawn_approaching(CATALOG.lightweight_pool[sheet_index], origin, entry, level, stats, id)


func spawn_approaching(species: EnemySpecies, origin: Vector2, entry: Vector2,
		level: int, stats: EnemyStats, id: int) -> Enemy:
	if not is_spawn_clear(origin):
		return null
	var enemy := _add_enemy(species, to_local(origin), level, stats, id)
	if enemy != null:
		enemy.plan_approach(entry)
	return enemy


func replenish() -> void:
	var missing := _population - _enemies.size()
	if missing <= 0:
		return
	var pool := CATALOG.lightweight_pool
	var candidates := _spawn_points.size() if common_collisions else _population
	# Reserva sondagens para os pontos bloqueados e tenta os demais nos próximos ticks.
	for attempt in mini(candidates, missing * 2 + 16):
		var point := _spawn_points[_spawn_cursor % candidates]
		_spawn_cursor += 1
		if common_collisions and not is_spawn_clear(point):
			continue
		# Os pontos distintos da grade já têm folga entre si, inclusive no mesmo lote.
		if _add_enemy(pool[_spawn_id % pool.size()], to_local(point), 1) == null:
			return
		missing -= 1
		if missing == 0:
			return


func is_spawn_clear(world_point: Vector2) -> bool:
	for target: LightweightEnemyTarget in _targets:
		if target.receiver == null:
			continue
		# A posição do nó já reflete um drop, mesmo antes do próximo passo físico.
		var ally := target.receiver.get_parent() as Node2D
		var separation := FOOTPRINT.radius + target.radius
		if ally.global_position.distance_squared_to(world_point) < separation * separation:
			return false
	if _spawn_query == null:
		_spawn_query = PhysicsShapeQueryParameters2D.new()
		var probe := CircleShape2D.new()
		probe.radius = FOOTPRINT.radius + 1.0
		_spawn_query.shape = probe
		_spawn_query.collision_mask = SPAWN_QUERY_MASK
		_spawn_query.margin = 0.08
	_spawn_query.transform = Transform2D(0.0, world_point)
	return get_world_2d().direct_space_state.intersect_shape(_spawn_query, 1).is_empty()


func clear_enemies() -> void:
	for index in range(_enemies.size() - 1, -1, -1):
		despawn(_enemies[index])


func set_tower(footprint: Rect2, target: LightweightEnemyTarget) -> void:
	_tower = footprint
	_tower_target = target
	_tower_target.active = true
	_blocked = footprint.grow(FOOTPRINT.radius + 0.5)
	var route := footprint.grow(FOOTPRINT.radius + 2.0)
	_corners = _rect_corners(route)
	_edges = _rect_corners(_blocked)


func register_target(target: LightweightEnemyTarget) -> void:
	if target.active:
		return
	target.active = true
	_targets.append(target)


func unregister_target(target: LightweightEnemyTarget) -> void:
	target.active = false
	_targets.erase(target)


func damage_all(amount: float) -> void:
	for index in range(_enemies.size() - 1, -1, -1):
		damage_enemy(_enemies[index], amount)


func damage_area(center: Vector2, radius: float, amount: float) -> void:
	var radius_squared := radius * radius
	for index in range(_enemies.size() - 1, -1, -1):
		var enemy := _enemies[index]
		if GroundArea.contains(enemy.global_position, center, radius_squared):
			damage_enemy(enemy, amount)


func damage_enemy(enemy: Enemy, amount: float) -> void:
	enemy.take_damage(amount)


var black_holes: Array[PersistentDamageAreas.Area] = []
var _ice_material: ShaderMaterial


func freeze_area(center: Vector2, radius: float, duration: float, rule: SoulCardEffect, show_tint: bool) -> void:
	if show_tint:
		if _ice_material == null:
			_ice_material = ShaderMaterial.new()
			_ice_material.shader = preload("res://scripts/combat/enemy_freeze.gdshader")
		_ice_material.set_shader_parameter(&"ice_color", rule.freeze_tint_color)
		_ice_material.set_shader_parameter(&"strength", rule.freeze_tint_strength)
	var squared := radius * radius
	for enemy: Enemy in _enemies:
		if enemy.species.kind == EnemySpecies.Kind.COMMON and enemy.is_targetable() \
				and GroundArea.contains(enemy.global_position, center, squared):
			enemy.freeze(duration, rule.freeze_movement, rule.freeze_damage_received, _ice_material if show_tint else null)


func _black_hole_motion(origin: Vector2, delta: float) -> Vector2:
	var nearest: PersistentDamageAreas.Area
	var nearest_squared := INF
	for area in black_holes:
		var offset := origin - area.center
		var squared := offset.length_squared()
		if squared < nearest_squared and GroundArea.distance_squared(offset) <= area.radius_squared:
			nearest = area
			nearest_squared = squared
	if nearest == null:
		return Vector2.INF
	var rule := nearest.card_effect
	if nearest_squared <= rule.pull_stop_radius * rule.pull_stop_radius:
		return Vector2.ZERO
	var step := rule.pull_speed * minf(delta, nearest.duration - nearest.elapsed)
	var distance := sqrt(nearest_squared)
	return (nearest.center - origin) * (minf(step, distance - rule.pull_stop_radius) / distance)


func advance(delta: float, move_and_attack := true, common_speed := -1.0,
		slow_fraction := 1.0, can_attack := true) -> void:
	_simulation_time += delta
	for index in range(black_holes.size() - 1, -1, -1):
		var area := black_holes[index]
		if area.elapsed + PersistentDamageAreas.EPSILON >= area.duration:
			black_holes.remove_at(index)
	var pulling := not black_holes.is_empty()
	var retry_clock := _simulation_time if common_collisions and congestion_aware else -1.0
	if not move_and_attack:
		var pull_attempts := 0
		for enemy: Enemy in _enemies:
			var pull := Vector2.INF
			if pulling and enemy.freeze_motion > 0.0 and enemy.is_targetable() \
					and enemy.species.kind == EnemySpecies.Kind.COMMON:
				pull = _black_hole_motion(enemy.global_position, delta)
			if enemy.advance(pull if pull.is_finite() else Vector2.ZERO, delta, enemy.stats.move_speed, retry_clock):
				pull_attempts += 1
			if enemy.freeze_remaining > 0.0:
				enemy.advance_freeze(delta)
		blocked_enemies = 0
		if common_collisions:
			_sample_movement(pull_attempts)
		return
	var search_ticks := maxi(1, roundi(profile.target_search_interval / maxf(delta, 0.000001)))
	var search_slot := _search_tick % search_ticks
	_search_tick += 1
	var detection_squared := profile.detection_radius * profile.detection_radius
	var attempts := 0
	var blocked := 0
	for enemy: Enemy in _enemies:
		if not running:
			break
		if enemy.freeze_remaining > 0.0 and enemy.freeze_motion <= 0.0 and enemy.freeze_remaining >= delta:
			enemy.advance(Vector2.ZERO, delta, enemy.stats.move_speed, retry_clock)
			enemy.advance_freeze(delta)
			continue
		var attempted: bool
		var speed := enemy.stats.move_speed
		if common_speed >= 0.0 and enemy.species.kind == EnemySpecies.Kind.COMMON:
			speed = lerpf(speed, common_speed, slow_fraction)
		if enemy.approaching:
			attempted = enemy.advance_approach(delta, retry_clock, speed)
		else:
			var origin := enemy.global_position
			var target := enemy.pursuit_target
			var previous_target := target
			if target != null and (not target.active or origin.distance_squared_to(target.position) > detection_squared):
				enemy.detour_corner = -1
				target = null
			if target == null and not _targets.is_empty() and detection_squared > 0.0 \
					and (enemy.spawn_id - 1) % search_ticks == search_slot:
				target = _nearest_target(origin, detection_squared)
			if target != previous_target:
				enemy.pursuit_target = target
				enemy.reset_congestion()
			var pull := Vector2.INF
			if pulling and enemy.freeze_motion > 0.0 and enemy.species.kind == EnemySpecies.Kind.COMMON:
				pull = _black_hole_motion(origin, delta)
			attempted = _advance_pursuit(enemy, origin, target, delta, speed, retry_clock, pull, can_attack)
			if enemy.freeze_remaining > 0.0:
				enemy.advance_freeze(delta)
		if attempted and common_collisions:
			attempts += 1
		if retry_clock >= 0.0 and enemy.locomotion == Enemy.Locomotion.BLOCKED:
			blocked += 1
	if common_collisions:
		blocked_enemies = blocked
		_sample_movement(attempts)


func _sample_movement(attempts: int) -> void:
	_sample_attempts += attempts
	var elapsed := _simulation_time - _sample_started
	if elapsed >= 0.5:
		movement_attempts_per_second = _sample_attempts / elapsed
		_sample_attempts = 0
		_sample_started = _simulation_time


func _nearest_target(origin: Vector2, limit: float) -> LightweightEnemyTarget:
	var nearest: LightweightEnemyTarget = null
	for target: LightweightEnemyTarget in _targets:
		var distance := origin.distance_squared_to(target.position)
		if distance <= limit and (nearest == null or distance < limit):
			nearest = target
			limit = distance
	return nearest


func _advance_pursuit(enemy: Enemy, origin: Vector2, target: LightweightEnemyTarget,
		delta: float, speed: float, retry_clock: float, pull := Vector2.INF, can_attack := true) -> bool:
	var reach := enemy.attack_reach
	var step := speed * delta
	var destination: Vector2
	var route_blocked := false
	if target == null:
		target = _tower_target
		if not target.active:
			return enemy.advance(pull if pull.is_finite() else Vector2.ZERO, delta, enemy.stats.move_speed, retry_clock)
		destination = origin.clamp(_tower.position, _tower.end)
	else:
		destination = target.position
		reach += target.radius
		route_blocked = _crosses_tower(origin, destination)
		if route_blocked:
			var corner := enemy.detour_corner
			if corner < 0 or origin.distance_squared_to(_corners[corner]) <= 0.0001:
				corner = _next_corner(origin, destination)
				enemy.detour_corner = corner
			if corner >= 0:
				var detour_motion := pull if pull.is_finite() else origin.move_toward(_corners[corner], step) - origin
				return enemy.advance(detour_motion, delta, enemy.stats.move_speed, retry_clock)
		enemy.detour_corner = -1
	var distance_squared := origin.distance_squared_to(destination)
	var stop := reach + 0.001
	if distance_squared <= stop * stop:
		var moved := enemy.advance(pull if pull.is_finite() else Vector2.ZERO, delta, enemy.stats.move_speed, retry_clock)
		if can_attack and enemy.freeze_remaining <= 0.0 and not route_blocked \
				and enemy.next_attack_at <= _simulation_time + 0.000001 \
				and (not moved or enemy.global_position.distance_squared_to(destination) <= stop * stop):
			_try_attack(enemy, target, destination.x - origin.x)
		return moved
	var motion := pull if pull.is_finite() else origin.move_toward(destination, minf(step, sqrt(distance_squared) - reach)) - origin
	return enemy.advance(motion, delta, enemy.stats.move_speed, retry_clock)


func _try_attack(enemy: Enemy, target: LightweightEnemyTarget, horizontal: float) -> void:
	# O chamador já validou o contorno e o alcance neste mesmo passo.
	if enemy.stats.attack_type == EnemyStats.AttackType.RANGED:
		ranged_attack.emit(enemy, target)
		enemy.start_attack(horizontal, profile.attack_pose_seconds, _simulation_time + enemy.stats.attack_interval)
	elif target.receive_hit(enemy.stats.attack_damage, -enemy.spawn_id):
		enemy.start_attack(horizontal, profile.attack_pose_seconds, _simulation_time + enemy.stats.attack_interval)
		_record_hit(target)


func resolve_projectile_hit(target: LightweightEnemyTarget, damage: float, source_id: int) -> void:
	if target.receive_hit(damage, source_id):
		_record_hit(target)


func _record_hit(target: LightweightEnemyTarget) -> void:
	hits_caused += 1
	if target.hp == 0 and target.active:
		if target == _tower_target:
			target.active = false
		else:
			unregister_target(target)
		target_defeated.emit(target)


func _next_corner(origin: Vector2, destination: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for index in 4:
		var entry := _corners[index]
		var approach := origin.distance_to(entry)
		if _crosses_tower(origin, entry):
			continue
		# Um desvio pela base retangular pode passar por até dois cantos vizinhos.
		for offset in range(-1, 2):
			var exit_index := (index + offset + 4) % 4
			var exit := _corners[exit_index]
			if _crosses_tower(exit, destination):
				continue
			var distance := approach + entry.distance_to(exit) + exit.distance_to(destination)
			if distance < best_distance:
				best_distance = distance
				best = exit_index if approach <= 0.01 else index
	return best


func _crosses_tower(origin: Vector2, destination: Vector2) -> bool:
	if not Rect2(origin, Vector2.ZERO).expand(destination).intersects(_blocked, true):
		return false
	for index in 4:
		if Geometry2D.segment_intersects_segment(origin, destination, _edges[index], _edges[(index + 1) % 4]) != null:
			return true
	return false


func _rect_corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])


func _unregister(child: Node) -> void:
	if child is Enemy and child.current_hp() > 0.0:
		_remove_live(child)


func _on_enemy_defeated(enemy: Enemy) -> void:
	_remove_live(enemy)
	deaths += 1
	if crystal_drop_enabled and crystals != null:
		crystals.drop_at(enemy.global_position, enemy.spawn_level, enemy.spawn_id)
	if ashen_fade_enabled and death_effects != null:
		death_effects.play_enemy_corpse(enemy.visual_sprite())
	enemy_defeated.emit(enemy)


func _on_enemy_damaged() -> void:
	hits_received += 1


func _remove_live(enemy: Enemy) -> void:
	if _enemies.is_empty():
		return
	if enemy.locomotion == Enemy.Locomotion.BLOCKED:
		blocked_enemies = maxi(0, blocked_enemies - 1)
	if _enemies.back() == enemy:
		_enemies.pop_back()
	else:
		_enemies.erase(enemy)
	enemy_removed.emit(enemy)
