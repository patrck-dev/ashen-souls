extends Control

signal selected(id: StringName)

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
const RADIUS := 30.0
const EMBER := Color("#ef9054")
var profile: SoulContractProfile
var centers := {}
var edges: Array[Array] = []
var groups := {}
var buttons := {}
var ranks := {}
var board := Control.new()
var filter := -1
var focus_id := ROOT
var zoom := 1.0
var pan := Vector2.ZERO
var _origin := Vector2.ZERO
var _drag_start := Vector2.ZERO
var _held := false
var _dragging := false
var _bounds := Rect2()


func build_layout() -> void:
	centers = {ROOT: Vector2.ZERO}
	edges.clear()
	for sector in SECTORS.size():
		var angle := -PI / 2 + TAU * sector / SECTORS.size()
		var hub := region_id(sector)
		centers[hub] = Vector2.from_angle(angle) * 133.0
		groups[hub] = sector
		edges.append([ROOT, hub])
		var chains: Array = SECTORS[sector]
		for index in chains.size():
			var spread := 0.72 if chains.size() <= 3 else 0.88
			var offset := (float(index) / maxi(1, chains.size() - 1) - 0.5) * spread if chains.size() > 1 else 0.0
			var id: StringName = chains[index]
			var radius := 530.0 if chains.size() > 5 else 275.0
			centers[id] = Vector2.from_angle(angle + offset) * radius
			groups[id] = sector
			edges.append([hub, id])
	_bounds = Rect2()
	for point: Vector2 in centers.values():
		_bounds = _bounds.expand(point)
	_bounds = _bounds.grow(RADIUS + 15.0)


static func region_id(index: int) -> StringName:
	return StringName("region_%d" % index)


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
	for id: StringName in centers:
		var button := Button.new()
		button.position = centers[id] - Vector2.ONE * RADIUS
		button.size = Vector2.ONE * (RADIUS * 2.0)
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.flat = true
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, empty)
		button.pressed.connect(_select.bind(id))
		board.add_child(button)
		buttons[id] = button
		var icon := _icon(id)
		if icon != null:
			button.icon = icon
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override("icon_max_width", 25)
		if id != ROOT and not id.begins_with("region_"):
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			var rank := Label.new()
			rank.position = Vector2(0, 34)
			rank.size.x = RADIUS * 2.0
			rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rank.add_theme_font_size_override("font_size", 17)
			rank.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(rank)
			ranks[id] = rank
		button.add_theme_font_size_override("font_size", 15)
		button.add_theme_color_override("font_color", Color("#e5d9cc"))
	resized.connect(_place_board)
	refresh()


func _icon(id: StringName) -> Texture2D:
	var node := profile.mastery.find(id)
	if node != null:
		return node.icon
	if id == ROOT:
		return preload("res://assets/runtime/ui/roguelike-rpg-pack/tower.png")
	var icons := ["capacity_1", "tower_hp", "heroes_atk", "drag_1", "heroes_projectile_speed", "offer_8"]
	if id.begins_with("region_"):
		return profile.mastery.find(icons[int(id.get_slice("_", 1))]).icon
	return profile.mastery.find(icons[groups[id]]).icon


func stages(first: StringName) -> Array[StringName]:
	var result: Array[StringName] = [first]
	for id: StringName in MasteryProgress.GlobalTree.NODES:
		if MasteryProgress.GlobalTree.NODES[id][1] == result.back():
			result.append(id)
	return result


func refresh() -> void:
	if not is_node_ready():
		return
	for id: StringName in buttons:
		var button: Button = buttons[id]
		button.visible = id == ROOT or filter == -1 or groups.get(id, -1) == filter
		button.modulate = EMBER if id == focus_id else Color.WHITE
		if id == ROOT or id.begins_with("region_"):
			button.text = tr("P094_ROOT" if id == ROOT else "P094_" + id.to_upper())
			button.text = "" if button.icon else button.text
			button.tooltip_text = tr("P094_ROOT" if id == ROOT else "P094_" + id.to_upper())
			continue
		var chain := stages(id)
		var count := 0
		for stage in chain:
			count += int(profile.mastery.global_tree.owns(stage))
		ranks[id].text = "%d/%d" % [count, chain.size()]
		button.tooltip_text = tr("P092_" + id.to_upper())
	board.queue_redraw()
	_place_board()


func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_place_board()


func _place_board() -> void:
	var fit := minf(size.x / _bounds.size.x, size.y / _bounds.size.y)
	board.scale = Vector2.ONE * maxf(0.01, fit * zoom)
	board.position = size * 0.5 + pan - _bounds.get_center() * board.scale


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), get_theme_color(&"background_color", &"Label"))


func _draw_links() -> void:
	for edge in edges:
		if not buttons[edge[1]].visible:
			continue
		var segment := endpoints(edge)
		board.draw_line(segment[0], segment[1], EMBER if focus_id in edge else Color("#74716e"), 2.0, true)
	for id: StringName in buttons:
		if buttons[id].visible:
			board.draw_circle(centers[id], RADIUS, EMBER if focus_id == id else Color("#74716e"), true, -1.0, true)
			board.draw_circle(centers[id], RADIUS - 2, Color("#202021"), true, -1.0, true)


func _select(id: StringName) -> void:
	focus_id = id
	refresh()
	selected.emit(id)


func _node_at(local_point: Vector2) -> StringName:
	var point: Vector2 = (local_point - board.position) / board.scale
	for id: StringName in buttons:
		if buttons[id].visible and point.distance_to(centers[id]) <= RADIUS:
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
				if not id.is_empty():
					buttons[id].grab_focus()
					_select(id)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = (event.position - board.position) / board.scale
			zoom = clampf(zoom * (1.16 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 0.75, 3.0)
			_place_board()
			pan = event.position - size * 0.5 - (anchor - _bounds.get_center()) * board.scale
			_place_board()
		accept_event()
	elif event is InputEventMouseMotion and _held:
		var shift: Vector2 = event.position - _origin
		_dragging = _dragging or shift.length() >= 5.0
		if _dragging:
			pan = _drag_start + shift
			_place_board()
		accept_event()
