extends Control

signal selected(id: StringName)

# ROOT is retained only as a navigation-state sentinel, never a visual node.
const ROOT := &"sanctuary"
const SECTORS := [
	[&"capacity_1", &"offer_1"],
	[&"tower_hp", &"tower_atk", &"tower_atk_spd"],
	[&"heroes_hp", &"heroes_atk", &"heroes_move", &"heroes_reach", &"heroes_projectile_speed",
		&"combat_mastery", &"arcane_knowledge", &"soul_wisdom"],
	[&"drag_1"],
	[&"soul_attunement", &"spell_power", &"blessed_recovery", &"expanded_magic"],
	[&"relic_slot_2"],
]
const RADIUS := 27.0
const PAGE_SIZE := Vector2(840, 480)
const PAGE_STRIDE := 1000.0
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const ASH_ICON := preload("res://data/ui/ashes_cinematic.tres")
enum Purchase { AVAILABLE, NO_FUNDS, LOCKED, COMPLETE }
const PURCHASE_STATES := [Purchase.AVAILABLE, Purchase.NO_FUNDS, Purchase.LOCKED, Purchase.COMPLETE]
const PURCHASE_MARKS := ["+", "–", "×", "✓"]
const PURCHASE_LABELS := [&"SANCTUARY_AVAILABLE", &"P094_NO_FUNDS", &"P04_LOCKED", &"CINEMATIC_MASTERY_COMPLETE"]
var profile: SoulContractProfile
var centers := {}
var edges: Array[Array] = []
var groups := {}
var buttons := {}
var ranks := {}
var board := Control.new()
var filter := 0
var focus_id := ROOT
var zoom := 1.0
var pan := Vector2.ZERO
var _origin := Vector2.ZERO
var _drag_start := Vector2.ZERO
var _held := false
var _dragging := false
var _hover_id: StringName
var _purchase_states: Dictionary[StringName, int] = {}
var _chain_roots: Dictionary[StringName, StringName] = {}
var _row_origins := {}
var _row_controls := {}
var _transition: Tween
var _pulse: Tween
var _pulse_amount := 0.0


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
			var page_x := sector * PAGE_STRIDE
			var row_y := (float(index) + 0.5) * PAGE_SIZE.y / chains.size() - 12.0
			var column_x := 0.0
			if sector == 2:
				column_x = float(index % 2) * PAGE_SIZE.x * 0.5
				row_y = (floorf(float(index) / 2.0) + 0.5) * PAGE_SIZE.y / 4.0 - 12.0
				# Integer division is intentional: two independent upgrades per row.
			_row_origins[first] = Vector2(page_x + column_x, row_y)
			for stage_index in chain.size():
				var id: StringName = chain[stage_index]
				var node_x := 350.0 + column_x if sector == 2 else 390.0
				if sector == 0:
					node_x = 278.0 + stage_index * 75.0
				elif chain.size() > 1:
					node_x += stage_index * minf(145.0, 380.0 / (chain.size() - 1))
				centers[id] = Vector2(page_x + node_x, row_y)
				groups[id] = sector
				_chain_roots[id] = first
				if stage_index > 0:
					edges.append([chain[stage_index - 1], id])


func endpoints(edge: Array) -> PackedVector2Array:
	var a: Vector2 = centers[edge[0]]
	var b: Vector2 = centers[edge[1]]
	var direction := a.direction_to(b)
	return PackedVector2Array([a + direction * RADIUS, b - direction * RADIUS])


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	add_child(board)
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_links)
	build_layout()
	filter = clampi(filter, 0, SECTORS.size() - 1)
	if groups.get(focus_id, -1) != filter:
		focus_id = first_focus(filter)
	for first: StringName in _row_origins:
		_make_row(first)
	for id: StringName in centers:
		_make_node(id)
	mouse_exited.connect(func() -> void: _update_hover(&""))
	resized.connect(_place_board)
	refresh()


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
	title.add_theme_font_size_override("font_size", 18)
	title.text = _chain_title(first)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.position = Vector2(18, -31)
	title.size = Vector2(232 if sector == 0 else 285, 64)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	if sector != 2 and chain.size() > 1:
		var art := TextureRect.new()
		art.texture = icon_for(first)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position = Vector2(12, -24)
		art.size = Vector2(48, 48)
		art.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(art)
		title.position.x = 72
		title.size.x = 160 if sector == 0 else 280
	row.add_child(title)


