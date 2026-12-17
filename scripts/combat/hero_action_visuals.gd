class_name HeroActionVisuals
extends Node2D
## Apresentação compartilhada pela arena e pelo laboratório, avançada pelo relógio de combate.

class Playback:
	var effect: HeroActionEffect
	var sprite: Sprite2D
	var ground_anchor: Node2D
	var owner: CombatHero
	var anchor: Node2D
	var track_anchor := false
	var projectile: CombatProjectile
	var point: Vector2
	var offset: Vector2
	var angle: float
	var age: float
	var layer: int
	var lifetime: float
	var debug_point: Vector2

const TOWER_OCCLUSION := preload("res://scripts/combat/tower_vfx_occlusion.gdshader")

var _active: Array[Playback] = []
var tower_sprite: Sprite2D
var _tower_mask: ShaderMaterial
var show_effects := true


func emit_effect(effect: HeroActionEffect, source_hero: CombatHero, point: Vector2, direction: Vector2,
		anchor: Node2D = null, radius := 0.0, delay := 0.0, action_duration := 0.0) -> void:
	if not effect.valid_sheet():
		return
	var instances := maxi(1, effect.placements.size())
	for index in instances:
		var playback := Playback.new()
		playback.effect = effect
		playback.owner = source_hero
		playback.anchor = anchor
		playback.projectile = anchor as CombatProjectile
		playback.track_anchor = is_instance_valid(anchor)
		playback.point = effect.placement_point(point, radius, index)
		var offset := effect.offset
		if effect.aim:
			offset = offset.rotated(direction.angle())
		elif effect.mirror and source_hero.sprite.flip_h:
			offset.x = -offset.x
		playback.offset = offset + effect.world_offset
		playback.angle = deg_to_rad(effect.rotation_degrees) + (direction.angle() if effect.aim else 0.0)
		playback.lifetime = action_duration if effect.use_action_duration and action_duration > 0.0 else effect.sequence_duration()
		playback.age = -delay - effect.placement_delay(index)
		playback.layer = source_hero.z_index + source_hero.sprite.z_index + effect.z_index
		playback.debug_point = playback.point + playback.offset
		_active.append(playback)
		_update(playback)


func advance(delta: float) -> void:
	for index in range(_active.size() - 1, -1, -1):
		var playback := _active[index]
		playback.age += delta
		var effect := playback.effect
		var ally := playback.anchor as CombatHero if is_instance_valid(playback.anchor) else null
		var status_ended := ally != null and not effect.tracked_status.is_empty() and (
			not ally.is_targetable() or not ally.statuses.has(effect.tracked_status)
			or (effect.tracked_status == &"shield" and ally.health.shield <= 0.0))
		if not is_instance_valid(playback.owner) or not playback.owner.is_targetable() 				or (playback.track_anchor and not is_instance_valid(playback.anchor)) 				or (is_instance_valid(playback.projectile) and not playback.projectile._active) 				or (not is_instance_valid(playback.projectile) and playback.age + 0.000001 >= playback.lifetime) \
				or (playback.age >= 0.0 and status_ended):
			_remove_at(index)
		else:
			_update(playback)


func sync_projectiles() -> void:
	for index in range(_active.size() - 1, -1, -1):
		var playback := _active[index]
		if is_instance_valid(playback.projectile):
			if playback.projectile._active:
				_update(playback)
			else:
				_remove_at(index)


func cancel_owner(source_hero: CombatHero) -> void:
	for index in range(_active.size() - 1, -1, -1):
		if _active[index].owner == source_hero:
			_remove_at(index)


## Reinicia somente a sequência solicitada, sem cancelar ataques ou skills do herói.
func cancel_effect(source_hero: CombatHero, effect: HeroActionEffect) -> void:
	for index in range(_active.size() - 1, -1, -1):
		var playback := _active[index]
		if playback.owner == source_hero and playback.effect == effect:
			_remove_at(index)


