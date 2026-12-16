class_name SoulCardVisuals
extends Node2D

const Visual := SoulCardEffect.Visual

class Cue:
	var rule: SoulCardEffect
	var center: Vector2
	var radius: float
	var age := 0.0
	var hero: CombatHero
	var linked := false
	var status: StringName
	var zone: PersistentDamageAreas.Area
	var ground_area := false

class Playback:
	var config: CardEffectSprite
	var image: Sprite2D
	var point: Vector2
	var zone: PersistentDamageAreas.Area
	var age := 0.0
	var lifetime: float


var _sprites: Array[Playback] = []


func play(config: CardEffectSprite, point: Vector2, delay := 0.0, lifetime := 0.0,
		zone: PersistentDamageAreas.Area = null, depth_override := 100) -> void:
	if config == null or config.texture == null:
		return
	var item := Playback.new()
	item.config = config
	item.point = point
	item.zone = zone
	item.age = -delay
	item.lifetime = lifetime if lifetime > 0.0 else config.duration()
	if item.age >= item.lifetime:
		return
	var node := Sprite2D.new()
	node.texture = config.texture
	node.region_enabled = true
	node.centered = false
	node.offset = -config.pivot
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.z_as_relative = false
	node.z_index = config.z_index if depth_override == 100 else depth_override
	item.image = node
	add_child(node)
	_sprites.append(item)
	_update_sprite(item)


func stop(config: CardEffectSprite) -> void:
	for index in range(_sprites.size() - 1, -1, -1):
		var playback := _sprites[index]
		if playback.config == config:
			playback.image.hide()
			playback.image.queue_free()
			_sprites.remove_at(index)


func sync_ground_sprites() -> void:
	for playback in _sprites:
		if playback.zone != null:
			playback.image.global_position = playback.zone.center + playback.config.offset


func _update_sprite(item: Playback) -> void:
	var config := item.config
	item.image.visible = enabled and item.age >= 0.0
	if not item.image.visible:
		return
	var frame := maxi(0, floori((item.age + PersistentDamageAreas.EPSILON) * config.fps))
	frame = frame % config.frames if config.loop else mini(frame, config.frames - 1)
	item.image.region_rect = Rect2(Vector2(frame % config.columns, floori(float(frame) / config.columns)) * Vector2(config.cell),
		Vector2(config.cell))
	var point := item.zone.center if item.zone != null else item.point
	item.image.global_position = point + config.offset
	var remaining := item.lifetime - item.age
	var factor := 1.0
	if config.scale_in > 0.0:
		factor *= smoothstep(0.0, config.scale_in, item.age)
	if config.scale_out > 0.0:
		factor *= smoothstep(0.0, config.scale_out, remaining)
	item.image.scale = Vector2.ONE * config.scale * maxf(0.015, factor)
	if config.fade > 0.0:
		item.image.modulate.a = smoothstep(0.0, config.fade, item.age) * smoothstep(0.0, config.fade, remaining)


var enabled := true:
	set(value):
		enabled = value
		for playback in _sprites:
			_update_sprite(playback)
		for layer in _layers.values():
			layer.visible = value
var _layers: Dictionary[int, Node2D] = {}
var _cues: Array[Cue] = []


func flash(rule: SoulCardEffect, point: Vector2, radius: float, hero: CombatHero = null,
		ground_area := false) -> void:
	var cue := _cue(rule, radius)
	cue.center = point
	cue.linked = hero != null
	cue.hero = hero
	cue.ground_area = ground_area
	_layer(rule.z_index).queue_redraw()


func follow(rule: SoulCardEffect, hero: CombatHero, status: StringName) -> void:
	for cue in _cues:
		if cue.hero == hero and cue.status == status:
			cue.age = 0.0
			return
	var cue := _cue(rule, 20.0)
	cue.hero = hero
	cue.linked = true
	cue.status = status
	_layer(rule.z_index).queue_redraw()


func area(zone: PersistentDamageAreas.Area) -> void:
	for existing in _cues:
		if existing.zone == zone:
			return
	var cue := _cue(zone.card_effect, zone.radius)
	cue.zone = zone
	cue.ground_area = true
	cue.center = zone.center
	_layer(cue.rule.z_index).queue_redraw()