func _chain_title(first: StringName) -> String:
	var caption := tr("P092_" + first.to_upper())
	if stages(first).size() > 1:
		for suffix: String in [" I", " 1", " 2"]:
			if caption.ends_with(suffix):
				return caption.left(caption.length() - suffix.length())
	return caption


func _make_node(id: StringName) -> void:
	var button := Button.new()
	button.position = centers[id] - Vector2.ONE * RADIUS
	button.size = Vector2.ONE * RADIUS * 2.0
	button.mouse_filter = MOUSE_FILTER_IGNORE
	button.flat = true
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(_select.bind(id))
	button.focus_entered.connect(_ensure_in_view.bind(id))
	button.focus_exited.connect(board.queue_redraw)
	board.add_child(button)
	buttons[id] = button
	var first: StringName = _chain_roots[id]
	var chain := stages(first)
	if chain.size() > 1:
		var rank_index := chain.find(id) + (1 if first == &"relic_slot_2" else 0)
		button.text = ROMAN[rank_index]
	else:
		button.icon = icon_for(id)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 32)
		if button.icon == null:
			button.text = "I"
	var price := HBoxContainer.new()
	price.position = Vector2(-10, RADIUS * 2.0 + 4.0)
	price.size = Vector2(RADIUS * 2.0 + 20.0, 23)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.add_theme_constant_override("separation", 3)
	price.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(price)
	var ash := TextureRect.new()
	ash.texture = ASH_ICON
	ash.custom_minimum_size = Vector2(16, 16)
	ash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ash.mouse_filter = MOUSE_FILTER_IGNORE
	price.add_child(ash)
	var rank := Label.new()
	rank.add_theme_font_size_override("font_size", 15)
	rank.mouse_filter = MOUSE_FILTER_IGNORE
	price.add_child(rank)
	ranks[id] = rank


func icon_for(id: StringName) -> Texture2D:
	var node := profile.mastery.find(id)
	if node != null and node.icon != null:
		return node.icon
	var first: StringName = _chain_roots.get(id, id)
	node = profile.mastery.find(first)
	if node != null and node.icon != null:
		return node.icon
	# Preserve the previous catalog's fallback for new global upgrades.
	var icons := [&"capacity_1", &"tower_hp", &"heroes_atk", &"drag_1", &"heroes_projectile_speed", &"offer_8"]
	node = profile.mastery.find(icons[clampi(int(groups.get(id, filter)), 0, icons.size() - 1)])
	return node.icon if node != null else null


func stages(first: StringName) -> Array[StringName]:
	var result: Array[StringName] = [first]
	for id: StringName in MasteryProgress.GlobalTree.NODES:
		if MasteryProgress.GlobalTree.NODES[id][1] == result.back():
			result.append(id)
	return result


func chain_for(id: StringName) -> Array[StringName]:
	return stages(_chain_roots.get(id, id))


func region_progress(index: int) -> Vector2i:
	var progress := Vector2i.ZERO
	for first: StringName in SECTORS[index]:
		for id in stages(first):
			progress.y += 1
			progress.x += int(profile.mastery.global_tree.owns(id))
	return progress


func first_focus(index: int) -> StringName:
	for first: StringName in SECTORS[index]:
		for id in stages(first):
			if not profile.mastery.global_tree.owns(id):
				return id
	return SECTORS[index][0]


static func state_caption(state: int) -> String:
	return "%s  %s" % [PURCHASE_MARKS[state], TranslationServer.translate(PURCHASE_LABELS[state])]


func purchase_state(id: StringName) -> int:
	return _purchase_states.get(id, Purchase.LOCKED)


func refresh() -> void:
	if not is_node_ready():
		return
	for first: StringName in _row_controls:
		_row_controls[first].visible = groups[first] == filter
	for id: StringName in buttons:
		var button: Button = buttons[id]
		button.visible = groups[id] == filter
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
		button.modulate = Color(0.69, 0.66, 0.63) if state == Purchase.LOCKED else Color.WHITE
		button.tooltip_text = "%s · %s" % [tr("P092_" + id.to_upper()), state_caption(state)]
		button.accessibility_name = button.tooltip_text
	board.queue_redraw()
	_place_board()


