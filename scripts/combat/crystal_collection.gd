class_name CrystalCollection
extends Node2D

signal absorbed(value: int)

const FLASH_SECONDS: float = 0.12

@export var config: CrystalDropConfig

var _rng := RandomNumberGenerator.new()
var _target: Marker2D
var _active: Array[CrystalPickup] = []
var _flashes := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _flash_position: Vector2
var _flash_kind: CrystalDropConfig.Kind
var _ashes := false


func start(run_seed: int, target: Marker2D, collect_ashes := false) -> void:
	_rng.seed = run_seed ^ 0x43525953
	_target = target
	_ashes = collect_ashes


func active_count() -> int:
	return _active.size()


func drop_at(world_position: Vector2, spawn_level: int, spawn_id: int) -> void:
	var origin := to_local(world_position)
	var kind := CrystalDropConfig.Kind.WHITE if _ashes else config.kind_for(spawn_level, _rng.randf())
	var side := -1.0 if spawn_id % 2 == 0 else 1.0
	var offset := Vector2(side * config.spread, 2.0) if kind == CrystalDropConfig.Kind.WHITE \
		else Vector2(-side * config.spread, 4.0)
	var pickup := CrystalPickup.new()
	pickup.configure(kind, origin, offset, _ashes)
	add_child(pickup)
	_active.append(pickup)


func advance(delta: float) -> void:
	var redraw := false
	for kind in _flashes.size():
		if _flashes[kind] > 0.0:
			_flashes[kind] = maxf(0.0, _flashes[kind] - delta)
			redraw = true
	if _active.is_empty():
		if redraw:
			queue_redraw()
		return
	var target := to_local(_target.global_position)
	var kept := 0
	var trails := 0
	for pickup in _active:
		pickup.advance(delta, target, config, trails < config.max_trails)
		if pickup.state == CrystalPickup.State.COLLECTING:
			trails += 1
		if pickup.state == CrystalPickup.State.ABSORBED:
			_flashes[pickup.kind] = FLASH_SECONDS
			_flash_kind = pickup.kind
			_flash_position = target
			absorbed.emit(1 if _ashes else config.values[pickup.kind])
			redraw = true
		else:
			_active[kept] = pickup
			kept += 1
	_active.resize(kept)
	if redraw:
		queue_redraw()


func settle() -> void:
	if not _active.is_empty():
		var target := to_local(_target.global_position)
		for pickup in _active:
			pickup.absorb(target)
			absorbed.emit(1 if _ashes else config.values[pickup.kind])
		_active.clear()
	_flashes.fill(0.0)
	queue_redraw()


func _draw() -> void:
	var point := _flash_position.round()
	var fraction := _flashes[_flash_kind] / FLASH_SECONDS
	if _ashes:
		if fraction > 0.0:
			draw_circle(point, 4.0 + (1.0 - fraction) * 8.0, Color(1.0, 0.66, 0.34, fraction), false, 2.0)
		return
	if fraction > 0.0:
		var size := CrystalPickup.TEXTURES[_flash_kind].get_size() * fraction
		draw_texture_rect(CrystalPickup.TEXTURES[_flash_kind], Rect2(point - size / 2.0, size),
			false, Color(1.0, 1.0, 1.0, fraction))
	for kind in _flashes.size():
		fraction = _flashes[kind] / FLASH_SECONDS
		if fraction <= 0.0:
			continue
		var color := CrystalPickup.COLORS[kind]
		color.a = fraction * 0.58
		for index in range(4):
			var offset := Vector2.from_angle((index * 4 + kind) * TAU / 16.0)
			offset *= lerpf(9.0, 3.0, fraction)
			draw_rect(Rect2((point + offset).round(), Vector2(2, 2)), color)
