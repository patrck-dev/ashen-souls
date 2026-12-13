extends SceneTree

const SETTINGS: Dictionary[String, Variant] = {
	"display/window/size/viewport_width": 1280,
	"display/window/size/viewport_height": 720,
	"display/window/stretch/mode": "canvas_items",
	"display/window/stretch/aspect": "expand",
	"display/window/stretch/scale": 1.0,
	"display/window/stretch/scale_mode": "fractional",
	"rendering/renderer/rendering_method": "gl_compatibility",
	"rendering/renderer/rendering_method.mobile": "gl_compatibility",
	"rendering/textures/canvas_textures/default_texture_filter": 1,
	"rendering/2d/snap/snap_2d_transforms_to_pixel": false,
	"rendering/2d/snap/snap_2d_vertices_to_pixel": false,
}


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	for setting: String in SETTINGS:
		if ProjectSettings.property_get_revert(setting) == null or ProjectSettings.get_setting(setting) != SETTINGS[setting]:
			_fail("Configuração do Godot inválida: " + setting)
			return

	if not await _test_preview_orientation():
		_fail("A prévia deve espelhar os personagens com A/← e D/→ e conservar a orientação em repouso.")
		return

	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("Não foi possível carregar a demonstração de movimento.")
		return
	await scene_changed
	var player: Sprite2D = current_scene.get_node("Player") as Sprite2D
	if player == null or player.texture == null or player.texture.get_size() != Vector2(16, 16):
		_fail("O sprite procedural de 16 × 16 não foi criado.")
		return

	var keys: Array[Key] = [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT, KEY_W, KEY_UP, KEY_S, KEY_DOWN]
	var directions: Array[Vector2] = [
		Vector2.LEFT, Vector2.LEFT, Vector2.RIGHT, Vector2.RIGHT,
		Vector2.UP, Vector2.UP, Vector2.DOWN, Vector2.DOWN,
	]
	for index: int in range(keys.size()):
		player.position = Vector2(320, 180)
		_send_key(keys[index], true)
		await physics_frame
		await physics_frame
		_send_key(keys[index], false)
		var movement: Vector2 = player.position - Vector2(320, 180)
		if movement.dot(directions[index]) <= 0 or not is_zero_approx(movement.cross(directions[index])):
			_fail("A tecla %s não moveu o sprite na direção esperada." % OS.get_keycode_string(keys[index]))
			return

	player.position = Vector2(8, 8)
	_send_key(KEY_LEFT, true)
	_send_key(KEY_UP, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_LEFT, false)
	_send_key(KEY_UP, false)
	if player.position != Vector2(8, 8):
		_fail("O sprite ultrapassou o canto superior esquerdo.")
		return

	var lower_right: Vector2 = root.get_visible_rect().size - Vector2(8, 8)
	player.position = lower_right
	_send_key(KEY_RIGHT, true)
	_send_key(KEY_DOWN, true)
	await physics_frame
	await physics_frame
	_send_key(KEY_RIGHT, false)
	_send_key(KEY_DOWN, false)
	if player.position != lower_right:
		_fail("O sprite ultrapassou o canto inferior direito.")
		return
	print("GODOT_MOVEMENT_OK")
	quit()


func _test_preview_orientation() -> bool:
	if change_scene_to_file("res://scenes/sprite_preview.tscn") != OK:
		return false
	await scene_changed

	var characters: Node = current_scene.get_node("Characters")
	var keys: Array[Key] = [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]
	for key: Key in keys:
		var face_left: bool = key == KEY_A or key == KEY_LEFT
		_send_key(key, true)
		_send_key(key, false)
		await process_frame
		for child: Node in characters.get_children():
			var sprite: Sprite2D = child as Sprite2D
			if sprite.flip_h != face_left:
				return false
	return true


func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
