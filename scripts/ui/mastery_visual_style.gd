extends RefCounted
## Mastery-only decorative textures. Rasterized once per state and reused.
## No new global Theme overrides or animation loops.
const DISPLAY := preload("res://assets/runtime/ui/fonts/Cinzel.ttf")
const SERIF := preload("res://assets/runtime/ui/fonts/Alegreya.ttf")
const GOLD := Color("#f5cd8b")
const PARCHMENT := Color("#e9dcc6")
const BRONZE := Color("#9c7950")
const MUTED := Color("#a19a91")
const EMBER := Color("#ffb76a")
static var _textures: Dictionary[String, Texture2D] = {}
static var _boxes: Dictionary[String, StyleBoxTexture] = {}


static func clear_cache() -> void:
	_boxes.clear()
	_textures.clear()


static func _texture(key: String, width: int, height: int, body: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [width, height, width, height, body]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		push_error("Mastery ornament SVG: " + key)
		return null
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	return texture


static func _box(key: String, texture: Texture2D, slice: float, margin: float) -> StyleBoxTexture:
	if _boxes.has(key):
		return _boxes[key]
	var box := StyleBoxTexture.new()
	box.texture = texture
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, slice)
		box.set_content_margin(side, margin)
	_boxes[key] = box
	return box


static func _gradients(light: String, middle: String, dark: String, fill_top: String, fill_bottom: String) -> String:
	return '<defs><linearGradient id="metal" x1="0" y1="0" x2="0.8" y2="1"><stop stop-color="%s"/><stop offset=".35" stop-color="%s"/><stop offset=".68" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><linearGradient id="fill" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [light, middle, dark, middle, fill_top, fill_bottom]


static func node_box(state: int, highlight: bool) -> StyleBoxTexture:
	var key := "node_%d_%d" % [state, int(highlight)]
	if _boxes.has(key):
		return _boxes[key]
	var light := "#e8c78d"
	var middle := "#a67c47"
	var dark := "#63452d"
	var top := "#2b2119"
	var bottom := "#111018"
	if state == 1:
		light = "#d6a098"
		middle = "#985c51"
		dark = "#5b3330"
		top = "#2a1b20"
	elif state == 2:
		light = "#9a9080"
		middle = "#655d54"
		dark = "#403d3b"
		top = "#222128"
	elif state == 3:
		light = "#fff0b7"
		middle = "#dda14e"
		dark = "#8b5125"
		top = "#3a2a1a"
	if highlight:
		light = "#fff4ce" if state != 1 else "#ffd1bc"
		middle = "#ffc568" if state != 1 else "#d68d75"
		dark = "#bd6329" if state != 1 else "#934d3b"
	var body := _gradients(light, middle, dark, top, bottom)
	var outline := "M19 5H45L59 19V45L45 59H19L5 45V19Z"
	var inner := "M21 10H43L54 21V43L43 54H21L10 43V21Z"
	if highlight:
		body += '<path d="%s" fill="none" stroke="#ff9e35" stroke-width="8" opacity=".17"/><path d="%s" fill="none" stroke="#ffc36c" stroke-width="5" opacity=".36"/>' % [outline, outline]
	body += '<path d="%s" fill="url(#fill)" stroke="#0b090b" stroke-width="4"/><path d="%s" fill="url(#fill)" stroke="url(#metal)" stroke-width="2.8"/><path d="%s" fill="none" stroke="url(#metal)" stroke-width=".9" opacity=".9"/>' % [outline, outline, inner]
	body += '<path d="M21 10L32 6L43 10M21 54L32 58L43 54" stroke="%s" stroke-width=".75" fill="none" opacity=".8"/><path d="M32 3L35 6L32 9L29 6Z" fill="%s"/>' % [middle, light]
	if state == 2:
		body += '<path d="M28 52V49a4 4 0 0 1 8 0v3" stroke="#b4a792" stroke-width="1.8" fill="none"/><rect x="26" y="51" width="12" height="10" rx="1.6" fill="#b4a792" stroke="#252126" stroke-width="1"/><path d="M32 54v4" stroke="#29232a" stroke-width="1.7"/>'
	elif state == 3:
		body += '<path d="M27 51H37L42 56L37 62H27L22 56Z" fill="#1c1510" stroke="#e9b75e" stroke-width="1.4"/><path d="M27 56l3 3 7-7" stroke="#ffe5a0" stroke-width="2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
	return _box(key, _texture(key, 64, 64, body), 0.0, 0.0)


