extends "res://scripts/ui/global_mastery_canvas.gd"

const COLUMN_WIDTH: float = 872.0
const GAP: float = 24.0
const ROW_HEIGHT: float = 104.0
const HEADER_HEIGHT: float = 72.0
var atlas_size: Vector2 = Vector2(1752, 1200)
var sector_rects: Dictionary = {}
var _display_font: FontFile
var _serif_font: FontFile


func _ready() -> void:
	# Local font copies keep the pixel-art renderer and original Mastery untouched.
	_display_font = Look.DISPLAY.duplicate() as FontFile
	_serif_font = Look.SERIF.duplicate() as FontFile
	for font: FontFile in [_display_font, _serif_font]:
		font.multichannel_signed_distance_field = true
		font.msdf_size = 64
		font.msdf_pixel_range = 8
		font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	super()
	reset_view.call_deferred()


func _make_node(id: StringName) -> void:
	super(id)
	var button: Button = buttons[id]
	button.add_theme_font_override("font", _display_font)
	var price: Label = ranks[id]
	price.add_theme_font_override("font", _serif_font)
	# Keep the actual pixel-art icons crisp independently of text filtering.
	if button.icon != null:
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		price.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func build_layout() -> void:
	centers.clear()
	edges.clear()
	groups.clear()
	_chain_roots.clear()
	_row_origins.clear()
	sector_rects.clear()
	var column_y: Array[float] = [GAP, GAP]
	for sector: int in [2, 0, 1, 4, 3, 5]:
		var column: int = 0 if column_y[0] <= column_y[1] else 1
		var chains: Array = SECTORS[sector]
		var origin: Vector2 = Vector2(GAP + column * (COLUMN_WIDTH + GAP), column_y[column])
		var height: float = HEADER_HEIGHT + float(chains.size()) * ROW_HEIGHT + 20.0
		sector_rects[sector] = Rect2(origin, Vector2(COLUMN_WIDTH, height))
		column_y[column] += height + GAP
		for index in chains.size():
			var first: StringName = chains[index]
			var chain: Array[StringName] = stages(first)
			var row_origin: Vector2 = origin + Vector2(24, HEADER_HEIGHT + 36 + index * ROW_HEIGHT)
			_row_origins[first] = row_origin
			for stage_index in chain.size():
				var id: StringName = chain[stage_index]
				centers[id] = row_origin + Vector2(248 + stage_index * 76, 0)
				groups[id] = sector
				_chain_roots[id] = first
				if stage_index > 0:
					edges.append([chain[stage_index - 1], id])
	atlas_size = Vector2(2 * COLUMN_WIDTH + 3 * GAP, maxf(column_y[0], column_y[1]))
	board.size = atlas_size


func _make_row(first: StringName) -> void:
	var row := Control.new()
	row.position = _row_origins[first]
	row.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_child(row)
	_row_controls[first] = row
	var art := TextureRect.new()
	art.texture = icon_for(first)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(0, -22)
	art.size = Vector2(44, 44)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(art)
	var title := Label.new()
	title.add_theme_font_override("font", _display_font)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Look.PARCHMENT)
	title.text = _chain_title(first)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.position = Vector2(56, -32)
	title.size = Vector2(154, 64)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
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


var _zoom_tween: Tween
var _target_zoom: float = 1.0

func _base_scale() -> float:
	return maxf(0.01, minf(size.x / atlas_size.x, size.y / atlas_size.y))


func _bounded_position(position_value: Vector2, scale_value: float) -> Vector2:
	var extent: Vector2 = atlas_size * scale_value
	var result: Vector2 = position_value
	for axis in range(2):
		if extent[axis] <= size[axis]:
			result[axis] = (size[axis] - extent[axis]) * 0.5
		else:
			result[axis] = clampf(result[axis], size[axis] - extent[axis], 0.0)
	return result


func _place_board() -> void:
	var scale_value: float = _base_scale() * zoom
	board.scale = Vector2.ONE * scale_value
	board.position = _bounded_position(pan, scale_value)
	pan = board.position


func reset_view() -> void:
	_stop_zoom()
	zoom = clampf(0.78 / _base_scale(), 1.0, 3.0)
	_target_zoom = zoom
	pan = Vector2.ZERO
	_place_board()


func _stop_zoom() -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_target_zoom = zoom


func _zoom_step(value: float, anchor: Vector2, cursor: Vector2) -> void:
	zoom = value
	pan = cursor - anchor * (_base_scale() * zoom)
	_place_board()


func _wheel_zoom(cursor: Vector2, direction: float) -> void:
	var anchor: Vector2 = (cursor - board.position) / board.scale
	var next_zoom: float = clampf(_target_zoom * pow(1.08, direction), 1.0, 4.0)
	if is_equal_approx(next_zoom, _target_zoom):
		return
	_stop_zoom()
	_target_zoom = next_zoom
	_zoom_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_method(_zoom_step.bind(anchor, cursor), zoom, next_zoom, 0.16)


func _draw_links() -> void:
	for sector in SECTORS.size():
		var rect: Rect2 = sector_rects[sector]
		var origin: Vector2 = rect.position
		board.draw_rect(rect, Color(0.07, 0.06, 0.05, 0.82))
		board.draw_rect(rect, Color(Look.BRONZE, 0.7), false, 1.5)
		board.draw_string(_display_font, origin + Vector2(24, 36), tr("P094_REGION_%d" % sector), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.GOLD)
		var progress: Vector2i = region_progress(sector)
		board.draw_string(_serif_font, origin + Vector2(rect.size.x - 100, 36), "%d/%d" % [progress.x, progress.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Look.PARCHMENT)
		var ratio: float = float(progress.x) / maxf(1.0, float(progress.y))
		board.draw_rect(Rect2(origin + Vector2(24, 52), Vector2(rect.size.x - 48, 3)), Color(Look.BRONZE, 0.35))
		board.draw_rect(Rect2(origin + Vector2(24, 52), Vector2((rect.size.x - 48) * ratio, 3)), Look.GOLD)
		for index in range(1, SECTORS[sector].size()):
			var y: float = origin.y + HEADER_HEIGHT + index * ROW_HEIGHT - 12.0
			board.draw_line(Vector2(origin.x + 24, y), Vector2(rect.end.x - 24, y), Color(Look.BRONZE, 0.22), 1.0)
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
				_stop_zoom()
				_origin = event.position
				_drag_start = pan
				_dragging = false
			elif not _dragging:
				var id := _node_at(event.position)
				if not id.is_empty() and id == _node_at(_origin):
					buttons[id].grab_focus()
					_select(id)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_wheel_zoom(event.position, 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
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

