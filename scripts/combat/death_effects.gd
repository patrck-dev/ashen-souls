class_name DeathEffects
extends Node2D

const DISSOLVE := preload("res://scripts/combat/ashen_dissolve.gdshader")
const ASH_COLORS := preload("res://data/effects/ash_colors.tres")

class EnemyFade:
	var image: Sprite2D
	var tint: Color
	var dark: Color
	var elapsed: float

@export_range(0.01, 1.0) var enemy_darkening_seconds := 0.06
@export_range(0.01, 1.0) var enemy_fade_seconds := 0.24
@export_range(0.0, 1.0) var enemy_brightness := 0.48
@export_range(0.01, 1.0) var hero_desaturation_seconds := 0.12
@export_range(0.01, 2.0) var hero_dissolve_seconds := 1.0
@export_range(0.0, 1.0) var hero_ash_tail_seconds := 0.18
@export_range(0, 30) var hero_particle_count := 26
var manual_hero_clock := false
var _hero_tweens: Array[Tween] = []
var _enemy_fades: Array[EnemyFade] = []


func play_enemy_corpse(image: Sprite2D) -> void:
	image.reparent(self)
	var fade := EnemyFade.new()
	fade.image = image
	fade.tint = image.self_modulate
	fade.dark = _enemy_dark_color(fade.tint)
	_enemy_fades.append(fade)


func advance_enemies(delta: float) -> void:
	if _enemy_fades.is_empty():
		return
	var kept := 0
	for fade: EnemyFade in _enemy_fades:
		fade.elapsed += delta
		if fade.elapsed < enemy_darkening_seconds:
			fade.image.self_modulate = fade.tint.lerp(fade.dark, fade.elapsed / enemy_darkening_seconds)
		else:
			var progress := (fade.elapsed - enemy_darkening_seconds) / enemy_fade_seconds
			var color := fade.dark
			color.a *= maxf(0.0, 1.0 - progress)
			fade.image.self_modulate = color
			if progress >= 0.999999:
				fade.image.hide()
				fade.image.queue_free()
				continue
		_enemy_fades[kept] = fade
		kept += 1
	_enemy_fades.resize(kept)


func active_enemy_fades() -> int:
	return _enemy_fades.size()


func _enemy_dark_color(tint: Color) -> Color:
	return Color(tint.r * enemy_brightness, tint.g * enemy_brightness, tint.b * enemy_brightness, tint.a)


func play_hero(source: Node2D, shadow: Node2D = null, faint_hold := 0.0) -> void:
	var image := _freeze(source, shadow)
	if image == null:
		return
	var rect := image.get_rect()
	var dissolve_material := ShaderMaterial.new()
	dissolve_material.shader = DISSOLVE
	dissolve_material.set_shader_parameter(&"frame_origin", rect.position)
	dissolve_material.set_shader_parameter(&"frame_size", rect.size)
	image.material = dissolve_material

	var tween := image.create_tween()
	if faint_hold > 0.0:
		tween.tween_interval(faint_hold)
	tween.tween_method(_set_shader_progress.bind(dissolve_material, &"desaturation"),
		0.0, 1.0, hero_desaturation_seconds)
	tween.tween_method(_set_shader_progress.bind(dissolve_material, &"dissolve"),
		0.0, 1.0, hero_dissolve_seconds)
	var shadow_image := image.get_node_or_null(^"Shadow") as Node2D
	if shadow_image:
		tween.parallel().tween_property(shadow_image, ^"modulate:a", 0.0, hero_dissolve_seconds)
	if hero_particle_count > 0:
		var ashes := _make_ashes(image, rect)
		tween.parallel().tween_callback(ashes.restart)
		tween.parallel().tween_property(ashes, ^"position:y", rect.position.y + rect.size.y * 0.75,
			hero_dissolve_seconds * 0.55)
	tween.tween_interval(hero_ash_tail_seconds)
	tween.tween_callback(image.queue_free)
	if manual_hero_clock:
		tween.pause()
		_hero_tweens.append(tween)


