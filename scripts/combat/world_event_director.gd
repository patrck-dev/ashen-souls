extends Node2D

enum State { IDLE, ACTIVE, SUCCESS, FAILED, CANCELLED }
const ALTAR := &"cursed_altar"
const TREASURE := &"forgotten_treasure"
const GOBLIN := &"treasure_goblin"
const PORTAL := &"abyssal_portal"
const EVENTS := {
	ALTAR: {"hp": 20.0, "clearance": 24.0, "ashes": 5, "souls": 3},
	TREASURE: {"radius": 65.0, "required": 5.0, "clearance": 65.0},
	GOBLIN: {"hp": 12.0, "clearance": 18.0, "ashes": 15, "souls": 2, "xp": 1.0},
	PORTAL: {"clearance": 33.0, "ashes": 5, "souls": 5},
}
const CATALOG := preload("res://data/enemies/species_catalog.tres")
const HUD := preload("res://scripts/ui/world_event_hud.gd")
const HUD_SCENE := preload("res://scenes/ui/world_event_hud.tscn")
const EPSILON := 0.000001
const COLORS := {ALTAR: Color("#e48755"), TREASURE: Color("#e9cc83"),
	GOBLIN: Color("#82cdb2"), PORTAL: Color("#ce9be8")}

class AltarTarget extends CombatTarget:
	var health := CombatHealth.new()

	func _ready() -> void:
		add_child(health)

	func is_targetable() -> bool:
		return health.is_alive() and health.damage_enabled

	func receive_damage(amount: float, source := 0, kind: StringName = &"damage") -> void:
		health.take_damage(amount, source, kind)

	func get_sprite_rect() -> Rect2:
		return Rect2(-20, -20, 40, 40)

class GoblinTarget extends AltarTarget:
	var leg := 0
	var stop_remaining := 0.0
	var route := PackedVector2Array()
	var horizontal := 1.0

	func _ready() -> void:
		super()
		collision_layer = 0
		collision_mask = 15
		var footprint := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 12.0
		footprint.shape = circle
		add_child(footprint)

	func travel(delta: float, speed: float, stop_duration: float) -> bool:
		while delta > EPSILON and leg < route.size():
			if stop_remaining > EPSILON:
				var waited := minf(delta, stop_remaining)
				stop_remaining -= waited
				delta -= waited
				continue
			var difference := route[leg] - global_position
			var distance := difference.length()
			var time := minf(delta, distance / speed)
			var motion := difference.normalized() * (time * speed)
			if not is_zero_approx(motion.x):
				horizontal = signf(motion.x)
			if move_and_collide(motion) != null:
				return false
			delta -= time
			if distance <= time * speed + EPSILON:
				leg += 1
				if leg < route.size():
					stop_remaining = stop_duration
		return leg == route.size()


@export_group("Natural scheduling")
## Chance per Depth, in order from I to V.
@export var natural_chances := PackedFloat32Array([0.30, 0.40, 0.50, 0.60, 0.60])
@export var first_depth_window := Vector2(120.0, 180.0)
@export var natural_window := Vector2(60.0, 120.0)
@export_range(0.0, 600.0, 0.1, "suffix:s") var warmup_seconds := 120.0
@export_range(0.0, 600.0, 0.1, "suffix:s") var closing_buffer := 60.0
@export_range(0.0, 600.0, 0.1, "suffix:s") var rest_interval := 30.0
@export_group("Encounter timing and placement")
@export var event_durations: Dictionary[StringName, float] = {
	ALTAR: 45.0, TREASURE: 40.0, GOBLIN: 30.0, PORTAL: 45.0,
}
@export_range(0.0, 60.0, 0.1, "suffix:s") var warning_lead := 1.5
@export var spawn_times := PackedFloat32Array([10, 20, 30])
@export var reinforcement_ring := Vector2(64, 112)
@export var safe_spawn_distance := 32.0
@export_group("Treasure Goblin")
@export_range(1.0, 1000.0, 1.0, "suffix:px/s") var goblin_speed := 65.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var goblin_stop_duration := 2.0
@export var goblin_route_length := Vector2(650, 1100)
@export_group("Abyssal Portal")
@export_range(0.1, 60.0, 0.1, "suffix:s") var portal_emit_interval := 3.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var portal_last_emission := 30.0

