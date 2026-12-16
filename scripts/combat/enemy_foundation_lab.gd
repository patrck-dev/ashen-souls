extends "res://scripts/combat/minimal_enemy_field.gd"

const EnemyGroup := preload("res://scripts/combat/lightweight_enemy_group.gd")
const Enemy := preload("res://scripts/combat/lightweight_enemy.gd")
const TARGET_RADIUS := 12.0

var area_damage := 1.0
var area_radius := 120.0:
	set(value):
		area_radius = value
		if _has_area:
			_markers.queue_redraw()
var area_interval := 1.0:
	set(value):
		area_interval = value
		_area_remaining = value
var automatic_damage := false:
	set(value):
		automatic_damage = value
		_area_remaining = area_interval
var automatic_respawn := false
var ashen_fade_enabled := true:
	set(value):
		ashen_fade_enabled = value
		if _group != null:
			_group.ashen_fade_enabled = value
var crystal_drop_enabled := true:
	set(value):
		crystal_drop_enabled = value
		if _group != null:
			_group.crystal_drop_enabled = value

var _group: EnemyGroup
var _effects: DeathEffects
var _crystals: CrystalCollection
var _reference: Enemy
var _markers: Node2D
var _targets: Array[LightweightEnemyTarget] = []
var _tower_target: LightweightEnemyTarget
var _selected_target: LightweightEnemyTarget
var _placing_target := false
var _targets_invulnerable: bool
var _placing_area := false
var _has_area := false
var _area_center: Vector2
var _area_remaining: float


func setup_crystals(arena: AshenArena, seed_value: int) -> void:
	var source := arena.tower.crystal_collect_point
	var collect_point := source.duplicate(0) as Marker2D
	add_child(collect_point)
	collect_point.global_position = source.global_position
	var collection: CrystalCollection = arena.get_node("CrystalCollection")
	_crystals = CrystalCollection.new()
	_crystals.config = collection.config
	_crystals.z_index = collection.z_index
	add_child(_crystals)
	_crystals.start(seed_value, collect_point)


func start(points: PackedVector2Array, population: int, target_hp: int, invulnerable: bool, common_collisions: bool) -> void:
	set_tower_collision(true)
	_targets_invulnerable = invulnerable
	_group = EnemyGroup.new()
	add_child(_group)
	_effects = DeathEffects.new()
	_effects.y_sort_enabled = true
	add_child(_effects)
	_group.death_effects = _effects
	_group.crystals = _crystals
	_group.ashen_fade_enabled = ashen_fade_enabled
	_group.crystal_drop_enabled = crystal_drop_enabled
	_markers = Node2D.new()
	_markers.z_index = 1
	_markers.draw.connect(_draw_targets)
	add_child(_markers)
	_group.target_defeated.connect(func(_target: LightweightEnemyTarget) -> void: _markers.queue_redraw())
	_group.common_collisions = common_collisions
	_group.prepare_population(points, population)
	_group.replenish()
	var reference_point := tower_footprint.get_center() + Vector2(-120, 0)
	_reference = CombatTarget.closest(_group.live_targets(), reference_point, reference_point, INF) as Enemy
	_tower_target = LightweightEnemyTarget.new(tower_footprint.get_center(), 0.0, target_hp, invulnerable)
	_group.set_tower(tower_footprint, _tower_target)


func enemy_group() -> EnemyGroup:
	return _group


func advance(delta: float) -> void:
	_effects.advance_enemies(delta)
	_crystals.advance(delta)
	_group.advance(delta)
	if automatic_damage and _has_area:
		_area_remaining -= delta
		if _area_remaining <= 0.000001:
			pulse_area()
			_area_remaining += area_interval
	if automatic_respawn:
		_group.replenish()
		var alive := _group.live_targets()
		if not alive.is_empty() and (not is_instance_valid(_reference) or not _reference.is_targetable()):
			_reference = alive.back()


func prepare_area_placement() -> void:
	_placing_area = true
	_placing_target = false


