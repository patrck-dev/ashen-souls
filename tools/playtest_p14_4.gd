extends "res://tools/playtest_p04.gd"

func _open_slice() -> void:
	super()
	if not is_instance_valid(_screen):
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	_open_lab()
	for child in root.get_children():
		if child is HeroLab:
			var lab := child as HeroLab
			lab._tabs.current_tab = lab._performance_tab
			for option: OptionButton in lab._tabs.get_tab_control(lab._performance_tab).find_children("*", "OptionButton", true, false):
				if option.item_count == 3 and option.get_item_text(0) == "Minimal Enemy Benchmark":
					option.select(2)
					option.item_selected.emit(2)
					print("P144_MANUAL_READY")
					return