var combat: ArenaCombat
var lab_depth := 0
var state := State.IDLE
var event_id: StringName
var serial := 0
var center := Vector2.ZERO
var elapsed := 0.0
var opening := 0.0
var remaining_rest := 0.0
var notice_remaining := 0.0
var awarded := Vector3i.ZERO
var emitted_count := 0
var altar: AltarTarget
var goblin: GoblinTarget
var escaped := false
var portal_count := 0
var portal_kills := 0
const PORTAL_TOTALS := [6, 8, 10, 12, 15]
const PORTAL_LEVELS := [Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(8, 9), Vector2i(9, 10)]
var warning_positions := PackedVector2Array()
var _warning_ids: Array[StringName] = []
var _group := 0
var _warned := false
var _natural_depth := -1
var _natural_time := 0.0
var _attempted_depths: Dictionary[int, bool] = {}
var _event_counts: Dictionary[StringName, int] = {}
var _has_repeated_type := false
var _natural_rng := RandomNumberGenerator.new()
var _placement_rng := RandomNumberGenerator.new()
var _loot_rng := RandomNumberGenerator.new()
var _goblin_preview := PackedVector2Array()
var _portal_queue: Array[EnemySpecies] = []
var _portal_live: Dictionary[int, bool] = {}


func configure(arena_combat: ArenaCombat, seed_value: int) -> void:
	combat = arena_combat
	_natural_rng.seed = seed_value ^ 0x57455654
	_placement_rng.seed = seed_value ^ 0x504F494E
	_loot_rng.seed = seed_value ^ 0x4C4F4F54
	combat.enemy_died.connect(_on_enemy_died)
	z_index = 3


func attach_hud() -> void:
	var hud := HUD_SCENE.instantiate() as HUD
	hud.director = self
	add_child(hud)


func depth() -> int:
	return combat.journey.depth_index if combat.journey != null else lab_depth


func _can_start() -> bool:
	return combat.running and combat.arena.tower.health.is_alive() and state != State.ACTIVE


func _find_position(id: StringName, lab_field: Rect2) -> Vector2:
	var search := combat.arena.combat_bounds.intersection(combat.arena.get_visible_world_rect())
	if lab_field.has_area():
		search = search.intersection(lab_field)
	search = search.grow(-float(EVENTS[id].clearance))
	if not search.has_area():
		return Vector2.INF
	var grid := Vector2i(12, 8)
	var start := _placement_rng.randi_range(0, grid.x * grid.y - 1)
	for index in grid.x * grid.y:
		var slot := (start + index * 37) % (grid.x * grid.y)
		var column := slot % grid.x
		@warning_ignore("integer_division")
		var row := slot / grid.x
		var fraction := (Vector2(column, row) + Vector2(0.5, 0.5)) / Vector2(grid)
		var point := search.position + search.size * fraction
		if not _position_valid(id, point):
			continue
		if id == GOBLIN:
			var route := _find_goblin_route(point)
			if route.is_empty():
				continue
			_goblin_preview = route
		return point
	return Vector2.INF


