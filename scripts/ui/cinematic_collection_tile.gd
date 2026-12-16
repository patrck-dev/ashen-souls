extends Button

@onready var _badge: TextureRect = $Badge
@onready var _new_badge: TextureRect = $New


func present(art: Texture2D, caption: String, badge: Texture2D = null, novelty: Texture2D = null) -> void:
	icon = art
	tooltip_text = caption
	accessibility_name = caption
	_badge.texture = badge
	_new_badge.texture = novelty
