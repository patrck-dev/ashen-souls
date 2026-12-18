extends Control

const TIER_COLORS: Array[Color] = [Color("#f7d898"), Color("#97c9ff"), Color("#dba6ff")]

const SUMMON_SHEETS: Array[Texture2D] = [
	preload("res://assets/runtime/effects/summon-hero-common.png"),
	preload("res://assets/runtime/effects/summon-hero-rare.png"),
	preload("res://assets/runtime/effects/summon-hero-epic.png"),
]
const POOF := preload("res://assets/runtime/effects/summon-poof.png")
const SUMMON_FPS := 12.0
const POOF_FPS := 12.0
const TRIGGER_FRAME := 3 # Frame 4, zero-based.

class Recruit extends Node2D:
	var id: StringName
	var puppet := HeroAnimationPlayer.new()
	var caption := Label.new()
	var level := Label.new()
	var motion: Tween
	var contract: Sprite2D
	var summon_fx: Sprite2D
	var poof_fx: Sprite2D
	var elapsed := 0.0
	var invoking := false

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

	func appear(contract_icon: Texture2D, contract_tier: int) -> void:
		puppet.hide()
		puppet.z_index = 2
		caption.hide()
		level.hide()
		contract = Sprite2D.new()
		contract.texture = contract_icon
		contract.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		contract.position = Vector2(0, -58)
		contract.scale = Vector2.ONE * (64.0 / maxf(1.0, contract_icon.get_height()))
		add_child(contract)
		summon_fx = _effect(SUMMON_SHEETS[contract_tier], 8, 3, 3.0, 1)
		summon_fx.position.y = -38.0
		poof_fx = _effect(POOF, 8, 2, 5.0, 3)
		poof_fx.hide()
		invoking = true

	func _effect(sheet: Texture2D, columns: int, rows: int, zoom: float, layer: int) -> Sprite2D:
		var sprite := Sprite2D.new()
		sprite.texture = sheet
		sprite.hframes = columns
		sprite.vframes = rows
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.scale = Vector2.ONE * zoom
		sprite.position = Vector2(0, -58)
		sprite.z_index = layer
		add_child(sprite)
		return sprite

	func _process(delta: float) -> void:
		if invoking:
			_advance_invocation(delta)
		if puppet.visible:
			puppet.tick(delta, false)

	func _advance_invocation(delta: float) -> void:
		elapsed += delta
		var summon_frame := floori(elapsed * SUMMON_FPS)
		var puff_time := elapsed - float(TRIGGER_FRAME) / SUMMON_FPS
		if summon_frame >= TRIGGER_FRAME:
			if is_instance_valid(contract):
				contract.queue_free()
				contract = null
			var puff_frame := maxi(0, floori(puff_time * POOF_FPS))
			if puff_frame >= TRIGGER_FRAME:
				puppet.show()
				caption.show()
				level.show()
			if puff_frame < 9:
				poof_fx.show()
				poof_fx.frame = puff_frame
			else:
				poof_fx.hide()
		if summon_frame < 24:
			summon_fx.frame = summon_frame
		else:
			summon_fx.hide()
		if summon_frame >= 24 and puff_time >= 9.0 / POOF_FPS:
			summon_fx.queue_free()
			poof_fx.queue_free()
			puppet.z_index = 0
			invoking = false

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 41.0, Color(0.05, 0.025, 0.02, 0.54), true, -1.0, true)


var _recruits: Array[Recruit] = []


func _ready() -> void:
	resized.connect(_place.bind(false))


func present(lineup: Array[HeroLoadout], animate: bool, contract_icon: Texture2D = null, contract_tier := -1) -> void:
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
		if animate and contract_icon != null and contract_tier >= 0 and contract_tier < SUMMON_SHEETS.size():
			recruit.appear(contract_icon, contract_tier)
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
