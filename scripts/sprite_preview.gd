extends Node2D

const GRID_COLOR: Color = Color("#354153")

@onready var characters: Node2D = $Characters


func _ready() -> void:
	if "--studio-validate" in OS.get_cmdline_user_args():
		_validate_preview()


func _draw() -> void:
	draw_line(Vector2(24, 40), Vector2(616, 40), GRID_COLOR)
	draw_line(Vector2(338, 49), Vector2(338, 329), GRID_COLOR)
	draw_line(Vector2(24, 132), Vector2(332, 132), GRID_COLOR)
	draw_line(Vector2(24, 236), Vector2(332, 236), GRID_COLOR)
	draw_line(Vector2(24, 313), Vector2(332, 313), GRID_COLOR)
	draw_line(Vector2(352, 263), Vector2(616, 263), GRID_COLOR)


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("move_left") or event.is_action_pressed("move_right")):
		return

	_set_orientation(event.is_action_pressed("move_left"))
	get_viewport().set_input_as_handled()


func _set_orientation(face_left: bool) -> void:
	for child: Node in characters.get_children():
		var sprite: Sprite2D = child as Sprite2D
		sprite.flip_h = face_left


func _validate_preview() -> void:
	var expected_counts: Dictionary[Node2D, int] = {
		characters: 7,
		$Towers: 2,
		$Crystals: 4,
	}
	for group: Node2D in expected_counts:
		if group.get_child_count() != expected_counts[group]:
			push_error("Grupo incompleto na prévia: %s" % group.name)
			return
		for child: Node in group.get_children():
			var sprite: Sprite2D = child as Sprite2D
			if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
				push_error("Sprite indisponível na prévia: %s" % child.name)
				return
	print("GODOT_SMOKE_OK")
