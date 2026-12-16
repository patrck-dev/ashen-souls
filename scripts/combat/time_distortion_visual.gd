class_name TimeDistortionVisual
extends RefCounted

const VIGNETTE := preload("res://scripts/combat/time_distortion_vignette.gdshader")

var _profile: TimeDistortionProfile
var _layers: Array[CanvasItem] = []
var _modulations: Array[Color] = []
var _vignette: Polygon2D
var _material: ShaderMaterial
var _weight := 0.0
var _elapsed := 0.0


func activate(arena: AshenArena, profile: TimeDistortionProfile) -> void:
	_profile = profile
	if is_instance_valid(_vignette):
		return
	_layers.assign([arena.tower, arena.combat.enemies_layer, arena.get_node(^"Ground")])
	for layer in _layers:
		_modulations.append(layer.modulate)
	var bounds := arena.world_bounds.grow(2048.0)
	# Screen-space shading spans the ground, even when the viewport expands.
	_vignette = Polygon2D.new()
	_vignette.hide()
	_vignette.polygon = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	_vignette.z_index = -1
	_material = ShaderMaterial.new()
	_material.shader = VIGNETTE
	_vignette.material = _material
	arena.add_child(_vignette)


func advance(delta: float, active: bool, visible: bool, chromatic_override: int) -> void:
	if _profile == null:
		return
	if not visible and not active:
		clear()
		return
	if not visible:
		_weight = 0.0
		_apply(0.0)
		return
	var chromatic_on := _profile.chromatic_enabled if chromatic_override < 0 else chromatic_override != 0
	_material.set_shader_parameter(&"chromatic", _profile.chromatic_intensity if chromatic_on else 0.0)
	_elapsed += delta
	_weight = move_toward(_weight, 1.0 if active else 0.0,
		delta / (_profile.fade_in if active else _profile.fade_out))
	_apply(_weight * (1.0 + sin(_elapsed * TAU * 0.55) * _profile.pulse))
	if _weight == 0.0 and not active:
		clear()


func _apply(weight: float) -> void:
	var blend := clampf(weight * _profile.opacity, 0.0, 1.0)
	var ink := Color.WHITE.lerp(_profile.tint.darkened(0.22), blend)
	for index in _layers.size():
		_layers[index].modulate = _modulations[index] * ink
	_material.set_shader_parameter(&"tint", _profile.tint)
	_material.set_shader_parameter(&"strength", weight * _profile.vignette)
	_material.set_shader_parameter(&"wash", weight * _profile.desaturation)
	_vignette.visible = weight > 0.0 and (_profile.vignette > 0.0 or _profile.desaturation > 0.0)


func clear() -> void:
	if _profile == null:
		return
	_apply(0.0)
	_vignette.queue_free()
	_vignette = null
	_profile = null
	_layers.clear()
	_modulations.clear()
	_elapsed = 0.0
	_weight = 0.0
