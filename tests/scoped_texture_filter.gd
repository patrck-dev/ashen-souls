extends SceneTree


func _initialize() -> void:
	_check_filters.call_deferred()


func _check_filters() -> void:
	var scene := preload("res://scenes/arena.tscn").instantiate() as Node2D
	var valid := root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST \
		and scene.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR
	scene.free()
	if not valid:
		push_error("A interface deve usar Nearest e a arena Linear.")
		quit(1)
		return
	print("GODOT_SCOPED_FILTER_OK")
	quit()
