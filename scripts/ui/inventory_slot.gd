class_name InventorySlot
extends Button

const COIN := preload("res://assets/runtime/ui/roguelike-rpg-pack/coin.png")

var portrait := TextureRect.new()
var heading := Label.new()
var caption := Label.new()
var price_icon := TextureRect.new()


func _ready() -> void:
	theme_type_variation = &"PackCard"
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(90, 79)
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_theme_constant_override(&"separation", 0)
	add_child(body)
	_setup_icon(portrait, 36)
	portrait.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(portrait)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override(&"font_size", 15)
	body.add_child(heading)
	var detail := HBoxContainer.new()
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override(&"separation", 3)
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(detail)
	_setup_icon(price_icon, 12)
	price_icon.texture = COIN
	price_icon.hide()
	detail.add_child(price_icon)
	caption.add_theme_font_size_override(&"font_size", 14)
	detail.add_child(caption)


func _setup_icon(texture_view: TextureRect, extent: int) -> void:
	texture_view.custom_minimum_size = Vector2(extent, extent)
	texture_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_view.mouse_filter = MOUSE_FILTER_IGNORE
