extends Node2D

@onready var arena: AshenArena = get_parent()
@onready var floor_polygon: Polygon2D = $Floor


func _ready() -> void:
	arena.framing_changed.connect(queue_redraw)


func _draw() -> void:
	var view := global_transform.affine_inverse() * arena.get_visible_world_rect()
	var tile := global_transform.affine_inverse() * arena.world_bounds
	draw_rect(view.grow(2.0), floor_polygon.color)
	var first := ((view.position - tile.position) / tile.size).floor()
	var last := ((view.end - tile.position) / tile.size).floor()
	for y in range(int(first.y), int(last.y) + 1):
		for x in range(int(first.x), int(last.x) + 1):
			if x == 0 and y == 0:
				continue
			# O reflexo conserva as junções dos polígonos nas bordas do terreno original.
			var flip := Vector2(1 - 2 * posmod(x, 2), 1 - 2 * posmod(y, 2))
			var center := tile.get_center()
			draw_set_transform(center + Vector2(x, y) * tile.size - center * flip, 0.0, flip)
			for child: Node in get_children():
				var patch := child as Polygon2D
				if patch != null and patch != floor_polygon:
					draw_colored_polygon(patch.polygon, patch.color)