func _position_valid(id: StringName, point: Vector2) -> bool:
	if not point.is_finite():
		return false
	var clearance: float = EVENTS[id].clearance
	var arena := combat.arena
	var field := arena.combat_bounds.intersection(arena.get_visible_world_rect()).grow(-clearance)
	if not field.has_area() or not field.has_point(point) \
			or arena.tower.get_footprint().grow(clearance + 8.0).has_point(point) \
			or not combat.lightweight_enemies.is_spawn_clear(point) \
			or point.distance_to(arena.tower.global_position) > combat.max_distance_from_tower - 24.0:
		return false
	for enemy in combat.enemy_targets():
		if enemy.is_targetable() and point.distance_squared_to(enemy.global_position) <= 28.0 * 28.0:
			return false
	for hero in combat.living_heroes(false):
		if point.distance_squared_to(hero.global_position) < 28.0 * 28.0:
			return false
	if id == PORTAL:
		var area := arena.combat_bounds.intersection(arena.get_visible_world_rect()).grow(-15.0)
		if not area.has_area():
			return false
		for index in 12:
			var offset := Vector2.from_angle(index * TAU / 12.0) * reinforcement_ring.x
			if area.has_point(point + offset) and not arena.tower.get_footprint().grow(8).has_point(point + offset):
				return true
		return false
	return true


func _find_goblin_route(start: Vector2) -> PackedVector2Array:
	var field := combat.arena.combat_bounds.intersection(combat.arena.get_visible_world_rect()).grow(-18.0)
	if not field.has_area():
		return PackedVector2Array()
	var minimum := minf(goblin_route_length.x, maxf(field.size.x, field.size.y) * 0.76)
	var maximum := minf(goblin_route_length.y, (event_durations[GOBLIN] - 2.0 * goblin_stop_duration) * goblin_speed)
	var first_side := _placement_rng.randi_range(0, 3)
	for offset in 4:
		var side := (first_side + offset) % 4
		for fraction in [0.20, 0.50, 0.80]:
			var endpoint := Vector2(lerpf(field.position.x, field.end.x, fraction),
				lerpf(field.position.y, field.end.y, fraction))
			match side:
				0: endpoint.x = field.position.x
				1: endpoint.x = field.end.x
				2: endpoint.y = field.position.y
				3: endpoint.y = field.end.y
			var length := start.distance_to(endpoint)
			if length < minimum or length > maximum:
				continue
			var route := PackedVector2Array([start.lerp(endpoint, 0.33), start.lerp(endpoint, 0.66), endpoint])
			if _goblin_route_valid(start, route):
				return route
	return PackedVector2Array()


func _goblin_route_valid(start: Vector2, route: PackedVector2Array) -> bool:
	if route.size() != 3:
		return false
	var field := combat.arena.combat_bounds.intersection(combat.arena.get_visible_world_rect()).grow(-17.0)
	var tower := combat.arena.tower.get_footprint().grow(14.0)
	var probe := CircleShape2D.new()
	probe.radius = 12.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = probe
	query.collision_mask = 9
	var space := get_world_2d().direct_space_state
	var previous := start
	for point in route:
		if not field.has_point(point) or tower.has_point(previous):
			return false
		query.transform = Transform2D(0, previous)
		query.motion = Vector2.ZERO
		if not space.intersect_shape(query, 1).is_empty():
			return false
		query.motion = point - previous
		if space.cast_motion(query)[0] < 1.0 - EPSILON:
			return false
		previous = point
	return true


func objective_target() -> CombatTarget:
	return goblin if is_instance_valid(goblin) else altar


func goblin_exit_side() -> int:
	var exit := goblin.route[-1]
	var field := combat.arena.combat_bounds.intersection(combat.arena.get_visible_world_rect())
	var distances := [absf(exit.x - field.position.x), absf(exit.x - field.end.x),
		absf(exit.y - field.position.y), absf(exit.y - field.end.y)]
	return distances.find(distances.min())


func activate_lab(id: StringName, visible_field := Rect2()) -> bool:
	if combat.session_context() != ArenaCombat.Context.HERO_LAB or not EVENTS.has(id) \
			or not _can_start() or (id == TREASURE and combat.living_heroes().is_empty()):
		return false
	return _activate(id, visible_field)


