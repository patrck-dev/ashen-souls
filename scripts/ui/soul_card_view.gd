class_name SoulCardView
extends BaseButton

const FRONT := preload("res://assets/runtime/cards/card_front.png")
const BACK := preload("res://assets/runtime/cards/card_back.png")
const TITLE_FONT := preload("res://assets/runtime/ui/fonts/Cinzel.ttf")
const PIXEL_ART := preload("res://scripts/ui/card_pixel_art.gdshader")
const BODY_FONT := preload("res://assets/runtime/ui/fonts/Alegreya.ttf")

var card: int
var glow: float = 0.0:
	set(value):
		glow = value
		if is_instance_valid(_highlight):
			_highlight.modulate.a = glow
var _style: SoulCardStyle
var _face: Control
var _back: TextureRect
var _highlight: Panel
var _title: RichTextLabel
var _description: RichTextLabel
var _detail: Label
var _tag: Label


func setup(id: int, choices: SoulChoices, style: SoulCardStyle) -> void:
	card = id
	_style = style
	size = style.face_size()
	pivot_offset = size * 0.5
	set_interactive(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face = Control.new()
	_face.size = size
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)
	_back = _texture(self, BACK, Rect2(Vector2.ZERO, size))
	# Draw a filled light surface before the artwork, independent of its PNG alpha.
	_highlight = Panel.new()
	_highlight.size = size
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rim := StyleBoxFlat.new()
	rim.draw_center = true
	rim.bg_color = Color("#e1a7467d")
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(11)
	rim.border_color = Color("#e9b669")
	rim.shadow_color = Color("#e1a7467d")
	rim.shadow_size = 10
	_highlight.add_theme_stylebox_override(&"panel", rim)
	_highlight.modulate.a = 0.0
	_face.add_child(_highlight)
	_texture(_face, FRONT, Rect2(Vector2.ZERO, size))

	_title = RichTextLabel.new()
	_title.bbcode_enabled = true
	_title.scroll_active = false
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override(&"normal_font", TITLE_FONT)
	_title.add_theme_color_override(&"default_color", Color("#f5deb0"))
	var title_rect := _region(style.title_region)
	_title.position = title_rect.position
	_title.size = title_rect.size
	_face.add_child(_title)
	var art_rect := _region(style.illustration_region)
	var art_size := art_rect.size * style.illustration_scale
	var art := _texture(_face, SoulCardContent.art_for(card),
		Rect2(art_rect.get_center() - art_size * 0.5 + style.illustration_offset, art_size))
	_filter_pixel_art(art)

	var text_rect := _region(style.description_region)
	var details := SoulCardContent.detail_for(card, choices)
	var foot_height := float(style.tag_font_size + 4) if not details.is_empty() else 0.0
	_description = RichTextLabel.new()
	_description.bbcode_enabled = true
	_description.scroll_active = false
	_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_description.add_theme_font_override(&"normal_font", BODY_FONT)
	_description.add_theme_font_size_override(&"normal_font_size", style.body_font_size)
	_description.add_theme_color_override(&"default_color", Color("#f0e6d4"))
	_description.position = text_rect.position
	_description.size = text_rect.size - Vector2(0, foot_height)
	_face.add_child(_description)
	_detail = _label(_face, Rect2(Vector2(text_rect.position.x, text_rect.end.y - foot_height),
		Vector2(text_rect.size.x, foot_height)), BODY_FONT, style.tag_font_size - 1, Color("#cabbab"))

	var category := SoulChoices.category_of(card)
	var color := style.category_colors[category]
	if category == SoulChoices.Category.CONTRACT:
		color = style.contract_colors[card - SoulChoices.Card.COMMON]
	var region := _region(style.tag_region)
	var tag_row := HBoxContainer.new()
	tag_row.position = region.position
	tag_row.size = region.size
	tag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_theme_constant_override(&"separation", 6)
	_face.add_child(tag_row)
	var icon := _texture(tag_row, SoulCardContent.TAG_ICONS[category], Rect2())
	_filter_pixel_art(icon)
	icon.custom_minimum_size = Vector2.ONE * style.tag_font_size
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = color
	_tag = _label(tag_row, Rect2(), BODY_FONT, style.tag_font_size, color)
	_tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	refresh(choices)
	show_front(false)


func refresh(choices: SoulChoices) -> void:
	_title.add_theme_font_size_override(&"normal_font_size", _style.title_font_size)
	_title.size = _region(_style.title_region).size
	_title.text = SoulCardContent.title_markup_for(card)
	var font_size := _style.title_font_size
	while font_size > 10 and _title.get_content_height() > _title.size.y:
		font_size -= 1
		_title.add_theme_font_size_override(&"normal_font_size", font_size)
	_description.text = SoulCardContent.description_for(card, choices, _style.emphasis_color)
	font_size = _style.body_font_size
	_description.add_theme_font_size_override(&"normal_font_size", font_size)
	while font_size > 11 and _description.get_content_height() > _description.size.y:
		font_size -= 1
		_description.add_theme_font_size_override(&"normal_font_size", font_size)
	_detail.text = SoulCardContent.detail_for(card, choices)
	_tag.text = tr(SoulCardContent.TAGS[SoulChoices.category_of(card)])


func set_interactive(enabled: bool) -> void:
	disabled = not enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func show_front(front: bool) -> void:
	_face.visible = front
	_back.visible = not front


func burn() -> void:
	var effect := AshenBurn.new()
	add_child(effect)
	effect.capture(_face, _style)


func _region(ratio: Rect2) -> Rect2:
	var inside := size - _style.inner_margin * 2.0
	return Rect2(_style.inner_margin + ratio.position * inside, ratio.size * inside)


func _texture(parent: Control, image: Texture2D, rect: Rect2) -> TextureRect:
	var item := TextureRect.new()
	item.texture = image
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.position = rect.position
	item.size = rect.size
	parent.add_child(item)
	return item


func _filter_pixel_art(image: TextureRect) -> void:
	var pixel_material := ShaderMaterial.new()
	pixel_material.shader = PIXEL_ART
	var atlas_texture := image.texture as AtlasTexture
	if atlas_texture != null:
		var atlas_size := atlas_texture.atlas.get_size()
		var region := atlas_texture.region
		var lower := region.position / atlas_size
		var upper := region.end / atlas_size
		pixel_material.set_shader_parameter(&"source_bounds", Vector4(lower.x, lower.y, upper.x, upper.y))
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.material = pixel_material


func _label(parent: Control, rect: Rect2, font: Font, font_size: int, tint: Color) -> Label:
	var item := Label.new()
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override(&"font", font)
	item.add_theme_font_size_override(&"font_size", font_size)
	item.add_theme_color_override(&"font_color", tint)
	item.position = rect.position
	item.size = rect.size
	parent.add_child(item)
	return item
