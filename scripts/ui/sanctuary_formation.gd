extends Control

const TIER_COLORS: Array[Color] = [Color("#f7d898"), Color("#97c9ff"), Color("#dba6ff")]

class Recruit extends Node2D:
	var id: StringName
	var puppet := HeroAnimationPlayer.new()
	var caption := Label.new()
	var level := Label.new()
	var motion: Tween
	var summon := 0.0:
		set(value):
			summon = value
			queue_redraw()

	func present(config: HeroConfig, lobby_theme: Theme) -> void:
		id = config.id
		puppet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		puppet.setup(config)
		var frame := puppet.texture.get_image()
		var height := float(frame.get_used_rect().size.y) if frame != null else 0.0
		puppet.scale = Vector2.ONE * clampf(116.0 / maxf(1.0, height), 1.6, 4.0)
		add_child(puppet)
		caption.text = HeroConfig.name_key(id)
		caption.add_theme_color_override(&"font_color", TIER_COLORS[config.tier - 1])
		_place_label(caption, lobby_theme, 8.0, 18)
		level.text = &"SANCTUARY_RECRUIT_LEVEL"
		_place_label(level, lobby_theme, 29.0, 14)

	func _place_label(label: Label, lobby_theme: Theme, y: float, font_size: int) -> void:
		label.theme = lobby_theme
		label.theme_type_variation = &"OfferTitle"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(-82.0, y)
		label.size = Vector2(164.0, 23.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", font_size)
		label.add_theme_constant_override(&"outline_size", 6)
		label.add_theme_color_override(&"font_outline_color", Color("#110c0d"))
		add_child(label)

	func appear() -> void:
		modulate.a = 0.0
		puppet.position.y = 12.0
		summon = 1.0
		var effect := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		effect.tween_property(self, "modulate:a", 1.0, 0.26)
		effect.tween_property(puppet, "position:y", 0.0, 0.34)
		effect.tween_property(self, "summon", 0.0, 0.46)

	func _process(delta: float) -> void:
		puppet.tick(delta, false)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 41.0, Color(0.05, 0.025, 0.02, 0.54), true, -1.0, true)
		if summon > 0.0:
			draw_arc(Vector2.ZERO, lerpf(67.0, 33.0, summon), 0.0, TAU, 48,
				Color(1.0, 0.73, 0.33, summon), 3.0, true)


var _recruits: Array[Recruit] = []


func _ready() -> void:
	resized.connect(_place.bind(false))


func present(lineup: Array[HeroLoadout], animate: bool) -> void:
	var count := mini(lineup.size(), SoulContractProfile.TEAM_LIMIT)
	while _recruits.size() > count:
		var removed: Recruit = _recruits.pop_back()
		remove_child(removed)
		removed.queue_free()
	for index in count:
		var config := lineup[index].hero_class
		if index < _recruits.size():
			if _recruits[index].id == config.id:
				continue
			remove_child(_recruits[index])
			_recruits[index].queue_free()
		var recruit := Recruit.new()
		add_child(recruit)
		recruit.present(config, theme)
		if index == _recruits.size():
			_recruits.append(recruit)
		else:
			_recruits[index] = recruit
		recruit.position = _target(index, count)
		if animate:
			recruit.appear()
	_place(animate)


func _target(index: int, count: int) -> Vector2:
	var spacing := clampf(size.x * 0.139, 124.0, 190.0)
	return Vector2(size.x * 0.5 + (index - (count - 1) * 0.5) * spacing, size.y * 0.745)


func _place(animate: bool) -> void:
	for index in _recruits.size():
		var recruit := _recruits[index]
		var goal := _target(index, _recruits.size())
		if recruit.motion != null:
			recruit.motion.kill()
			recruit.motion = null
		if animate and recruit.position != goal:
			recruit.motion = recruit.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			recruit.motion.tween_property(recruit, "position", goal, 0.30)
		else:
			recruit.position = goal