func _activate(id: StringName, lab_field := Rect2()) -> bool:
	var point := _find_position(id, lab_field)
	if not point.is_finite():
		return false
	serial += 1
	event_id = id
	center = point
	state = State.ACTIVE
	elapsed = 0.0
	opening = 0.0
	_group = 0
	_warned = false
	awarded = Vector3i.ZERO
	emitted_count = 0
	escaped = false
	portal_count = 0
	portal_kills = 0
	if id == ALTAR:
		altar = AltarTarget.new()
		altar.health.maximum = EVENTS[id].hp
		add_child(altar)
		altar.global_position = point
		combat.add_event_target(altar)
	elif id == GOBLIN:
		goblin = GoblinTarget.new()
		goblin.health.maximum = EVENTS[id].hp
		goblin.route = _goblin_preview.duplicate()
		add_child(goblin)
		goblin.global_position = point
		combat.add_event_target(goblin)
	elif id == PORTAL:
		portal_count = PORTAL_TOTALS[depth()]
		var levels: Vector2i = PORTAL_LEVELS[depth()]
		var pool: Array[EnemySpecies] = []
		for species in CATALOG.lightweight_pool:
			if species.catalog_level >= levels.x and species.catalog_level <= levels.y:
				pool.append(species)
		for index in portal_count:
			_portal_queue.append(pool[_placement_rng.randi_range(0, pool.size() - 1)])
	queue_redraw()
	return true


func schedule_natural() -> void:
	var journey := combat.journey
	if journey == null:
		return
	if journey.state != CombatJourney.State.HORDE:
		cancel()
		return
	var index := journey.depth_index
	if not journey.active() or _attempted_depths.has(index):
		return
	var cutoff := journey.current_depth().horde_seconds - closing_buffer
	if _natural_depth != index:
		_natural_depth = index
		var window := first_depth_window if index == 0 else natural_window
		var end := minf(window.y, cutoff)
		_natural_time = INF if end < window.x else lerpf(window.x, end, minf(_natural_rng.randf(), 1.0 - EPSILON))
	if journey.horde_seconds < _natural_time:
		return
	_attempted_depths[index] = true
	if journey.horde_seconds >= cutoff or journey.combat_seconds < warmup_seconds \
			or not journey.has_emitted_horde or not _can_start() or remaining_rest > EPSILON:
		return
	var chance := natural_chances[index] if index < natural_chances.size() else 0.0
	if chance <= 0.0 or (chance < 1.0 and _natural_rng.randf() >= chance):
		return
	var eligible: Array[StringName] = []
	var has_heroes := not combat.living_heroes().is_empty()
	for id: StringName in EVENTS:
		var count: int = _event_counts.get(id, 0)
		if (count == 0 or (count == 1 and not _has_repeated_type)) and (id != TREASURE or has_heroes):
			eligible.append(id)
	if eligible.is_empty():
		return
	var id := eligible[_natural_rng.randi_range(0, eligible.size() - 1)]
	if _activate(id):
		var count: int = _event_counts.get(id, 0) + 1
		_event_counts[id] = count
		_has_repeated_type = _has_repeated_type or count == 2


