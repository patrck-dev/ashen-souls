extends PanelContainer

const NODE_SIZE := Vector2(40, 40)
const GRAY := Color("#9999a0")
const GREEN := Color("#6cc28a")
const DRAG_THRESHOLD := 5.0
const PAN_MARGIN := Vector2(28, 28)

@export var min_zoom: float = 0.4
@export var max_zoom: float = 2.0

@onready var center: Button = %Center
@onready var _connections: Control = %Connections
@onready var _board: Control = %Board
@onready var _pan: Control = %Pan
@onready var _tip: PanelContainer = %Tip

var _session: GameSession
var _edges: Array[MasteryCatalog.Connection] = []
var _buttons: Dictionary[StringName, Button] = {}
var _icons: Dictionary[StringName, TextureRect] = {}
var _selected: StringName
const DIM := Color("#9a9288")
const GOLD := Color("#d5b375")
var _zoom := 1.0
var _centered := false
var _held := false
var _dragging := false
var _origin: Vector2
var _board_origin: Vector2
var _pressed_id: StringName
var _hovered: StringName


func _ready() -> void:
	center.pressed.connect(reset_view)
	_pan.resized.connect(_on_pan_resized)
	_connections.draw.connect(_draw_connections)
	visibility_changed.connect(_visibility_changed)


func _visibility_changed() -> void:
	_held = false
	_dragging = false
	if is_instance_valid(_tip):
		_hovered = &""
		_tip.hide()


func bind_session(session: GameSession) -> void:
	_session = session
	_edges = session.mastery.catalog.connections()
	for upgrade in session.mastery.catalog.upgrades:
		var button := Button.new()
		button.name = String(upgrade.id).replace(".", "_")
		button.size = NODE_SIZE
		button.position = Vector2(upgrade.center) - NODE_SIZE * 0.5
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.pressed.connect(_select_and_buy.bind(upgrade.id))
		button.focus_entered.connect(_focus_node.bind(upgrade.id))
		_board.add_child(button)
		_buttons[upgrade.id] = button
		var icon := TextureRect.new()
		icon.texture = upgrade.icon
		icon.texture_filter = TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(8, 8)
		icon.size = Vector2(24, 24)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(icon)
		_icons[upgrade.id] = icon


func _node_at(point: Vector2) -> StringName:
	if _pan.get_global_rect().has_point(point):
		for id in _buttons:
			if _buttons[id].visible and _buttons[id].get_global_rect().has_point(point):
				return id
	return &""


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouse:
		return
	var point: Vector2 = event.position
	if event is InputEventMouseMotion:
		if _held and point.distance_to(_origin) >= DRAG_THRESHOLD:
			_dragging = true
		if _dragging:
			_move_board(_board_origin + point - _origin)
			_board_origin = _board.position - point + _origin
		_hover(point)
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _held:
		_held = false
		var buy := not _dragging and point.distance_to(_origin) < DRAG_THRESHOLD and _pressed_id != &"" and _node_at(point) == _pressed_id
		_dragging = false
		if buy:
			_select_and_buy(_pressed_id)
		_hover(point)
	elif not _pan.get_global_rect().has_point(point):
		return
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_held = true
		_pressed_id = _node_at(point)
		_origin = point
		_board_origin = _board.position
		_hover(point)
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var local := point - _pan.global_position
		var world := (local - _board.position) / _zoom
		var step := 1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
		_zoom = clampf(_zoom * step, min_zoom, max_zoom)
		_board.scale = Vector2.ONE * _zoom
		_move_board(local - world * _zoom)
		if _held:
			_dragging = true
			_board_origin = _board.position - (point - _origin)
		_hover(point)
	else:
		return
	get_viewport().set_input_as_handled()


func _select_and_buy(id: StringName) -> void:
	_selected = id
	if not _session.buy_upgrade(id):
		render()


func _focus_node(id: StringName) -> void:
	var bounds := _pan.get_global_rect()
	if not bounds.encloses(_buttons[id].get_global_rect()):
		_center_at(Vector2(_session.mastery.find(id).center))
	_hover(_buttons[id].get_global_rect().get_center())


func focus_hero(id: StringName) -> void:
	var node: MasteryUpgrade
	for upgrade in _session.mastery.catalog.upgrades:
		if upgrade.hero_id == id and upgrade.hero_order == 1:
			node = upgrade
			break
	while node and not _session.mastery.is_revealed(node.id):
		if node.requires.is_empty():
			break
		node = _session.mastery.find(node.requires[0])
	if node and _session.mastery.is_revealed(node.id):
		_selected = node.id
		_center_at(Vector2(node.center))
		render()
		_buttons[node.id].grab_focus()


func _center_at(point: Vector2) -> void:
	_move_board(_pan.size * 0.5 - point * _zoom)
	_centered = true


func reset_view() -> void:
	_selected = &""
	_zoom = 1.0
	_board.scale = Vector2.ONE
	_centered = false
	_center_root()
	render()