static func frame_box(kind: String, state: String = "normal") -> StyleBoxTexture:
	var key := kind + "_" + state
	if _boxes.has(key):
		return _boxes[key]
	var active := state in ["active", "hover", "pressed"]
	var primary := kind == "action"
	var panel := kind == "panel"
	var light := "#d8bd85" if not active else "#fff0b6"
	var middle := "#987344" if not active else "#ffb65e"
	var dark := "#493825" if not active else "#9b4d23"
	var top := "#211e21" if not active else "#58341e"
	var bottom := "#100f16" if not active else "#23130f"
	if primary and state != "disabled":
		light = "#ffe6a1"
		middle = "#ed9b43"
		dark = "#8d4020"
		top = "#63301d" if state != "hover" else "#8c4822"
		bottom = "#321711" if state != "pressed" else "#201211"
	if state == "disabled":
		light = "#77716b"
		middle = "#504a46"
		dark = "#353136"
		top = "#252229"
		bottom = "#141219"
	if panel:
		top = "#1c191e"
		bottom = "#100f17"
	var h := 112 if panel else 52
	var body := _gradients(light, middle, dark, top, bottom)
	var outline := "M20 5H140Q142 15 155 20V%dQ142 %d 140 %dH20Q18 %d 5 %dV20Q18 15 20 5Z" % [h-20,h-15,h-5,h-15,h-20]
	var inside := "M23 9H137Q140 19 151 23V%dQ140 %d 137 %dH23Q20 %d 9 %dV23Q20 19 23 9Z" % [h-23,h-19,h-9,h-19,h-23]
	if active or (primary and state != "disabled"):
		body += '<path d="%s" fill="none" stroke="#ff9e43" stroke-width="8" opacity=".15"/><path d="%s" fill="none" stroke="#ffc36a" stroke-width="5" opacity=".27"/>' % [outline, outline]
	body += '<path d="%s" fill="url(#fill)" stroke="url(#metal)" stroke-width="%s"/><path d="%s" fill="none" stroke="url(#metal)" stroke-width=".9" opacity=".85"/>' % [outline, "2.4" if active or primary else "1.6", inside]
	body += '<path d="M20 3l3 3-3 3-3-3ZM140 3l3 3-3 3-3-3ZM20 %d l3 3-3 3-3-3ZM140 %d l3 3-3 3-3-3Z" fill="%s" stroke="%s" stroke-width=".7"/>' % [h-9,h-9,middle,light]
	if panel:
		body += '<path d="M13 25L25 13H43M117 13H135L147 25M13 87L25 99H43M117 99H135L147 87" fill="none" stroke="#8e6a40" stroke-width=".8" opacity=".6"/>'
	return _box(key, _texture(key, 160, h, body), 24.0 if panel else 20.0, 20.0 if panel else 4.0)


static func apply_button(button: Button, kind: String) -> void:
	button.flat = false
	button.add_theme_stylebox_override("normal", frame_box(kind))
	button.add_theme_stylebox_override("hover", frame_box(kind, "hover"))
	button.add_theme_stylebox_override("pressed", frame_box(kind, "active"))
	button.add_theme_stylebox_override("hover_pressed", frame_box(kind, "pressed"))
	button.add_theme_stylebox_override("disabled", frame_box(kind, "disabled"))
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_hover_color", Color("#fff2d1"))
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_hover_pressed_color", GOLD)
	button.add_theme_font_override("font", DISPLAY if kind == "action" else SERIF)
	button.add_theme_font_size_override("font_size", 21 if kind == "action" else 18)


static func sigil() -> Texture2D:
	var body := '<defs><radialGradient id="a"><stop stop-color="#bb7431" stop-opacity=".22"/><stop offset="1" stop-color="#a46528" stop-opacity="0"/></radialGradient></defs><circle cx="64" cy="64" r="64" fill="url(#a)"/><g fill="none" stroke="#b6864d"><circle cx="64" cy="64" r="42" opacity=".52"/><circle cx="64" cy="64" r="49" opacity=".24"/><path d="M64 8V22M64 106V120M8 64H22M106 64H120M64 15L113 64L64 113L15 64Z" opacity=".36"/><path d="M24 24l10 10m60 60 10 10M104 24L94 34M34 94l-10 10" opacity=".55"/></g><path d="M64 13l4 4-4 4-4-4ZM64 107l4 4-4 4-4-4Z" fill="#d5a460"/>'
	return _texture("sigil", 128, 128, body)


static func divider() -> Texture2D:
	var body := '<defs><linearGradient id="line"><stop stop-color="#997343" stop-opacity="0"/><stop offset=".46" stop-color="#b68e57" stop-opacity=".8"/><stop offset=".54" stop-color="#b68e57" stop-opacity=".8"/><stop offset="1" stop-color="#997343" stop-opacity="0"/></linearGradient></defs><path d="M0 5H75M85 5H160" stroke="url(#line)" stroke-width="1"/><path d="M80 1l4 4-4 4-4-4Z" fill="#171219" stroke="#c7a064" stroke-width="1"/><path d="M80 3l2 2-2 2-2-2Z" fill="#e5c186"/>'
	return _texture("divider", 160, 10, body)