func advance(delta: float) -> void:
	if combat.journey != null and not combat.journey.active():
		return
	if not combat.running or not combat.arena.tower.health.is_alive():
		cancel()
		return
	remaining_rest = maxf(0.0, remaining_rest - delta)
	notice_remaining = maxf(0.0, notice_remaining - delta)
	if state != State.ACTIVE:
		return
	if combat.journey != null and combat.journey.state != CombatJourney.State.HORDE:
		cancel()
		return
	var duration := event_durations[event_id]
	var step := minf(delta, duration - elapsed)
	elapsed += step
	if event_id == ALTAR:
		if not altar.health.is_alive():
			_complete(Vector3i(EVENTS[ALTAR].ashes, EVENTS[ALTAR].souls, 0))
			return
		_advance_altar()
	elif event_id == GOBLIN:
		if not goblin.health.is_alive():
			_complete(Vector3i(EVENTS[GOBLIN].ashes, EVENTS[GOBLIN].souls, 0))
			combat.grant_event_xp(EVENTS[GOBLIN].xp)
			return
		if goblin.travel(step, goblin_speed, goblin_stop_duration):
			escaped = true
			_close(State.FAILED)
			return
	elif event_id == PORTAL:
		if portal_kills == portal_count and emitted_count == portal_count:
			_complete(Vector3i(EVENTS[PORTAL].ashes, EVENTS[PORTAL].souls, 0))
			return
		_advance_portal()
	elif event_id == TREASURE:
		for hero in combat.living_heroes(false):
			if hero.within_reach(center, EVENTS[TREASURE].radius):
				opening += step
				break
		if opening + EPSILON >= float(EVENTS[TREASURE].required):
			_complete(treasure_reward(_loot_rng.randf(), _loot_rng.randf(), depth()))
			return
	if elapsed + EPSILON >= duration:
		_close(State.FAILED)
	queue_redraw()


func _advance_altar() -> void:
	while _group < spawn_times.size():
		if not _warned and elapsed + EPSILON >= spawn_times[_group] - warning_lead:
			_plan_group()
			_warned = true
		if elapsed + EPSILON < spawn_times[_group]:
			break
		emitted_count += combat.spawn_boss_reinforcements(warning_positions, _warning_ids, safe_spawn_distance)
		warning_positions.clear()
		_warning_ids.clear()
		_group += 1
		_warned = false


func _plan_group() -> void:
	var pool: Array[EnemySpecies] = []
	for species in CATALOG.lightweight_pool:
		if species.catalog_level in [2 * depth() + 1, 2 * depth() + 2]:
			pool.append(species)
	if pool.is_empty():
		return
	_plan_positions(3)
	for point in warning_positions:
		_warning_ids.append(pool[_placement_rng.randi_range(0, pool.size() - 1)].id)


func _plan_positions(quantity: int) -> void:
	var offset := _placement_rng.randf_range(0.0, TAU)
	if quantity <= 0:
		return
	for radius in [reinforcement_ring.x, reinforcement_ring.y]:
		for index in 12:
			var point := center + Vector2.from_angle(offset + index * TAU / 12.0) * float(radius)
			if event_id == PORTAL and not combat.arena.get_visible_world_rect().grow(-15.0).has_point(point):
				continue
			if combat.reinforcement_position_clear(point, safe_spawn_distance) \
					and not combat._near_reinforcement_marker(warning_positions, point):
				warning_positions.append(point)
				if warning_positions.size() == quantity:
					return


func _advance_portal() -> void:
	var window := (_group + 1) * portal_emit_interval
	while window <= portal_last_emission + EPSILON and not _portal_queue.is_empty():
		if not _warned and elapsed + EPSILON >= window - warning_lead:
			_plan_positions(mini(3, _portal_queue.size()))
			_warned = true
		if elapsed + EPSILON < window:
			break
		var emitted: Array[int] = []
		for index in warning_positions.size():
			var enemy := combat.spawn_reinforcement(warning_positions[index], _portal_queue[index], safe_spawn_distance)
			if enemy != null:
				_portal_live[enemy.spawn_id] = true
				emitted.append(index)
		for index in range(emitted.size() - 1, -1, -1):
			_portal_queue.remove_at(emitted[index])
		emitted_count += emitted.size()
		warning_positions.clear()
		_group += 1
		_warned = false
		window = (_group + 1) * portal_emit_interval


func _on_enemy_died(spawn_id: int, _species: StringName, kind: EnemySpecies.Kind, _context: ArenaCombat.Context) -> void:
	if state == State.ACTIVE and event_id == PORTAL and kind == EnemySpecies.Kind.COMMON and _portal_live.erase(spawn_id):
		portal_kills += 1


