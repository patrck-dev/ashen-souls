extends RefCounted


static func cycle(buttons: Array[BaseButton]) -> void:
	var available: Array[BaseButton] = []
	for button in buttons:
		if button.is_visible_in_tree() and not button.disabled:
			available.append(button)
	for index in available.size():
		var button := available[index]
		var previous := button.get_path_to(available[index - 1])
		var next := button.get_path_to(available[(index + 1) % available.size()])
		button.focus_previous = previous
		button.focus_next = next
		button.focus_neighbor_top = previous
		button.focus_neighbor_bottom = next
		button.focus_neighbor_left = previous
		button.focus_neighbor_right = next
