extends Node2D

const SPEED: float = 120.0
const SPRITE_SIZE: Vector2i = Vector2i(16, 16)
const HALF_SIZE: Vector2 = Vector2(8.0, 8.0)

@onready var player: Sprite2D = $Player


func _ready() -> void:
	var image: Image = Image.create_empty(SPRITE_SIZE.x, SPRITE_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("#153449"))
	image.fill_rect(Rect2i(2, 2, 12, 12), Color("#52d6b4"))
	image.fill_rect(Rect2i(5, 4, 6, 3), Color("#ecffe8"))
	image.fill_rect(Rect2i(6, 9, 4, 3), Color("#247f82"))
	player.texture = ImageTexture.create_from_image(image)
	if "--studio-validate" in OS.get_cmdline_user_args():
		print("GODOT_SMOKE_OK")


func _physics_process(delta: float) -> void:
	var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var viewport_size: Vector2 = get_viewport_rect().size
	player.position = (player.position + direction * SPEED * delta).clamp(
		HALF_SIZE, viewport_size - HALF_SIZE
	)