static func treasure_reward(roll: float, tier_roll: float, depth_index: int) -> Vector3i:
	if roll < 0.50:
		return Vector3i(10, 0, 0)
	if roll < 0.80:
		return Vector3i(0, 5, 0)
	var weights: Vector3 = SoulChoices.TIER_WEIGHTS[depth_index]
	var value := tier_roll * 100.0
	return Vector3i(0, 0, 1 if value < weights.x else (2 if value < weights.x + weights.y else 3))


func _complete(reward: Vector3i) -> void:
	_close(State.SUCCESS)
	awarded = reward
	var choices := combat.soul_choices
	if choices != null:
		choices.absorb(reward.x)
		choices.total_hero_souls += reward.y
	if reward.z > 0:
		var recruits := choices if choices != null else combat.run_passives
		if recruits != null:
			recruits.enqueue_event_contract(combat, reward.z, _loot_rng)


func cancel() -> void:
	if state == State.ACTIVE:
		_close(State.CANCELLED)


func _close(result: State) -> void:
	state = result
	remaining_rest = rest_interval
	notice_remaining = 4.0
	warning_positions.clear()
	_warning_ids.clear()
	_portal_queue.clear()
	_portal_live.clear()
	if is_instance_valid(altar):
		altar.health.damage_enabled = false
		combat.remove_event_target(altar)
		altar.queue_free()
		altar = null
	if is_instance_valid(goblin):
		goblin.health.damage_enabled = false
		combat.remove_event_target(goblin)
		goblin.queue_free()
		goblin = null
	queue_redraw()


func _draw() -> void:
	if state != State.ACTIVE:
		return
	var color: Color = COLORS[event_id]
	var marker := goblin.global_position if is_instance_valid(goblin) else center
	if event_id == TREASURE:
		GroundArea.draw_fill(self, center, EVENTS[TREASURE].radius, Color(color, 0.12))
		GroundArea.draw_ring(self, center, EVENTS[TREASURE].radius, Color(color, 0.75), 1.5)
	if event_id == GOBLIN:
		var exit := goblin.route[-1]
		var axis := Vector2(0, 16) if goblin_exit_side() < 2 else Vector2(16, 0)
		draw_line(exit - axis, exit + axis, Color(color, 0.9), 2.0, true)
		for index in range(goblin.leg, mini(2, goblin.route.size())):
			draw_arc(goblin.route[index], 10.0, 0.0, TAU, 20, Color(color, 0.45), 1.5, true)
	elif event_id == PORTAL:
		draw_arc(center, 24.0 + sin(elapsed * TAU) * 2.0, 0.0, TAU, 36, color, 2.0, true)
	var body := Rect2(marker - Vector2(17, 13), Vector2(34, 26))
	draw_rect(body, Color("#302421"))
	draw_rect(body, color, false, 2.0)
	var symbol := ThemeDB.fallback_font
	var glyph := "!" if event_id == ALTAR else "+"
	if event_id == GOBLIN:
		glyph = "›" if goblin.horizontal > 0 else "‹"
	elif event_id == PORTAL:
		glyph = "○"
	draw_string(symbol, marker + Vector2(-5, 5), glyph, HORIZONTAL_ALIGNMENT_LEFT, 0, 18, color)
	var target := objective_target() as AltarTarget
	if target != null:
		draw_rect(Rect2(marker + Vector2(-18, -22), Vector2(36, 4)), Color("#301a17"))
		draw_rect(Rect2(marker + Vector2(-18, -22), Vector2(36 * target.health.current / target.health.maximum, 4)), color)
	for point in warning_positions:
		var flash := 0.5 + 0.5 * cos(elapsed * TAU * 2.0)
		draw_circle(point, 15.0, Color(color, 0.15 + 0.15 * flash))
		draw_arc(point, 15.0, 0.0, TAU, 24, Color(color, 0.7 + 0.3 * flash), 2.0, true)
