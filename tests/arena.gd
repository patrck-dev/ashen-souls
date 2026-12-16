extends SceneTree

const HERO_SPRITE: Rect2 = Rect2(-32, -62, 64, 66)
const ENEMY_SPRITES: Array[Rect2] = [
	Rect2(-23, -49, 46, 52),
	Rect2(-30, -58, 60, 60),
	Rect2(-24, -56, 48, 58),
	Rect2(-32, -62, 64, 66),
]


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280, 720)
	if change_scene_to_file("res://scenes/arena.tscn") != OK:
		_fail("A cena da arena não carregou.")
		return
	await scene_changed
	var arena: AshenArena = current_scene as AshenArena
	if arena == null:
		_fail("A cena verificada precisa ser a arena.")
		return

	var camera_rect: Rect2 = arena.get_visible_world_rect()
	if (
		not arena.camera.is_current() or arena.camera.zoom != Vector2.ONE
		or not camera_rect.is_equal_approx(Rect2(-320, -180, 1280, 720))
	):
		_fail("A câmera fixa de 1× precisa enquadrar 1280 × 720 px de mundo.")
		return
	if not arena.tower.global_position.is_equal_approx(camera_rect.get_center()):
		_fail("A torre deve estar ancorada no centro da câmera.")
		return
	if not arena.world_bounds.encloses(camera_rect):
		_fail("Os limites do mundo devem conter a câmera.")
		return

	var tower_sprite: Sprite2D = arena.tower.get_node("Sprite2D")
	var tower_animation := arena.tower.get_node(^"AnimationPlayer") as AnimationPlayer
	var idle := tower_animation.get_animation(&"idle")
	if not tower_sprite.texture.resource_path.ends_with("/tower_idle.png") \
			or not tower_animation.is_playing() or idle.track_get_key_count(0) != 7:
		_fail("A torre deve reproduzir os sete quadros de idle.")
		return
	var tower_frame: Rect2 = tower_sprite.get_rect()
	var tower_rect: Rect2 = Rect2(tower_sprite.global_position + tower_frame.position,
		tower_frame.size)
	if not camera_rect.encloses(tower_rect):
		_fail("A textura da torre deve caber inteira na câmera.")
		return
	var frame_size := Vector2i(tower_frame.size)
	var atlas_rect := Rect2i(tower_sprite.frame_coords * frame_size, frame_size)
	var tower_pixels := Rect2(tower_sprite.texture.get_image().get_region(atlas_rect).get_used_rect())
	tower_pixels.position += tower_rect.position
	if not _test_hero_spawns(arena, camera_rect, tower_pixels):
		return
	if not _test_enemy_spawns(arena, camera_rect):
		return
	if not _test_inspection(arena, camera_rect):
		return

	print("GODOT_ARENA_OK")
	quit()


func _test_hero_spawns(arena: AshenArena, camera_rect: Rect2, tower_pixels: Rect2) -> bool:
	var points: PackedVector2Array = arena.get_hero_spawn_points()
	if points.size() < 3:
		return _fail("A arena precisa acomodar três heróis iniciais.")

	var occupied: Array[Rect2] = [tower_pixels]
	for point: Vector2 in points:
		var distance: float = point.distance_to(arena.tower.global_position)
		if distance < arena.hero_spawn_radii.x or distance > arena.hero_spawn_radii.y:
			return _fail("Ponto de herói fora do raio inicial: %s." % point)
		var hero_rect: Rect2 = Rect2(point + HERO_SPRITE.position, HERO_SPRITE.size)
		if not camera_rect.encloses(hero_rect):
			return _fail("Ponto de herói corta a silhueta no limite da câmera: %s." % point)
		for reserved: Rect2 in occupied:
			if hero_rect.intersects(reserved):
				return _fail("Sobreposição em um ponto de herói: %s." % point)
		occupied.append(hero_rect)
	return true


func _test_enemy_spawns(arena: AshenArena, camera_rect: Rect2) -> bool:
	for sprite_rect: Rect2 in ENEMY_SPRITES:
		var zones: Array[Rect2] = arena.get_enemy_spawn_zones(sprite_rect)
		if zones.size() != 4:
			return _fail("O sprite %s precisa de zonas nos quatro lados." % sprite_rect)
		var safe_camera: Rect2 = camera_rect.grow(arena.enemy_spawn_gap)
		for zone: Rect2 in zones:
			# A área varrida por todas as âncoras da zona inclui o retângulo de cada sprite.
			var occupied: Rect2 = Rect2(zone.position + sprite_rect.position,
				zone.size + sprite_rect.size)
			if occupied.intersects(safe_camera) or not arena.world_bounds.encloses(occupied):
				return _fail("A zona %s corta a câmera ou os limites do mundo." % zone)
		var west: Rect2 = zones[0]
		var east: Rect2 = zones[1]
		var north: Rect2 = zones[2]
		var south: Rect2 = zones[3]
		if (
			west.end.x + sprite_rect.end.x > safe_camera.position.x
			or east.position.x + sprite_rect.position.x < safe_camera.end.x
			or north.end.y + sprite_rect.end.y > safe_camera.position.y
			or south.position.y + sprite_rect.position.y < safe_camera.end.y
		):
			return _fail("As zonas precisam cobrir oeste, leste, norte e sul.")
	if not arena.get_enemy_spawn_zones(Rect2(Vector2.ZERO, arena.world_bounds.size * 2)).is_empty():
		return _fail("Um sprite maior que o mundo não cabe em nenhuma zona.")
	return true


func _test_inspection(arena: AshenArena, camera_rect: Rect2) -> bool:
	var inspection: CanvasLayer = arena.get_node("Inspection")
	if inspection.visible:
		return _fail("A arena deve abrir sem o mapa de inspeção.")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F2
	key.pressed = true
	root.push_input(key)
	if not inspection.visible or arena.get_visible_world_rect() != camera_rect:
		return _fail("F2 deve mostrar o mapa sem mover a câmera.")
	root.push_input(key)
	if inspection.visible:
		return _fail("F2 deve ocultar o mapa.")
	return true


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
