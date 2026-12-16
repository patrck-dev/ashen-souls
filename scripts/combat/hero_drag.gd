extends Node2D

signal hero_grabbed(hero: CombatHero)

const READY_COLOR: Color = Color("#8fe0ba")
const BLOCKED_COLOR: Color = Color("#ff9280")

@onready var combat: ArenaCombat = $"../Combat"
@onready var preview: Sprite2D = $Preview
@onready var outline: Line2D = $Preview/Outline
@onready var status: Label = $"Status/Hint"

var _hero: CombatHero
var _grab_offset: Vector2
var _grab_origin: Vector2
var _feedback: String
var _feedback_left: float
var _cursor := Input.CURSOR_ARROW
var capture_enabled := true


func _ready() -> void:
	get_window().focus_exited.connect(_cancel)
	combat.hero_defeated.connect(_on_hero_defeated)
	combat.hold_ended.connect(_clear_preview)
	combat.arena.framing_changed.connect(_on_framing_changed)


func _input(event: InputEvent) -> void:
	if not preview.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var world_pointer: Vector2 = combat.arena.viewport_to_world(event.position)
		var destination := world_pointer + _grab_offset
		var result := ArenaCombat.Drop.READY
		if destination.distance_squared_to(_grab_origin) > 1.0:
			result = combat.try_reposition(_hero, destination)
		_feedback = _message(result) if result != ArenaCombat.Drop.READY else ""
		_feedback_left = 1.4
		_cancel()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_update_preview(combat.arena.viewport_to_world(event.position))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") or (event is InputEventMouseButton
			and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		_cancel()


func _unhandled_input(event: InputEvent) -> void:
	if not capture_enabled or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var world_pointer: Vector2 = combat.arena.viewport_to_world(event.position)
	_hero = combat.pick_hero(world_pointer)
	if not combat.begin_reposition(_hero):
		_hero = null
		return
	_grab_offset = _hero.global_position - world_pointer
	_grab_origin = _hero.global_position
	preview.texture = _hero.sprite.texture
	preview.offset = _hero.sprite.offset
	preview.show()
	_update_preview(world_pointer)
	hero_grabbed.emit(_hero)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not combat.running:
		_cancel()
		status.hide()
		return

	status.visible = not combat.lab_mode and (combat.soul_choices == null or preview.visible
		or (_feedback_left > 0.0 and not _feedback.is_empty()))
	_feedback_left = maxf(0.0, _feedback_left - delta / maxf(Engine.time_scale, 0.01))
	if preview.visible:
		_refresh_preview()
		return
	_update_hover_cursor()
	if _feedback_left > 0.0 and not _feedback.is_empty():
		status.text = _feedback
		status.add_theme_color_override(&"font_color", BLOCKED_COLOR)
	elif combat.reposition_remaining > 0.000001:
		status.text = "Reposicionamento · %.1f s" % combat.reposition_remaining
		status.add_theme_color_override(&"font_color", Color("#e5c998"))
	else:
		status.text = "Reposicionamento pronto   ·   Arraste um herói"
		status.add_theme_color_override(&"font_color", READY_COLOR)


func _update_hover_cursor() -> void:
	# GUI controls own their cursor and receive clicks before arena input.
	if not capture_enabled or get_viewport().gui_get_hovered_control() != null:
		_set_cursor(Input.CURSOR_ARROW)
		return
	var hero := combat.pick_hero(get_global_mouse_position())
	if not is_instance_valid(hero):
		_set_cursor(Input.CURSOR_ARROW)
	elif combat.can_begin_reposition(hero):
		_set_cursor(Input.CURSOR_CAN_DROP)
	else:
		_set_cursor(Input.CURSOR_BUSY)


func _update_preview(world_pointer: Vector2) -> void:
	preview.global_position = world_pointer + _grab_offset
	_refresh_preview()


func _on_framing_changed() -> void:
	if preview.visible:
		_update_preview(get_global_mouse_position())


func _refresh_preview() -> void:
	if not is_instance_valid(_hero) or not _hero.is_held():
		_cancel()
		return
	var result: ArenaCombat.Drop = combat.check_drop(_hero, preview.global_position)
	if result in [ArenaCombat.Drop.INACTIVE, ArenaCombat.Drop.UNAVAILABLE]:
		_cancel()
		return
	preview.flip_h = _hero.sprite.flip_h
	preview.self_modulate = Color(1.0, 1.0, 1.0, 0.56)
	var tint: Color = READY_COLOR if result == ArenaCombat.Drop.READY else BLOCKED_COLOR
	_set_cursor(Input.CURSOR_DRAG if result == ArenaCombat.Drop.READY else Input.CURSOR_FORBIDDEN)
	outline.default_color = tint
	status.add_theme_color_override(&"font_color", tint)
	var rect: Rect2 = _hero.get_sprite_rect()
	outline.points = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	var picked: String = "%s %s" % [String(_hero.loadout.hero_class.id).capitalize(),
		_hero.loadout.rank_label()]
	status.text = "%s   ·   %s" % [picked, _message(result)]


func cancel_for_choice() -> void:
	_cancel()


func set_capture_enabled(value: bool) -> void:
	capture_enabled = value
	if not value:
		_cancel()


func _cancel() -> void:
	if is_instance_valid(_hero) and _hero.is_held():
		combat.cancel_reposition()
	_clear_preview()


func _clear_preview() -> void:
	_hero = null
	preview.hide()
	_set_cursor(Input.CURSOR_ARROW)


func _exit_tree() -> void:
	_set_cursor(Input.CURSOR_ARROW)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_cancel()


func _set_cursor(shape: Input.CursorShape) -> void:
	if _cursor != shape:
		_cursor = shape
		Input.set_default_cursor_shape(shape)


func _on_hero_defeated(id: int) -> void:
	if is_instance_valid(_hero) and _hero.spawn_id == id:
		_feedback = _message(ArenaCombat.Drop.UNAVAILABLE)
		_feedback_left = 1.4
		_cancel()


func _message(result: ArenaCombat.Drop) -> String:
	match result:
		ArenaCombat.Drop.READY: return tr("P132_DROP_READY")
		ArenaCombat.Drop.BOUNDS: return tr("P132_DROP_BOUNDS")
		ArenaCombat.Drop.OCCUPIED: return tr("P132_DROP_OCCUPIED")
		ArenaCombat.Drop.COOLDOWN: return tr("P132_REPOSITION_TIMER").format({"seconds": "%.1f" % combat.reposition_remaining})
		ArenaCombat.Drop.UNAVAILABLE: return tr("P132_DROP_UNAVAILABLE")
		_: return ""
