extends "res://scripts/ui/global_mastery_canvas.gd"

const ATLAS_SIZE := Vector2(1280, 1000)
const SECTOR_ORIGINS := [Vector2(16, 16), Vector2(16, 244), Vector2(820, 16), Vector2(820, 742), Vector2(16, 558), Vector2(820, 866)]

func build_layout() -> void:
	centers.clear()
	edges.clear()
	groups.clear()
	_chain_roots.clear()
	_row_origins.clear()
	for sector in SECTORS.size():
		var chains: Array = SECTORS[sector]
		for index in chains.size():
			var first: StringName = chains[index]
			var chain := stages(first)
			var origin: Vector2 = SECTOR_ORIGINS[sector] + Vector2(0, 65 + index * 82)
			_row_origins[first] = origin
			for stage_index in chain.size():
				var id: StringName = chain[stage_index]
				centers[id] = origin + Vector2(220 + stage_index * 68, 0)
				groups[id] = sector
				_chain_roots[id] = first
				if stage_index > 0:
					edges.append([chain[stage_index - 1], id])


func _make_row(first: StringName) -> void:
	var origin: Vector2 = _row_origins[first]
	var sector: int = groups[first]
	var chain := stages(first)
	var row := Control.new()
	row.position = origin
	row.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_child(row)
	_row_controls[first] = row
	var title := Label.new()
	title.theme_type_variation = &"OfferTitle"
	title.add_theme_font_override("font", Look.DISPLAY)
	title.add_theme_font_size_override("font_size", 17 if sector == 2 else 19)
	title.add_theme_color_override("font_color", Look.PARCHMENT)
	title.text = _chain_title(first)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.position = Vector2(18, -31)
	title.size = Vector2(182, 64)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	if false:
		var seal := TextureRect.new()
		seal.texture = Look.node_box(Purchase.AVAILABLE, false).texture
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.position = Vector2(8, -32)
		seal.size = Vector2(64, 64)
		seal.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(seal)
		var art := TextureRect.new()
		art.texture = icon_for(first)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position = Vector2(18, -22)
		art.size = Vector2(44, 44)
		art.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(art)
		title.position.x = 83
		title.size.x = 148 if sector == 0 else 260
	row.add_child(title)


func refresh() -> void:
	if not is_node_ready():
		return
	for first: StringName in _row_controls:
		_row_controls[first].visible = true
	for id: StringName in buttons:
		var button: Button = buttons[id]
		button.visible = true
		var state := Purchase.COMPLETE
		if not profile.mastery.global_tree.owns(id):
			if not profile.mastery.global_tree.available(id):
				state = Purchase.LOCKED
			elif profile.ashes < MasteryProgress.GlobalTree.NODES[id][0]:
				state = Purchase.NO_FUNDS
			else:
				state = Purchase.AVAILABLE
		_purchase_states[id] = state
		var cost: int = MasteryProgress.GlobalTree.NODES[id][0]
		ranks[id].text = "%s %d" % [PURCHASE_MARKS[state], cost]
		_style_node(id)
		button.tooltip_text = "%s · %s" % [tr("P092_" + id.to_upper()), state_caption(state)]
		button.accessibility_name = button.tooltip_text
	board.queue_redraw()
	_place_board()
	board.queue_redraw.call_deferred()


func _local_center(id: StringName) -> Vector2:
	return Vector2(centers[id])


func _place_board() -> void:
	var fit := size.x / ATLAS_SIZE.x
	board.scale = Vector2.ONE * maxf(0.01, fit * zoom)
	board.position = Vector2((size.x - ATLAS_SIZE.x * board.scale.x) * 0.5, 0) + pan


func _draw_links() -> void:
	for sector in SECTORS.size():
		var origin: Vector2 = SECTOR_ORIGINS[sector]
		var width := 444.0 if sector in [2, 3, 5] else 790.0
		var height: float = 52.0 + float(SECTORS[sector].size()) * 82.0
		board.draw_rect(Rect2(origin, Vector2(width, height)), Color(0.07, 0.06, 0.05, 0.88))
		board.draw_rect(Rect2(origin, Vector2(width, height)), Color(Look.BRONZE, 0.7), false, 1.5)
		board.draw_string(Look.DISPLAY, origin + Vector2(18, 29), tr("P094_REGION_%d" % sector), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Look.GOLD)
		var progress := region_progress(sector)
		board.draw_string(Look.SERIF, origin + Vector2(width - 80, 29), "%d/%d" % [progress.x, progress.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.PARCHMENT)
	for edge in edges:
		var segment := endpoints(edge)
		board.draw_line(segment[0], segment[1], Look.GOLD if purchase_state(edge[0]) == Purchase.COMPLETE else Look.BRONZE, 2.0, true)
	if centers.has(focus_id):
		board.draw_arc(centers[focus_id], RADIUS + 4, 0, TAU, 40, Look.GOLD, 2.0, true)


func _select(id: StringName) -> void:
	if not groups.has(id):
		return
	focus_id = id
	refresh()
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_pulse = create_tween()
	_pulse.tween_method(_set_pulse, 1.0, 0.0, 0.24).set_trans(Tween.TRANS_CUBIC)
	selected.emit(id)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_held = event.pressed
			if _held:
				_origin = event.position
				_drag_start = pan
				_dragging = false
			elif not _dragging:
				var id := _node_at(event.position)
				if not id.is_empty() and id == _node_at(_origin):
					buttons[id].grab_focus()
					_select(id)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = (event.position - board.position) / board.scale
			zoom = clampf(zoom * (1.16 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 0.75, 3.0)
			_place_board()
			pan = event.position - Vector2((size.x - ATLAS_SIZE.x * board.scale.x) * 0.5, 0) - anchor * board.scale
			_place_board()
		accept_event()
	elif event is InputEventMouseMotion:
		if _held:
			var shift: Vector2 = event.position - _origin
			_dragging = _dragging or shift.length() >= 5.0
			if _dragging:
				pan = _drag_start + shift
				_place_board()
			accept_event()
		_update_hover(_node_at(event.position) if not _held else &"")