func _center_root() -> void:
	if not _centered and is_visible_in_tree() and _pan.size.y > 0:
		_move_board(_pan.size * 0.5)
		_centered = true


func _on_pan_resized() -> void:
	_center_root()
	_move_board(_board.position)


func _move_board(desired: Vector2) -> void:
	_board.position = _limit_pan(desired)
	_connections.queue_redraw()


func _limit_pan(desired: Vector2) -> Vector2:
	if _pan.size.x <= 0.0 or _pan.size.y <= 0.0:
		return desired
	var inset := ((_pan.size - NODE_SIZE * _zoom) * 0.5).clamp(Vector2.ZERO, PAN_MARGIN)
	var closest := desired
	var distance := INF
	# Cada nó revelado define a faixa que mantém sua moldura inteira no painel.
	# Usar as faixas individuais evita parar num vão entre ramos.
	for button: Button in _buttons.values():
		if not button.visible:
			continue
		var low := inset - button.position * _zoom
		var high := _pan.size - inset - (button.position + button.size) * _zoom
		var candidate := desired.clamp(low.min(high), high.max(low))
		if candidate == desired:
			return desired
		var delta := candidate.distance_squared_to(desired)
		if delta < distance:
			distance = delta
			closest = candidate
	return closest


func render() -> void:
	_center_root()
	for id in _buttons:
		var button := _buttons[id]
		button.visible = _session.mastery.is_revealed(id)
		if not button.visible:
			continue
		var box := StyleBoxFlat.new()
		var state := _session.mastery.state(id, _session.mastery_crystals)
		box.bg_color = Color("#25211d") if id == _selected else Color("#201e1d")
		box.border_color = GRAY
		if state == MasteryProgress.State.ACQUIRED:
			box.border_color = GREEN
		elif state == MasteryProgress.State.AVAILABLE:
			box.border_color = GOLD
		box.set_border_width_all(3 if id == _selected else 2)
		button.add_theme_stylebox_override(&"normal", box)
		_icons[id].modulate = DIM if state == MasteryProgress.State.INSUFFICIENT else Color.WHITE
	_move_board(_board.position)
	_hover(get_global_mouse_position())


func _draw_connections() -> void:
	_connections.draw_set_transform(_board.position, 0.0, _board.scale)
	for edge in _edges:
		if _buttons[edge.child].visible and _buttons[edge.parent].visible:
			var acquired := _session.mastery.owns(edge.child) and _session.mastery.owns(edge.parent)
			var color := GREEN if acquired and not edge.spine else GRAY
			_connections.draw_line(edge.from, edge.to, color, 3.0)


func _hover(point: Vector2) -> void:
	if _hovered != &"" and _session.mastery.state(_hovered, _session.mastery_crystals) == MasteryProgress.State.INSUFFICIENT:
		_icons[_hovered].modulate = DIM
	_hovered = &"" if _dragging else _node_at(point)
	_tip.visible = _hovered != &""
	_pan.mouse_default_cursor_shape = CURSOR_POINTING_HAND if _tip.visible else CURSOR_ARROW
	if not _tip.visible:
		return
	var node := _session.mastery.find(_hovered)
	var owned := _session.mastery.owns(_hovered)
	_icons[_hovered].modulate = Color.WHITE
	%Art.texture = node.icon
	%Title.text = node.title
	%Description.text = node.description
	var requirements := PackedStringArray()
	for parent in node.requires:
		requirements.append(_session.mastery.find(parent).title)
	if not requirements.is_empty():
		%Description.text += "\nRequer " + ", ".join(requirements)
	if owned:
		%Description.text += "\nAdquirida"
	elif _session.mastery_crystals < node.cost:
		%Description.text += "\nSaldo de maestria insuficiente"
	if owned and (node.hero_order > 0 or node.id == &"heroes_atk"):
		var ids := _session.mastery.acquired()
		for tier in [1, 2]:
			if not _session.mastery.tier_unlocked(tier + 1, ids):
				var progress := _session.mastery.tier_progress(tier, ids)
				%Description.text += "\nT%d · %d/4 melhorias em %d/2 classes" % [tier + 1, mini(progress.x, 4), mini(progress.y, 2)]
				break
	%Crystal.visible = not owned
	%Price.visible = not owned
	%Price.text = str(node.cost)
	%Price.modulate = Color("#ff8383") if _session.mastery_crystals < node.cost else Color.WHITE
	_tip.reset_size()
	var bounds := _buttons[_hovered].get_global_rect()
	var anchor := bounds.end - _pan.global_position + Vector2(8, 0)
	if anchor.x + _tip.size.x > _pan.size.x:
		anchor.x = bounds.position.x - _pan.global_position.x - _tip.size.x - 8
	_tip.position = anchor.clamp(Vector2.ZERO, (_pan.size - _tip.size).max(Vector2.ZERO))
