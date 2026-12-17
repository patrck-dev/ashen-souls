extends "res://scripts/ui/mastery_atlas_canvas.gd"

const STEP: float = 100.0
var experimental_previous: Dictionary = {}
var _lock_badges: Dictionary = {}
var _gray_icons: Dictionary = {}
var _lock_texture: Texture2D

func build_layout() -> void:
	centers.clear()
	edges.clear()
	groups.clear()
	_chain_roots.clear()
	_row_origins.clear()
	experimental_previous.clear()
	var longest: int = 0
	for sector in SECTORS.size():
		var chains: Array = []
		var depth: int = 0
		for first: StringName in SECTORS[sector]:
			var chain: Array[StringName] = stages(first)
			chains.append(chain)
			depth = maxi(depth, chain.size())
		var ordered: Array[StringName] = []
		for rank in range(depth):
			for chain: Array in chains:
				if rank < chain.size():
					ordered.append(chain[rank])
		longest = maxi(longest, ordered.size())
		for index in ordered.size():
			var id: StringName = ordered[index]
			centers[id] = Vector2(110.0 + index * STEP, 100.0 + sector * 140.0)
			groups[id] = sector
			for chain: Array in chains:
				if id in chain:
					_chain_roots[id] = chain[0]
					break
			if index > 0:
				experimental_previous[id] = ordered[index - 1]
				edges.append([ordered[index - 1], id])
	atlas_size = Vector2(220.0 + float(longest - 1) * STEP, 200.0 + float(SECTORS.size() - 1) * 140.0)
	board.size = atlas_size


func experimental_available(id: StringName) -> bool:
	if not profile.mastery.global_tree.available(id):
		return false
	if experimental_previous.has(id):
		return profile.mastery.global_tree.owns(experimental_previous[id])
	return true


func _make_node(id: StringName) -> void:
	super(id)
	var button: Button = buttons[id]
	button.text = ""
	button.icon = icon_for(id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 38)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var price: Label = ranks[id]
	price.get_parent().hide()
	if _lock_texture == null:
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><circle cx="16" cy="16" r="15" fill="#161419" stroke="#c6c1b9"/><path d="M11 14V10a5 5 0 0 1 10 0v4" fill="none" stroke="#f4eee4" stroke-width="2.5"/><rect x="8" y="13" width="16" height="12" rx="2" fill="#f4eee4"/><circle cx="16" cy="18" r="2" fill="#161419"/><path d="M16 18v4" stroke="#161419" stroke-width="2"/></svg>')
		_lock_texture = ImageTexture.create_from_image(image)
	var badge := TextureRect.new()
	badge.texture = _lock_texture
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.position = Vector2(RADIUS * 2.0 - 23.0, RADIUS * 2.0 - 23.0)
	badge.size = Vector2(27, 27)
	badge.z_index = 2
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_child(badge)
	_lock_badges[id] = badge
	badge.hide()


func _gray_icon(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	if _gray_icons.has(source):
		return _gray_icons[source]
	var image: Image = source.get_image()
	if image == null or image.is_empty():
		return source
	if image.is_compressed():
		if image.decompress() != OK:
			return source
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			var gray: float = pixel.get_luminance()
			image.set_pixel(x, y, Color(gray, gray, gray, pixel.a))
	var texture: Texture2D = ImageTexture.create_from_image(image)
	_gray_icons[source] = texture
	return texture


func refresh() -> void:
	super()
	for id: StringName in buttons:
		var button: Button = buttons[id]
		var state: int = purchase_state(id)
		if not profile.mastery.global_tree.owns(id) and not experimental_available(id):
			state = Purchase.LOCKED
			_purchase_states[id] = state
			_style_node(id)
		button.modulate = Color.WHITE
		var locked: bool = state == Purchase.LOCKED
		var source: Texture2D = icon_for(id)
		button.icon = _gray_icon(source) if locked else source
		var badge: TextureRect = _lock_badges[id]
		badge.visible = locked
		var caption: String = tr("P092_" + id.to_upper())
		if state != Purchase.LOCKED:
			caption += "\n" + tr("P092_" + id.to_upper() + "_EFFECT")
		button.tooltip_text = caption


func _draw_links() -> void:
	for sector in SECTORS.size():
		var y: float = 100.0 + sector * 140.0
		board.draw_rect(Rect2(32, y - 57, atlas_size.x - 64, 114), Color(0.07, 0.06, 0.05, 0.65))
		board.draw_string(_display_font, Vector2(48, y - 38), tr("P094_REGION_%d" % sector), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.GOLD)
	for edge in edges:
		var segment: PackedVector2Array = endpoints(edge)
		var active: bool = purchase_state(edge[0]) == Purchase.COMPLETE
		board.draw_line(segment[0], segment[1], Look.GOLD if active else Color(Look.BRONZE, 0.45), 3.0 if active else 2.0, true)
	if centers.has(focus_id):
		board.draw_arc(centers[focus_id], RADIUS + 5, 0, TAU, 40, Look.GOLD, 2.0, true)


func reset_view() -> void:
	_stop_zoom()
	zoom = 1.0
	_target_zoom = zoom
	pan = Vector2.ZERO
	_place_board()
