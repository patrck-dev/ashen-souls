extends CanvasLayer

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const MAP_ORIGIN := Vector2(26, 115)
const MAP_SIZE := Vector2(334, 170)
const CAMERA_COLOR := Color("#a3aab5")
const COMBAT_COLOR := Color("#89d9bd")
const ENEMY_COLOR := Color("#e39781")
const DETECTION_COLOR := Color(0.96, 0.71, 0.29, 0.65)

@onready var arena: AshenArena = get_parent()
@onready var _enemy_overlay: Node2D = $"../EnemyAIOverlay"
var _panel := Control.new()
var _refresh_left: float


func _ready() -> void:
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_map)
	add_child(_panel)
	arena.framing_changed.connect(_panel.queue_redraw)
	_enemy_overlay.draw.connect(_draw_enemy_targets)
	_set_open("--inspect-arena" in OS.get_cmdline_user_args())
	_set_enemy_overlay("--inspect-enemy-ai" in OS.get_cmdline_user_args())


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_F2 or key.physical_keycode == KEY_F2:
		_set_open(not visible)
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F4 or key.physical_keycode == KEY_F4:
		_set_enemy_overlay(not _enemy_overlay.visible)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	visible = open
	set_process(open or _enemy_overlay.visible)
	_panel.queue_redraw()


func _set_enemy_overlay(open: bool) -> void:
	_enemy_overlay.visible = open
	set_process(open or visible)
	_enemy_overlay.queue_redraw()


func _process(delta: float) -> void:
	if _enemy_overlay.visible:
		_enemy_overlay.queue_redraw()
	if not visible:
		return
	_refresh_left -= delta / Engine.time_scale
	if _refresh_left <= 0.0:
		_refresh_left = 0.2
		_panel.queue_redraw()


func _draw_enemy_targets() -> void:
	var tower: CombatTower = arena.tower if is_instance_valid(arena.tower) else null
	for enemy: CombatTarget in arena.combat.enemy_targets():
		var detection: float
		var target_point := Vector2.INF
		var targeting_hero := false
		if enemy is LightweightEnemy:
			if not enemy.is_targetable():
				continue
			detection = arena.combat.lightweight_enemies.profile.detection_radius
			var target: LightweightEnemyTarget = enemy.pursuit_target
			targeting_hero = target != null and target.active
			if targeting_hero:
				target_point = target.position
			elif tower != null and tower.health.is_alive():
				target_point = tower.global_position
		elif enemy is CombatBoss:
			if not enemy.health.is_alive():
				continue
			detection = enemy.detection_radius
			var target: Node2D = enemy.get_target(tower)
			if target != null:
				target_point = target.global_position
				targeting_hero = target is CombatHero
		var origin := _enemy_overlay.to_local(enemy.global_position)
		if detection > 0.0:
			_enemy_overlay.draw_arc(origin, detection, 0.0, TAU, 48,
				DETECTION_COLOR, 1.0, true)
		if target_point.is_finite():
			var endpoint := _enemy_overlay.to_local(target_point)
			var color := COMBAT_COLOR if targeting_hero else ENEMY_COLOR
			_enemy_overlay.draw_line(origin, endpoint, color, 1.0, true)
			_enemy_overlay.draw_circle(endpoint, 3.0, color)


func _draw_map() -> void:
	if not visible:
		return
	var camera_rect := arena.get_visible_world_rect()
	var sprite_rect := LightweightEnemy.SPAWN_SPRITE_RECT
	var zones := arena.get_enemy_spawn_zones(sprite_rect)
	var extent := camera_rect.merge(arena.combat_bounds)
	for zone in zones:
		if zone.has_area():
			extent = extent.merge(zone)
	var enemies := arena.combat.enemy_targets()
	for enemy in enemies:
		extent = extent.expand(enemy.approach_origin)
	var scale_factor := minf(MAP_SIZE.x / extent.size.x, MAP_SIZE.y / extent.size.y)
	var map := Transform2D(0.0, Vector2.ONE * scale_factor, 0.0,
		MAP_ORIGIN - extent.position * scale_factor)
	_panel.draw_rect(Rect2(16, 62, 505, 390), Color("#101216"))
	_panel.draw_rect(map * extent, Color("#343941"))
	for zone in zones:
		if zone.has_area():
			_panel.draw_rect(map * zone, ENEMY_COLOR)
	_panel.draw_rect(map * camera_rect, CAMERA_COLOR, false)
	_panel.draw_rect(map * arena.combat_bounds, COMBAT_COLOR, false)

	var client := Vector2(get_window().size)
	var logical := arena.get_viewport_rect().size
	var factor := get_window().get_final_transform().get_scale().x
	_draw_text(81, "Janela %s · Viewport %s · %.3f:1" % [Vector2i(client), Vector2i(logical),
		client.aspect()])
	_draw_text(100, "Escala %.3f× · Zoom %.3f× · F2 oculta" % [factor, arena.camera.zoom.x])
	_draw_text(303, "Câmera %s" % camera_rect, CAMERA_COLOR)
	_draw_text(321, "Combate %s" % arena.combat_bounds, COMBAT_COLOR)
	_draw_text(339, "Spawn → entrada · Distância direta · Tempo atual/previsto", ENEMY_COLOR)
	var row := 358
	for index in range(enemies.size() - 1, maxi(-1, enemies.size() - 6), -1):
		var enemy = enemies[index]
		var approaching: bool = enemy.approaching if enemy is LightweightEnemy else enemy.state == CombatBoss.State.APPROACH
		_panel.draw_line(map * enemy.approach_origin, map * enemy.approach_entry, ENEMY_COLOR)
		_panel.draw_circle(map * enemy.global_position, 2.5, ENEMY_COLOR if approaching else COMBAT_COLOR)
		_draw_text(row, "#%d %s · %s → %s · %.0f px · %.2f/%.2f s" % [
			enemy.spawn_id, "Aproximação" if approaching else "Combate",
			Vector2i(enemy.approach_origin), Vector2i(enemy.approach_entry),
			enemy.approach_origin.distance_to(enemy.approach_entry),
			enemy.approach_elapsed, enemy.approach_duration])
		row += 18


func _draw_text(y: float, caption: String, color: Color = CAMERA_COLOR) -> void:
	_panel.draw_string(ThemeDB.fallback_font, Vector2(26, y), caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
