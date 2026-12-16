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
var filter := -1
var focus_id := ROOT
var zoom := 1.0
var pan := Vector2.ZERO
var _origin := Vector2.ZERO
var _drag_start := Vector2.ZERO
var _held := false
var _dragging := false
var _bounds := Rect2()
var _hover_id: StringName
var _purchase_states: Dictionary[StringName, int] = {}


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
		var icon := icon_for(id)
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
		button.focus_entered.connect(_ensure_in_view.bind(id))
	mouse_exited.connect(func() -> void: _update_hover(&""))
	resized.connect(_place_board)
	refresh()


func icon_for(id: StringName) -> Texture2D:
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


static func state_caption(state: int) -> String:
	return "%s  %s" % [PURCHASE_MARKS[state], TranslationServer.translate(PURCHASE_LABELS[state])]


func purchase_state(id: StringName) -> int:
	return _purchase_states.get(id, Purchase.LOCKED)


func refresh() -> void:
	if not is_node_ready():
		return
	for id: StringName in buttons:
		var button: Button = buttons[id]
		button.visible = id == ROOT or filter == -1 or groups.get(id, -1) == filter
		if id == ROOT or id.begins_with("region_"):
			button.text = tr("P094_ROOT" if id == ROOT else "P094_" + id.to_upper())
			button.text = "" if button.icon else button.text
			button.tooltip_text = tr("P094_ROOT" if id == ROOT else "P094_" + id.to_upper())
			button.accessibility_name = button.tooltip_text
			continue
		var chain := stages(id)
		var count := 0
		var next: StringName
		for stage in chain:
			if profile.mastery.global_tree.owns(stage):
				count += 1
			elif next.is_empty():
				next = stage
		var state := Purchase.COMPLETE
		if not next.is_empty():
			if not profile.mastery.global_tree.available(next):
				state = Purchase.LOCKED
			elif profile.ashes < MasteryProgress.GlobalTree.NODES[next][0]:
				state = Purchase.NO_FUNDS
			else:
				state = Purchase.AVAILABLE
		_purchase_states[id] = state
		ranks[id].text = "%s %d/%d" % [PURCHASE_MARKS[state], count, chain.size()]
		button.tooltip_text = "%s · %s" % [tr("P092_" + id.to_upper()), state_caption(state)]
		button.accessibility_name = button.tooltip_text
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


func _draw_links() -> void:
	var accent := get_theme_color(&"font_color", &"AccentText")
	var parchment := get_theme_color(&"font_color", &"Value")
	var branch := get_theme_color(&"mastery_link", &"Control")
	var seal := get_theme_color(&"mastery_seal", &"Control")
	var sector: int = groups.get(focus_id, -1)
	for edge in edges:
		if not buttons[edge[1]].visible:
			continue
		var segment := endpoints(edge)
		var on_path: bool = edge[1] == focus_id or (sector >= 0 and edge[0] == ROOT and edge[1] == region_id(sector))
		board.draw_line(segment[0], segment[1], accent if on_path else branch, 2.0, true)
	for id: StringName in buttons:
		if not buttons[id].visible:
			continue
		var tint := branch
		if id == focus_id or purchase_state(id) == Purchase.COMPLETE:
			tint = accent
		elif id == _hover_id or id == ROOT:
			tint = parchment
		board.draw_circle(centers[id], RADIUS - 1.0, tint, true, -1.0, true)
		board.draw_circle(centers[id], RADIUS - 3.0, seal, true, -1.0, true)


func _update_hover(id: StringName) -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW if id.is_empty() else Control.CURSOR_POINTING_HAND
	if id != _hover_id:
		_hover_id = id
		board.queue_redraw()


func _ensure_in_view(id: StringName) -> void:
	var location: Vector2 = board.position + centers[id] * board.scale
	var margin := (RADIUS + 8.0) * board.scale.x
	var safe := Rect2(Vector2.ONE * margin, (size - Vector2.ONE * margin * 2.0).max(Vector2.ZERO))
	if not safe.has_point(location):
		pan += location.clamp(safe.position, safe.end) - location
		_place_board()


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
	elif event is InputEventMouseMotion:
		if _held:
			var shift: Vector2 = event.position - _origin
			_dragging = _dragging or shift.length() >= 5.0
			if _dragging:
				pan = _drag_start + shift
				_place_board()
			accept_event()
		_update_hover(_node_at(event.position) if not _held else &"")
