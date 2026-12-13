class_name EnemyWalkVisual
extends Sprite2D

const DEFAULT_WALK: EnemyWalkConfig = preload("res://data/enemies/walk.tres")

var _settings: EnemyWalkConfig
var _feet: Vector2
var _neutral_position: Vector2
var _phase: float
var _weight: float
var _sway: float
var _bob: float
func configure(config: EnemyConfig, spawn_id: int) -> bool:
	_settings = config.walk if config.walk else DEFAULT_WALK
	if not _settings.enabled:
		return false
	_feet = config.walk_feet
	_neutral_position = position
	# Separação determinística de fase sem consumir o RNG do combate.
	_phase = fposmod(spawn_id * 2.39996323, TAU)
	_sway = deg_to_rad(_settings.sway_degrees)
	_bob = _settings.bob_pixels * config.walk_art_scale
	return true


func advance(delta: float, distance: float, nominal_speed: float) -> void:
	if delta <= 0.0:
		return
	var walking := distance > _settings.minimum_speed * delta and nominal_speed > 0.0
	if not walking and _weight == 0.0:
		return
	if walking:
		var ratio := minf(distance / (delta * nominal_speed), _settings.maximum_speed_ratio)
		_phase = fposmod(_phase + PI * _settings.steps_per_second * ratio * delta, TAU)
	var target := 1.0 if walking else 0.0
	_weight = move_toward(_weight, target, delta / _settings.settle_seconds) \
		if _settings.settle_seconds > 0.0 else target
	var sway := sin(_phase) * smoothstep(0.0, 1.0, _weight)
	var angle := _sway * sway
	var sprite_scale := scale
	# Compensa a rotação em torno dos pés no próprio sprite, sem mover a raiz lógica.
	var pivot := Vector2(-_feet.x if flip_h else _feet.x, _feet.y) * sprite_scale
	var lift := Vector2.UP * (_bob * absf(sway) * absf(sprite_scale.y))
	rotation = angle
	position = _neutral_position + pivot - pivot.rotated(angle) + lift
