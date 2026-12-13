class_name CrystalPickup
extends Sprite2D

enum State { DROP, GROUND, COLLECTING, ABSORBED }

const TEXTURES: Array[Texture2D] = [
	preload("res://assets/runtime/crystal/white.png"),
	preload("res://assets/runtime/crystal/blue.png"),
	preload("res://assets/runtime/crystal/pink.png"),
	preload("res://assets/runtime/crystal/yellow.png"),
]
const COLORS: Array[Color] = [
	Color("#f1e9ff"), Color("#6acbff"), Color("#ff80bf"), Color("#ffdf77"),
]

var kind: CrystalDropConfig.Kind
var state: State = State.DROP
var _origin: Vector2
var _landing: Vector2
var _destination: Vector2
var _age: float
var _flight_time: float
var _trail_visible: bool
var _ashes := false


func configure(type: CrystalDropConfig.Kind, origin: Vector2, landing_offset: Vector2, ashes := false) -> void:
	kind = type
	_ashes = ashes
	if not _ashes:
		texture = TEXTURES[kind]
	position = origin
	_origin = origin
	_landing = origin + landing_offset


func advance(delta: float, target: Vector2, config: CrystalDropConfig, trail: bool) -> void:
	_age += delta
	if _age < config.drop_seconds - 0.000001:
		var fraction := _age / config.drop_seconds
		position = _origin.lerp(_landing, fraction)
		position.y -= 4.0 * config.hop_height * fraction * (1.0 - fraction)
		return
	if _age < CrystalDropConfig.COLLECT_DELAY - 0.000001:
		state = State.GROUND
		position = _landing
		return
	if state != State.COLLECTING:
		state = State.COLLECTING
		_flight_time = config.travel_time(_landing.distance_to(target))
	_destination = target
	position = _flight_position(0.0)
	if trail or _trail_visible:
		_trail_visible = trail
		queue_redraw()
	if _age + 0.000001 >= CrystalDropConfig.COLLECT_DELAY + _flight_time:
		absorb(target)


func absorb(target: Vector2) -> void:
	state = State.ABSORBED
	position = target
	hide()
	queue_free()


func _flight_position(seconds_behind: float) -> Vector2:
	var time := _age - CrystalDropConfig.COLLECT_DELAY - seconds_behind
	var fraction := clampf(time / _flight_time, 0.0, 1.0)
	return _landing.lerp(_destination, fraction * fraction)


func _draw() -> void:
	if _ashes:
		draw_circle(Vector2.ZERO, 3.0, Color("#9f5334"))
		draw_circle(Vector2(-1, -1), 1.5, Color("#ffd29b"))
	if not _trail_visible:
		return
	var tint := Color("#e7965d") if _ashes else COLORS[kind]
	for index in range(1, 4):
		var point := _flight_position(index * 0.023) - position
		if point.length_squared() < 16.0:
			continue
		tint.a = 0.53 - index * 0.11
		draw_rect(Rect2(point.round(), Vector2(3, 3)), tint)
