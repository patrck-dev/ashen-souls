extends PanelContainer

signal action_requested(slot: int)

const CREST := preload("res://scripts/ui/b01_display.gd")

var action: Button
var _description: Label

func configure(
		slot: int, tier: String, cost: int, artwork: Texture2D, accent: Color,
		available: bool, compact: bool
) -> void:
	theme_type_variation = &"InsetPanel" if compact else &"PanelContainer"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var layout: BoxContainer
	if compact:
		layout = HBoxContainer.new()
	else:
		layout = VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 8)
	add_child(layout)

	var emblem := CREST.new()
	emblem.image = artwork
	emblem.ink = accent
	emblem.pixel_scale = 3 if compact else 6
	emblem.custom_minimum_size = Vector2(108, 64) if compact else Vector2(0, 102)
	if not compact:
		emblem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(emblem)

	var detail := VBoxContainer.new()
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(detail)
	var name_label := Label.new()
	name_label.theme_type_variation = &"Heading"
	name_label.add_theme_color_override(&"font_color", accent)
	name_label.add_theme_font_size_override(&"font_size", 23)
	name_label.text = tier
	var description := Label.new()
	_description = description
	description.theme_type_variation = &"Muted"
	description.text = "Oferta %02d" % (slot + 1) if available else "Requer desbloqueio"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
	name_label.horizontal_alignment = description.horizontal_alignment
	detail.add_child(name_label)
	detail.add_child(description)

	action = Button.new()
	action.custom_minimum_size = Vector2(184, 40) if compact else Vector2(0, 40)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.pressed.connect(func() -> void: action_requested.emit(slot))
	layout.add_child(action)
	set_action(description.text, "Prévia · %d moedas" % cost if available else "Bloqueado · %d moedas" % cost,
		available, "Seleciona a oferta para comparação visual." if available else "Oferta bloqueada na composição inicial.")


func set_action(description: String, caption: String, enabled: bool, hint: String) -> void:
	_description.text = description
	action.text = caption
	action.disabled = not enabled
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	action.tooltip_text = hint