func pulse_area() -> bool:
	if not _has_area:
		return false
	_group.damage_area(_area_center, area_radius, area_damage)
	return true


func prepare_target_placement() -> void:
	_placing_target = true
	_placing_area = false


func click_field(viewport_point: Vector2, target_hp: int) -> String:
	var point := get_canvas_transform().affine_inverse() * viewport_point
	if _placing_area:
		if not bounds.has_point(point):
			return "Escolha um ponto dentro da arena."
		_area_center = point
		_placing_area = false
		_has_area = true
		_area_remaining = area_interval
		_markers.queue_redraw()
		return "Área posicionada. Use Aplicar dano em área ou ligue os pulsos automáticos."
	if not _placing_target:
		for target: LightweightEnemyTarget in _targets:
			if target.position.distance_squared_to(point) <= TARGET_RADIUS * TARGET_RADIUS:
				_selected_target = target
				_markers.queue_redraw()
				return "Clique no terreno para mover o alvo selecionado."
		if _selected_target == null:
			return ""
	if not bounds.grow(-TARGET_RADIUS).has_point(point) or tower_footprint.grow(TARGET_RADIUS).has_point(point):
		return "Escolha um ponto livre fora da base da torre."
	if _placing_target:
		_selected_target = LightweightEnemyTarget.new(point, TARGET_RADIUS, target_hp, _targets_invulnerable)
		_targets.append(_selected_target)
		_group.register_target(_selected_target)
		_placing_target = false
	else:
		_selected_target.position = point
	_markers.queue_redraw()
	return "Alvo selecionado. Clique no terreno para movê-lo."


func remove_selected_target() -> void:
	_placing_target = false
	if _selected_target == null:
		return
	_group.unregister_target(_selected_target)
	_targets.erase(_selected_target)
	_selected_target = null
	_markers.queue_redraw()


func clear_targets() -> void:
	for target: LightweightEnemyTarget in _targets:
		_group.unregister_target(target)
	_targets.clear()
	_selected_target = null
	_placing_target = false
	_markers.queue_redraw()


func set_targets_invulnerable(enabled: bool) -> void:
	_targets_invulnerable = enabled
	_tower_target.invulnerable = enabled
	for target: LightweightEnemyTarget in _targets:
		target.invulnerable = enabled


func target_hp_text() -> String:
	var target := _selected_target if _selected_target != null else _tower_target
	var label := "Alvo selecionado" if _selected_target != null else "Torre"
	return "%s · HP %d / %d%s" % [label, target.hp, target.max_hp, " · abatido" if target.hp == 0 else ""]


func hit_total() -> int:
	return _group.hits_caused + _group.hits_received


func death_total() -> int:
	return _group.deaths


func active_fades() -> int:
	return _effects.active_enemy_fades()


func active_crystals() -> int:
	return _crystals.active_count()


func _draw_targets() -> void:
	if _has_area:
		GroundArea.draw_fill(_markers, _area_center, area_radius, Color(0.93, 0.61, 0.21, 0.10))
		GroundArea.draw_ring(_markers, _area_center, area_radius, Color("ed9d3f"), 2.0)
	for target: LightweightEnemyTarget in _targets:
		var color := Color("a5eee4") if target == _selected_target else Color("65bbae")
		if target.hp == 0:
			color = Color("da8880") if target == _selected_target else Color("915a57")
		_markers.draw_circle(target.position, TARGET_RADIUS, Color("173938"))
		_markers.draw_arc(target.position, TARGET_RADIUS, 0.0, TAU, 24, color, 2.0, true)


func count() -> int:
	return _group.count()


func reference_hp() -> float:
	return _reference.current_hp() if is_instance_valid(_reference) else 0.0


func max_hp() -> int:
	return _group.profile.max_hp


func hit_reference(amount: float) -> void:
	if is_instance_valid(_reference):
		_group.damage_enemy(_reference, amount)


func hit_all(amount: float) -> void:
	_group.damage_all(amount)