func clear() -> void:
	while not _active.is_empty():
		_remove_at(_active.size() - 1)


func draw_origins(canvas: Node2D) -> void:
	for playback: Playback in _active:
		if playback.age < 0.0:
			continue
		var p := playback.debug_point
		var ink := Color("#ff9be0")
		canvas.draw_circle(p, 3.0, ink, false, 1.0)
		canvas.draw_line(p + Vector2(-6, 0), p + Vector2(6, 0), ink)
		canvas.draw_line(p + Vector2(0, -6), p + Vector2(0, 6), ink)


func _remove_at(index: int) -> void:
	var playback := _active[index]
	if is_instance_valid(playback.sprite):
		playback.sprite.hide()
		if is_instance_valid(playback.ground_anchor):
			playback.ground_anchor.queue_free()
		else:
			playback.sprite.queue_free()
	_active.remove_at(index)


func _update(playback: Playback) -> void:
	if playback.age < 0.0:
		return
	var effect := playback.effect
	var point := playback.point
	if is_instance_valid(playback.projectile):
		point = playback.projectile.visual_position()
	elif playback.track_anchor:
		point = playback.anchor.global_position + playback.point
	playback.debug_point = point + playback.offset
	if playback.sprite == null:
		if not show_effects:
			return
		var sprite := Sprite2D.new()
		sprite.texture = effect.texture
		sprite.region_enabled = true
		sprite.region_filter_clip_enabled = true
		sprite.z_as_relative = false
		sprite.z_index = playback.layer
		sprite.flip_h = effect.mirror and playback.owner.sprite.flip_h and not effect.aim
		if effect.sort_on_ground:
			playback.ground_anchor = Node2D.new()
			add_child(playback.ground_anchor)
			sprite.z_as_relative = true
			sprite.z_index = 0
			playback.ground_anchor.add_child(sprite)
		else:
			add_child(sprite)
		playback.sprite = sprite
	playback.sprite.scale = effect.scale * GroundArea.settings.axis_scale if effect.ground_projection else effect.scale
	var cycle := effect.cycle_duration()
	var phase := fposmod(playback.age, cycle + effect.repeat_gap)
	var bearing := playback.angle
	if is_instance_valid(playback.projectile) and effect.aim:
		bearing = playback.projectile.global_rotation + deg_to_rad(effect.rotation_degrees)
	playback.sprite.rotation = bearing + deg_to_rad(effect.spin_degrees_per_second * playback.age)
	if playback.ground_anchor != null:
		playback.ground_anchor.global_position = point
		playback.sprite.position = playback.offset
	else:
		playback.sprite.global_position = playback.debug_point
	playback.sprite.region_rect = effect.frame_rect(mini(effect.frame_count - 1, floori(phase * effect.fps + 0.000001)))
	if effect.foreground_tower_occlusion:
		playback.sprite.material = _tower_occlusion(point.y)
	playback.sprite.visible = show_effects and phase < cycle


func _tower_occlusion(ground_y: float) -> ShaderMaterial:
	if not is_instance_valid(tower_sprite) or not tower_sprite.is_visible_in_tree():
		return null
	var tower_foot := tower_sprite.get_parent() as Node2D
	if ground_y >= tower_foot.global_position.y:
		return null
	if _tower_mask == null:
		_tower_mask = ShaderMaterial.new()
		_tower_mask.shader = TOWER_OCCLUSION
	var bounds := tower_sprite.global_transform * tower_sprite.get_rect()
	_tower_mask.set_shader_parameter(&"tower_texture", tower_sprite.texture)
	_tower_mask.set_shader_parameter(&"tower_frame", Vector2(tower_sprite.frame_coords))
	_tower_mask.set_shader_parameter(&"tower_grid", Vector2(tower_sprite.hframes, tower_sprite.vframes))
	_tower_mask.set_shader_parameter(&"tower_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	return _tower_mask