func set_region(index: int) -> void:
	if index == filter:
		return
	filter = clampi(index, 0, SECTORS.size() - 1)
	_held = false
	_dragging = false
	_hover_id = &""
	reset_view()
	_select(first_focus(filter))
	if _transition != null and _transition.is_valid():
		_transition.kill()
	board.modulate.a = 0.0
	_transition = create_tween()
	_transition.tween_property(board, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)


func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_place_board()


func _page_center() -> Vector2:
	return Vector2(filter * PAGE_STRIDE, 0.0) + PAGE_SIZE * 0.5


func _place_board() -> void:
	var fit := minf(size.x / PAGE_SIZE.x, size.y / PAGE_SIZE.y)
	board.scale = Vector2.ONE * maxf(0.01, fit * zoom)
	board.position = size * 0.5 + pan - _page_center() * board.scale


func _draw_links() -> void:
	var accent := get_theme_color(&"font_color", &"AccentText")
	var parchment := get_theme_color(&"font_color", &"Value")
	var branch := get_theme_color(&"mastery_link", &"Control")
	var seal := get_theme_color(&"mastery_seal", &"Control")
	for edge in edges:
		if groups[edge[1]] != filter:
			continue
		var segment := endpoints(edge)
		var completed := purchase_state(edge[0]) == Purchase.COMPLETE
		var tint := accent if completed else Color(branch, 0.4)
		board.draw_line(segment[0], segment[1], tint, 2.0, true)
	for id: StringName in buttons:
		if not buttons[id].visible:
			continue
		var point: Vector2 = centers[id]
		var state := purchase_state(id)
		var tint := Color(branch, 0.55) if state == Purchase.LOCKED else branch
		var active: bool = id == focus_id or id == _hover_id or buttons[id].has_focus()
		if id == focus_id or state == Purchase.COMPLETE:
			tint = accent
		elif active:
			tint = parchment
		if active:
			board.draw_circle(point, RADIUS + 7.0 + (4.0 * _pulse_amount if id == focus_id else 0.0),
				Color(accent, 0.13), true, -1.0, true)
		var shape := PackedVector2Array()
		for i in 8:
			shape.append(point + Vector2.from_angle(PI / 8.0 + TAU * i / 8.0) * RADIUS)
		board.draw_colored_polygon(shape, seal)
		shape.append(shape[0])
		board.draw_polyline(shape, tint, 3.0 if active else 2.0, true)
		if state == Purchase.COMPLETE:
			board.draw_arc(point, RADIUS + 3.0, 0.0, TAU, 32, Color(accent, 0.5), 1.5, true)


func _update_hover(id: StringName) -> void:
	if id != _hover_id:
		_hover_id = id
		mouse_default_cursor_shape = Control.CURSOR_ARROW if id.is_empty() else Control.CURSOR_POINTING_HAND
		board.queue_redraw()


func _ensure_in_view(id: StringName) -> void:
	var location: Vector2 = board.position + centers[id] * board.scale
	var margin := (RADIUS + 28.0) * board.scale.x
	var safe := Rect2(Vector2.ONE * margin, (size - Vector2.ONE * margin * 2.0).max(Vector2.ZERO))
	if not safe.has_point(location):
		pan += location.clamp(safe.position, safe.end) - location
		_place_board()
	board.queue_redraw()


func _set_pulse(value: float) -> void:
	_pulse_amount = value
	board.queue_redraw()


func _select(id: StringName) -> void:
	if groups.get(id, -1) != filter:
		return
	focus_id = id
	refresh()
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_pulse = create_tween()
	_pulse.tween_method(_set_pulse, 1.0, 0.0, 0.24).set_trans(Tween.TRANS_CUBIC)
	selected.emit(id)


func _node_at(local_point: Vector2) -> StringName:
	var point: Vector2 = (local_point - board.position) / board.scale
	for id: StringName in buttons:
		if not buttons[id].visible:
			continue
		var center: Vector2 = centers[id]
		if point.distance_to(center) <= RADIUS or Rect2(center + Vector2(-36, RADIUS), Vector2(72, 27)).has_point(point):
			return id
	return &""


func _get_tooltip(at_position: Vector2) -> String:
	var id := _node_at(at_position)
	return "" if id.is_empty() else buttons[id].tooltip_text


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
			pan = event.position - size * 0.5 - (anchor - _page_center()) * board.scale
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
