extends "res://scripts/ui/mastery_atlas_canvas.gd"

const STEP: float = 100.0
var experimental_previous: Dictionary = {}
var _lock_badges: Dictionary = {}
var _gray_icons: Dictionary = {}
var _lock_texture: Texture2D
var _mystery_texture: Texture2D
var _visible_nodes: Dictionary = {}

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
			centers[id] = Vector2(110.0 + sector * 180.0, 120.0 + index * STEP)
			groups[id] = sector
			for chain: Array in chains:
				if id in chain:
					_chain_roots[id] = chain[0]
					break
			if index > 0:
				experimental_previous[id] = ordered[index - 1]
				edges.append([ordered[index - 1], id])
	atlas_size = Vector2(220.0 + float(SECTORS.size() - 1) * 180.0, 220.0 + float(longest - 1) * STEP)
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


func _mystery_icon() -> Texture2D:
	if _mystery_texture == null:
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><path d="M24 3L42 14V34L24 45L6 34V14Z" fill="#09090b" stroke="#625b55" stroke-width="2"/><path d="M19 17a5 5 0 1 1 8 4c-3 2-3 4-3 6M24 32v2" fill="none" stroke="#827a70" stroke-width="3" stroke-linecap="round"/></svg>')
		_mystery_texture = ImageTexture.create_from_image(image)
	return _mystery_texture


func refresh() -> void:
	if not is_node_ready():
		return
	super()
	_visible_nodes.clear()
	var frontier: Dictionary = {}
	for id: StringName in centers:
		var sector: int = groups[id]
		if not profile.mastery.global_tree.owns(id) and not frontier.has(sector):
			frontier[sector] = id
	for id: StringName in buttons:
		var button: Button = buttons[id]
		var owned: bool = profile.mastery.global_tree.owns(id)
		var current: bool = frontier.get(groups[id], &"") == id
		var previous: StringName = experimental_previous.get(id, &"")
		var teaser: bool = not previous.is_empty() and frontier.get(groups[id], &"") == previous
		var revealed: bool = owned or (current and experimental_available(id))
		var locked: bool = not revealed
		button.visible = owned or current or teaser
		_visible_nodes[id] = button.visible
		button.focus_mode = Control.FOCUS_ALL if revealed and button.visible else Control.FOCUS_NONE
		var state: int = purchase_state(id) if revealed else Purchase.LOCKED
		_purchase_states[id] = state
		_style_node(id)
		var source: Texture2D = icon_for(id)
		button.icon = source if owned else (_gray_icon(source) if revealed else _mystery_icon())
		var badge: TextureRect = _lock_badges[id]
		badge.visible = locked and button.visible
		var caption: String = ""
		if revealed:
			caption = tr("P092_" + id.to_upper()) + "\n" + tr("P092_" + id.to_upper() + "_EFFECT")
		button.tooltip_text = caption
		button.accessibility_name = caption
	var bottom: float = 220.0
	for id: StringName in centers:
		if _visible_nodes.get(id, false):
			var point: Vector2 = centers[id]
			bottom = maxf(bottom, point.y + 100.0)
	atlas_size.y = bottom
	board.size = atlas_size
	_place_board()
	board.queue_redraw()


func _node_at(local_point: Vector2) -> StringName:
	var id: StringName = super(local_point)
	if not id.is_empty() and purchase_state(id) == Purchase.LOCKED:
		return &""
	return id


func _select(id: StringName) -> void:
	if not buttons.has(id) or not buttons[id].visible or purchase_state(id) == Purchase.LOCKED:
		return
	super(id)


func _draw_links() -> void:
	for sector in SECTORS.size():
		var x: float = 110.0 + sector * 180.0
		board.draw_string(_display_font, Vector2(x - 85, 48), tr("P094_REGION_%d" % sector), HORIZONTAL_ALIGNMENT_CENTER, 170, 19, Look.GOLD)
	for edge in edges:
		if not _visible_nodes.get(edge[0], false) or not _visible_nodes.get(edge[1], false):
			continue
		var segment: PackedVector2Array = endpoints(edge)
		var active: bool = purchase_state(edge[0]) == Purchase.COMPLETE
		board.draw_line(segment[0], segment[1], Look.GOLD if active else Color(Look.BRONZE, 0.45), 3.0 if active else 2.0, true)
	if centers.has(focus_id) and _visible_nodes.get(focus_id, false) and purchase_state(focus_id) != Purchase.LOCKED:
		board.draw_arc(centers[focus_id], RADIUS + 5, 0, TAU, 40, Look.GOLD, 2.0, true)


func reset_view() -> void:
	_stop_zoom()
	# Fit the visible tree to the canvas, even when the Lobby mounts it hidden.
	# The inherited resize handler recalculates the base scale as layout settles.
	zoom = 1.0
	_target_zoom = zoom
	pan = Vector2.ZERO
	_place_board()


func icon_for(id: StringName) -> Texture2D:
	match id:
		&"offer_1", &"offer_3", &"offer_5", &"offer_7":
			return preload("res://data/ui/contract_rare_cinematic.tres")
		&"offer_2", &"offer_6":
			return preload("res://data/ui/contract_common_cinematic.tres")
		&"offer_4", &"offer_8":
			return preload("res://data/ui/contract_epic_cinematic.tres")
	return super(id)
