extends Node2D

const READY_COLOR: Color = Color("#8fe0ba")
const BLOCKED_COLOR: Color = Color("#ff9280")

@onready var combat: ArenaCombat = $"../Combat"
@onready var preview: Sprite2D = $Preview
@onready var outline: Line2D = $Preview/Outline
@onready var status: Label = $"Status/Hint"

var _hero: CombatHero
var _grab_offset: Vector2
var _feedback: String
var _feedback_left: float
var _cursor := Input.CURSOR_ARROW


func _ready() -> void:
	get_window().focus_exited.connect(_cancel)
	combat.hero_defeated.connect(_on_hero_defeated)
	combat.arena.framing_changed.connect(_on_framing_changed)


func _input(event: InputEvent) -> void:
	if not preview.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var world_pointer: Vector2 = combat.arena.viewport_to_world(event.position)
		var result: ArenaCombat.Drop = combat.try_reposition(_hero, world_pointer + _grab_offset)
		_feedback = _message(result) if result != ArenaCombat.Drop.READY else ""
		_feedback_left = 1.4
		_cancel()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_update_preview(combat.arena.viewport_to_world(event.position))
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var world_pointer: Vector2 = combat.arena.viewport_to_world(event.position)
	_hero = combat.pick_hero(world_pointer)
	if _hero == null:
		return
	_grab_offset = _hero.global_position - world_pointer
	preview.texture = _hero.loadout.hero_class.texture
	preview.offset = Vector2(0.0, _hero.loadout.hero_class.sprite_offset_y)
	preview.show()
	_update_preview(world_pointer)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not combat.running:
		_cancel()
		status.hide()
		return

	status.visible = combat.soul_choices == null or preview.visible or (_feedback_left > 0.0 and not _feedback.is_empty())
	_feedback_left = maxf(0.0, _feedback_left - delta / maxf(Engine.time_scale, 0.01))
	if preview.visible:
		_refresh_preview()
		return
	var can_pick := combat.reposition_remaining <= 0.000001 and combat.pick_hero(get_global_mouse_position()) != null
	_set_cursor(Input.CURSOR_POINTING_HAND if can_pick else Input.CURSOR_ARROW)
	if _feedback_left > 0.0 and not _feedback.is_empty():
		status.text = _feedback
		status.add_theme_color_override(&"font_color", BLOCKED_COLOR)
	elif combat.reposition_remaining > 0.000001:
		status.text = "Reposicionamento · %.1f s" % combat.reposition_remaining
		status.add_theme_color_override(&"font_color", Color("#e5c998"))
	else:
		status.text = "Reposicionamento pronto   ·   Arraste um herói"
		status.add_theme_color_override(&"font_color", READY_COLOR)


func _update_preview(world_pointer: Vector2) -> void:
	preview.global_position = world_pointer + _grab_offset
	_refresh_preview()


func _on_framing_changed() -> void:
	if preview.visible:
		_update_preview(get_global_mouse_position())


func _refresh_preview() -> void:
	var result: ArenaCombat.Drop = combat.check_drop(_hero, preview.global_position)
	if result == ArenaCombat.Drop.UNAVAILABLE:
		_cancel()
		return
	preview.flip_h = _hero.sprite.flip_h
	var profile := _hero.loadout.hero_class.animation
	if profile and profile.main_frame_size() > _hero.get_sprite_rect().size.y:
		preview.texture = profile.frame_texture(HeroAnimation.Pose.IDLE, 0)
		preview.offset = profile.frame_offset(HeroAnimation.Pose.IDLE, 0, preview.flip_h)
	preview.self_modulate = Color(1.0, 1.0, 1.0, 0.56)
	var tint: Color = READY_COLOR if result == ArenaCombat.Drop.READY else BLOCKED_COLOR
	_set_cursor(Input.CURSOR_DRAG if result == ArenaCombat.Drop.READY else Input.CURSOR_ARROW)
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


func _cancel() -> void:
	_hero = null
	preview.hide()
	_set_cursor(Input.CURSOR_ARROW)


func _exit_tree() -> void:
	_set_cursor(Input.CURSOR_ARROW)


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