func play_summon_death(source: Sprite2D, animation: HeroAnimation) -> void:
	var image := _freeze(source, null)
	if image == null:
		return
	var tween := image.create_tween()
	for frame in animation.death_frames:
		tween.tween_callback(_show_summon_death_frame.bind(image, animation, frame))
		tween.tween_interval(1.0 / animation.death_fps)
	tween.tween_callback(image.queue_free)
	if manual_hero_clock:
		tween.pause()
		_hero_tweens.append(tween)


func _show_summon_death_frame(image: Sprite2D, animation: HeroAnimation, frame: int) -> void:
	image.texture = animation.frame_texture(HeroAnimation.Pose.FAINT, frame)
	image.offset = animation.frame_offset(HeroAnimation.Pose.FAINT, frame, image.flip_h)


func advance_heroes(delta: float) -> void:
	for index: int in range(_hero_tweens.size() - 1, -1, -1):
		if not _hero_tweens[index].custom_step(delta):
			_hero_tweens.remove_at(index)


func clear() -> void:
	_enemy_fades.clear()
	for tween: Tween in _hero_tweens:
		tween.kill()
	_hero_tweens.clear()
	for image: Node2D in get_children():
		image.hide()
		image.queue_free()


func _set_shader_progress(value: float, dissolve_material: ShaderMaterial, parameter: StringName) -> void:
	dissolve_material.set_shader_parameter(parameter, value)


func _freeze(source: Node2D, shadow: Node2D) -> Sprite2D:
	if not is_visible_in_tree() or not source.visible:
		return null
	var texture: Texture2D
	if source is Sprite2D:
		texture = source.texture
	elif source is AnimatedSprite2D and source.sprite_frames != null:
		texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	if texture == null:
		return null

	var image := Sprite2D.new()
	image.texture = texture
	if source is Sprite2D:
		image.centered = source.centered
		image.offset = source.offset
		image.flip_h = source.flip_h
		image.flip_v = source.flip_v
		image.hframes = source.hframes
		image.vframes = source.vframes
		image.frame = source.frame
		image.region_enabled = source.region_enabled
		image.region_rect = source.region_rect
		image.region_filter_clip_enabled = source.region_filter_clip_enabled
	elif source is AnimatedSprite2D:
		image.centered = source.centered
		image.offset = source.offset
		image.flip_h = source.flip_h
		image.flip_v = source.flip_v
	var unit := source.get_parent() as Node2D
	var unit_tint := unit.modulate if unit else Color.WHITE
	image.self_modulate = unit_tint * source.modulate * source.self_modulate
	add_child(image)
	image.global_transform = source.global_transform
	if shadow and shadow.visible:
		var shadow_image := shadow.duplicate(0) as Node2D
		shadow_image.name = &"Shadow"
		shadow_image.show_behind_parent = true
		shadow_image.modulate *= unit_tint
		image.add_child(shadow_image)
		shadow_image.global_transform = shadow.global_transform
	return image


func _make_ashes(image: Sprite2D, rect: Rect2) -> CPUParticles2D:
	var ashes := CPUParticles2D.new()
	ashes.emitting = false
	ashes.amount = hero_particle_count
	ashes.one_shot = true
	ashes.lifetime = (hero_dissolve_seconds + hero_ash_tail_seconds) * 0.58
	ashes.explosiveness = 0.42
	ashes.position = rect.position + rect.size * Vector2(0.5, 0.25)
	ashes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ashes.emission_rect_extents = Vector2(rect.size.x * 0.18, 2.0)
	ashes.direction = Vector2.UP
	ashes.spread = 62.0
	ashes.initial_velocity_min = 11.0
	ashes.initial_velocity_max = 28.0
	ashes.gravity = Vector2(0.0, -12.0)
	ashes.scale_amount_min = 1.0
	ashes.scale_amount_max = 2.0
	ashes.color_ramp = ASH_COLORS
	image.add_child(ashes)
	return ashes
