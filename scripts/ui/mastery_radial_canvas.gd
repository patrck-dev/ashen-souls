extends "res://scripts/ui/mastery_atlas_canvas.gd"

const ROOT_RADIUS: float = 420.0
const STEP: float = 104.0

func build_layout() -> void:
	centers.clear()
	edges.clear()
	groups.clear()
	_chain_roots.clear()
	_row_origins.clear()
	var count: int = 0
	var longest: int = 1
	for sector in SECTORS.size():
		count += SECTORS[sector].size()
		for first: StringName in SECTORS[sector]:
			longest = maxi(longest, stages(first).size())
	var outer: float = ROOT_RADIUS + STEP * float(longest - 1) + 100.0
	atlas_size = Vector2.ONE * outer * 2.0
	board.size = atlas_size
	var center: Vector2 = atlas_size * 0.5
	var spoke: int = 0
	for sector in SECTORS.size():
		for first: StringName in SECTORS[sector]:
			var angle: float = -PI * 0.5 + TAU * float(spoke) / float(count)
			var direction: Vector2 = Vector2.from_angle(angle)
			var chain: Array[StringName] = stages(first)
			for index in chain.size():
				var id: StringName = chain[index]
				centers[id] = center + direction * (ROOT_RADIUS + STEP * float(index))
				groups[id] = sector
				_chain_roots[id] = first
				if index > 0:
					edges.append([chain[index - 1], id])
			spoke += 1


func _make_node(id: StringName) -> void:
	super(id)
	var button: Button = buttons[id]
	button.text = ""
	button.icon = icon_for(id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 38)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var price: Label = ranks[id]
	price.get_parent().hide()


func refresh() -> void:
	super()
	for id: StringName in buttons:
		var button: Button = buttons[id]
		var state: int = purchase_state(id)
		button.modulate = Color(0.65, 0.65, 0.65) if state == Purchase.LOCKED else Color.WHITE
		var caption: String = tr("P092_" + id.to_upper())
		if state != Purchase.LOCKED:
			caption += "\n" + tr("P092_" + id.to_upper() + "_EFFECT")
		button.tooltip_text = caption


func _draw_links() -> void:
	var center: Vector2 = atlas_size * 0.5
	board.draw_circle(center, 58.0, Color(0.12, 0.09, 0.06, 0.9), true, -1.0, true)
	board.draw_arc(center, 58.0, 0, TAU, 64, Look.GOLD, 2.0, true)
	board.draw_texture_rect(Look.sigil(), Rect2(center - Vector2.ONE * 48, Vector2.ONE * 96), false)
	for id: StringName in centers:
		if _chain_roots[id] != id:
			continue
		var point: Vector2 = centers[id]
		var direction: Vector2 = center.direction_to(point)
		board.draw_line(center + direction * 60.0, point - direction * RADIUS, Color(Look.BRONZE, 0.42), 2.0, true)
	for edge in edges:
		var segment: PackedVector2Array = endpoints(edge)
		var active: bool = purchase_state(edge[0]) == Purchase.COMPLETE
		board.draw_line(segment[0], segment[1], Look.GOLD if active else Color(Look.BRONZE, 0.45), 3.0 if active else 2.0, true)
	if centers.has(focus_id):
		board.draw_arc(centers[focus_id], RADIUS + 5, 0, TAU, 40, Look.GOLD, 2.0, true)


func reset_view() -> void:
	_stop_zoom()
	zoom = 1.0
	_target_zoom = zoom
	pan = Vector2.ZERO
	_place_board()