func pulse(zone: PersistentDamageAreas.Area) -> void:
	if zone.card_effect.sprite != null:
		return
	area(zone)
	flash(zone.card_effect, zone.center, zone.radius, null, true)


func draw_areas(canvas: Node2D) -> void:
	for cue in _cues:
		if cue.ground_area and _alive(cue) and (cue.zone == null or cue.zone.elapsed < cue.zone.duration):
			var center := cue.zone.center if cue.zone != null else cue.center
			GroundArea.draw_ring(canvas, canvas.to_local(center), cue.radius, Color("#ffd989"), 1.5)


func clear() -> void:
	for playback in _sprites:
		playback.image.hide()
		playback.image.queue_free()
	_sprites.clear()
	_cues.clear()
	for layer in _layers.values():
		layer.queue_redraw()


func advance(delta: float) -> void:
	for index in range(_sprites.size() - 1, -1, -1):
		var playback := _sprites[index]
		playback.age += delta
		if playback.age + 0.000001 >= playback.lifetime:
			playback.image.hide()
			playback.image.queue_free()
			_sprites.remove_at(index)
		else:
			_update_sprite(playback)
	if _cues.is_empty():
		return
	for index in range(_cues.size() - 1, -1, -1):
		var cue := _cues[index]
		cue.age += delta
		if not _alive(cue):
			_cues.remove_at(index)
		_layer(cue.rule.z_index).queue_redraw()


func _alive(cue: Cue) -> bool:
	if cue.linked:
		if not is_instance_valid(cue.hero) or not cue.hero.is_targetable():
			return false
		if cue.status != &"":
			return cue.hero.statuses.has(cue.status)
	if cue.zone != null:
		if cue.rule.visual == Visual.BLACK_HOLE and cue.rule.sprite != null:
			return cue.age < cue.zone.duration + cue.rule.area_fade_out
		return cue.zone.elapsed < cue.zone.duration - PersistentDamageAreas.EPSILON
	return cue.age < cue.rule.visual_duration


func _cue(rule: SoulCardEffect, radius: float) -> Cue:
	var cue := Cue.new()
	cue.rule = rule
	cue.radius = radius
	_cues.append(cue)
	return cue


func _layer(depth: int) -> Node2D:
	if not _layers.has(depth):
		var layer := Node2D.new()
		layer.visible = enabled
		layer.z_as_relative = false
		layer.z_index = depth
		layer.draw.connect(_draw_layer.bind(layer))
		add_child(layer)
		_layers[depth] = layer
	return _layers[depth]


func _draw_layer(layer: Node2D) -> void:
	for cue in _cues:
		if cue.rule.z_index != layer.z_index or not _alive(cue):
			continue
		var point := cue.zone.center if cue.zone != null else cue.center
		var center := layer.to_local(cue.hero.global_position if cue.linked else point)
		var rule := cue.rule
		var ink := rule.color
		var radius := cue.radius
		if rule.sprite != null:
			if rule.visual == Visual.FREEZE:
				var weight := _area_weight(cue.age, rule.visual_duration - rule.area_fade_out, rule)
				GroundArea.draw_ring(layer, center, radius, Color(ink, rule.opacity * weight), rule.outline)
			elif rule.visual == Visual.BLACK_HOLE and cue.zone != null:
				var weight := _area_weight(cue.age, cue.zone.duration, rule)
				GroundArea.draw_fill(layer, center, radius, Color(ink, rule.opacity * weight))
				var outline_alpha := minf(rule.opacity * 2.3, 1.0) * weight
				GroundArea.draw_ring(layer, center, radius, Color(ink.lightened(0.25), outline_alpha), rule.outline)
			continue
		var fading := cue.zone == null and cue.status == &""
		var phase := clampf(cue.age / rule.visual_duration, 0.0, 1.0) if fading else 0.0
		var alpha := rule.opacity * (1.0 - phase if fading else 1.0)
		match rule.visual:
			Visual.FREEZE:
				var fade := smoothstep(0.0, 0.12, cue.age)
				GroundArea.draw_ring(layer, center, radius, Color(ink, alpha * fade), rule.outline)
			Visual.LIGHTNING:
				var sky := center - Vector2(0, 260.0 * rule.visual_scale)
				layer.draw_line(sky, center, Color(ink, alpha), rule.outline * 4.0, true)
				layer.draw_line(sky, center, Color(Color.WHITE, alpha), rule.outline, true)
				GroundArea.draw_fill(layer, center, radius, Color(ink.lerp(Color.WHITE, 0.65), alpha * 0.42))
				GroundArea.draw_ring(layer, center, radius, Color(ink, alpha), rule.outline)
			Visual.FIRE, Visual.BLACK_HOLE, Visual.ARROWS:
				_draw_area(layer, cue, center, alpha)
			Visual.METEOR, Visual.SACRED:
				GroundArea.draw_fill(layer, center, radius, Color(ink, alpha * 0.28))
				GroundArea.draw_ring(layer, center, radius, Color(ink, alpha * 0.72), rule.outline)
				var expansion := lerpf(0.32, 1.0, ease(phase, 0.45)) * rule.visual_scale
				var edge := ink.lerp(Color.WHITE, 0.7) if rule.visual == Visual.SACRED else ink
				GroundArea.draw_ring(layer, center, radius * expansion, Color(edge, alpha), rule.outline)
			_:
				if cue.ground_area:
					GroundArea.draw_ring(layer, center, radius, Color(ink, alpha), rule.outline)
					continue
				var stretch := lerpf(0.65, 1.30, phase) if fading else 1.0
				_ring(layer, center, radius * stretch * rule.visual_scale, ink, alpha, rule.outline)
				if rule.visual == Visual.GUARDIAN:
					layer.draw_circle(center, radius * rule.visual_scale, Color(ink, alpha * 0.20))


