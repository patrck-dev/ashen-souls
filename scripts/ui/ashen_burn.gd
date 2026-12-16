class_name AshenBurn
extends Control

const SHADER := preload("res://scripts/ui/ashen_burn.gdshader")

var _style: SoulCardStyle
var _material: ShaderMaterial
var _progress := 0.0
var _sparks: Array[Vector4] = []


func capture(face: Control, style: SoulCardStyle) -> void:
	_style = style
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = face.size
	var surface := SubViewport.new()
	surface.size = Vector2i(size)
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.gui_disable_input = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	face.reparent(surface, false)
	var print_face := TextureRect.new()
	print_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	print_face.texture = surface.get_texture()
	print_face.size = size
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"face_size", size)
	_material.set_shader_parameter(&"intensity", style.burn_intensity)
	_material.set_shader_parameter(&"burn_red", style.burn_red)
	_material.set_shader_parameter(&"burn_orange", style.burn_orange)
	_material.set_shader_parameter(&"burn_gold", style.burn_gold)
	print_face.material = _material
	add_child(print_face)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for index in style.particles:
		_sparks.append(Vector4(
			rng.randf_range(0.06, 0.94), rng.randf_range(0.08, 0.88),
			rng.randf_range(-38.0, 38.0), 1.0 + float(index % 3)))
	var particles := Node2D.new()
	particles.draw.connect(_draw_particles.bind(particles))
	add_child(particles)
	var tween := create_tween()
	tween.tween_method(_advance.bind(particles), 0.0, 1.0, style.burn_duration)


func _advance(value: float, particles: Node2D) -> void:
	_progress = value
	_material.set_shader_parameter(&"progress", value)
	particles.queue_redraw()


func _draw_particles(layer: Node2D) -> void:
	for spark in _sparks:
		var age := (_progress - spark.y) / 0.23
		if age < 0.0 or age >= 1.0:
			continue
		var height := lerpf(-0.12, 1.11, spark.y) * size.y
		var point := Vector2(spark.x * size.x + age * spark.z, height - age * 46.0).floor()
		var color := _style.burn_gold.lerp(_style.burn_red, age) if spark.w < 3.0 else _style.ash_color
		color.a = (1.0 - age) * _style.burn_intensity
		layer.draw_rect(Rect2(point, Vector2.ONE * spark.w), color)
