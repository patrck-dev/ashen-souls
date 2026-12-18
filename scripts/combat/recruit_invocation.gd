extends Node2D
## Combat-clock driven recruitment. No contract sprite in the arena.
const SHEETS := [
	preload("res://assets/runtime/effects/summon-hero-common.png"),
	preload("res://assets/runtime/effects/summon-hero-rare.png"),
	preload("res://assets/runtime/effects/summon-hero-epic.png"),
]
const POOF := preload("res://assets/runtime/effects/summon-poof.png")
const FPS := 12.0
const TRIGGER := 3
var summon: Sprite2D
var puff: Sprite2D
var hero_sprite: Sprite2D
var original_z := 0
var elapsed := 0.0
var finished := false

func setup(tier: int, target: Sprite2D) -> void:
	hero_sprite = target
	original_z = target.z_index
	# Match the lobby effect proportions to the actual combat sprite.
	var factor := 0.55
	summon = _make(SHEETS[clampi(tier - 1, 0, 2)], 3, 3.0 * factor, -38.0 * factor, original_z - 1)
	puff = _make(POOF, 2, 5.0 * factor, -58.0 * factor, original_z + 1)
	puff.hide()

func _make(texture: Texture2D, rows: int, zoom: float, y: float, layer: int) -> Sprite2D:
	var effect := Sprite2D.new()
	effect.texture = texture
	effect.hframes = 8
	effect.vframes = rows
	effect.scale = Vector2.ONE * zoom
	effect.position.y = y
	effect.z_index = layer
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(effect)
	return effect

func advance(delta: float) -> bool:
	elapsed += delta
	var frame := floori(elapsed * FPS)
	var puff_frame := frame - TRIGGER
	summon.visible = frame < 24
	summon.frame = clampi(frame, 0, 23)
	puff.visible = puff_frame >= 0 and puff_frame < 9
	puff.frame = clampi(puff_frame, 0, 8)
	finished = frame >= 24
	return puff_frame >= TRIGGER