func _area_weight(age: float, fade_out_start: float, rule: SoulCardEffect) -> float:
	var enter := smoothstep(0.0, rule.area_fade_in, age) if rule.area_fade_in > 0.0 else 1.0
	var exit := 1.0
	if rule.area_fade_out > 0.0:
		exit = 1.0 - smoothstep(fade_out_start, fade_out_start + rule.area_fade_out, age)
	return enter * exit


func _draw_area(layer: Node2D, cue: Cue, center: Vector2, alpha: float) -> void:
	var visual := cue.rule.visual
	var ink := cue.rule.color
	var radius := cue.radius
	GroundArea.draw_fill(layer, center, radius, Color(ink, alpha * (0.40 if cue.zone != null else 0.24)))
	GroundArea.draw_ring(layer, center, radius, Color(ink, alpha), cue.rule.outline)
	if visual == Visual.BLACK_HOLE:
		if cue.zone == null:
			GroundArea.draw_ring(layer, center, radius * 0.94, Color(ink.lightened(0.45), alpha), cue.rule.outline * 2.0)
			return
		var core := minf(cue.rule.pull_stop_radius, radius)
		layer.draw_circle(center, core, cue.rule.core_color)
		var wave := fmod(cue.age * 0.65, 1.0)
		for index in 3:
			var fraction := 1.0 - fmod(wave + index / 3.0, 1.0)
			GroundArea.draw_ring(layer, center, lerpf(core, radius, fraction), Color(ink, alpha * 0.83), cue.rule.outline)
		for index in 8:
			var radial: Vector2 = Vector2.from_angle(TAU * index / 8.0) * GroundArea.settings.axis_scale
			layer.draw_line(center + radial * radius * 0.76, center + radial * radius * 0.53,
				Color(ink, alpha * 0.55), cue.rule.outline, true)
	elif visual == Visual.ARROWS:
		for index in 9:
			var radial: Vector2 = Vector2.from_angle(index * 2.4) * GroundArea.settings.axis_scale
			var point := center + radial * radius * (0.29 + 0.07 * index)
			var fall := fmod(cue.age * 50.0 + index * 9.0, 20.0)
			point.y += fall - 10.0
			layer.draw_line(point - Vector2(4, 11) * cue.rule.visual_scale, point,
				Color(ink, alpha * 1.4), cue.rule.outline, true)
	elif cue.zone == null:
		GroundArea.draw_ring(layer, center, radius * 0.84, Color(ink.lerp(Color.YELLOW, 0.55), alpha), cue.rule.outline)


func _ring(layer: Node2D, center: Vector2, radius: float, color: Color, alpha: float, width: float) -> void:
	if radius > 0.0:
		layer.draw_arc(center, radius, 0.0, TAU, 48, Color(color, alpha), width, true)
