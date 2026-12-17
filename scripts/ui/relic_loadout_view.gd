extends "res://scripts/ui/cinematic_collection.gd"

signal equipment_changed

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const Icons := preload("res://scripts/ui/relic_icons.gd")
const Silhouette := preload("res://scripts/ui/hero_silhouette.gd")
const SPECIALTIES: Array[StringName] = [&"war", &"protection", &"sanctuary", &"arcane", &"soul"]
const SPECIALTY_COLORS := {
	&"war": Color("#c94e42"),
	&"protection": Color("#d6b34f"),
	&"sanctuary": Color("#429d85"),
	&"arcane": Color("#9864d8"),
	&"soul": Color("#499bcf"),
}

var profile: SoulContractProfile
var selected: StringName
var recent_id: StringName
var _slots: Array[Tile] = []
var _tiles: Dictionary[StringName, Tile] = {}
var _empty_slot_icon: Texture2D
var _locked_slot_icon: Texture2D
var _capacity: Label
var _icon: TextureRect
var _title: Label
var _specialty: Label
var _effect: Label
var _effect_panel: PanelContainer
var _state: Label
var _notice: Label
var _action: Button
var _slot_highlights: Array[Panel] = []
var _drag_id: StringName
var _drag_origin := -1
var _released_outside := false


func _ready() -> void:
	super()
	%Heading.text = &"P112_RELIC_TAB"
	%Utility.hide()
	tools.hide()
	_empty_slot_icon = _slot_symbol(false)
	_locked_slot_icon = _slot_symbol(true)

	# Keep the loadout fixed below the independently scrolling relic details.
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 12)
	%DetailFrame.add_child(right_column)
	var detail_scroll: ScrollContainer = %DetailScroll
	detail_scroll.reparent(right_column)
	detail_scroll.size_flags_vertical = SIZE_EXPAND_FILL

	var loadout := PanelContainer.new()
	loadout.theme_type_variation = &"Summary"
	right_column.add_child(loadout)
	var loadout_content := VBoxContainer.new()
	loadout_content.add_theme_constant_override("separation", 6)
	loadout.add_child(loadout_content)
	var heading := VBoxContainer.new()
	heading.theme_type_variation = &"Stack"
	loadout_content.add_child(heading)
	_label(heading, &"CINEMATIC_RELIC_LOADOUT", &"OfferTitle").autowrap_mode = TextServer.AUTOWRAP_OFF
	_capacity = _label(heading, "", &"Eyebrow")
	_capacity.autowrap_mode = TextServer.AUTOWRAP_OFF
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	loadout_content.add_child(row)
	for index in 4:
		var slot := _tile(row, _select_slot.bind(index))
		slot.custom_minimum_size = Vector2(56, 54)
		slot.toggle_mode = false
		_slots.append(slot)
		slot.set_drag_forwarding(_drag_slot.bind(index), _can_drop_slot.bind(index), _drop_slot.bind(index))
		var highlight := Panel.new()
		highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(0.86, 0.64, 0.30, 0.09)
		glow.border_color = Color("#e8bd69")
		glow.set_border_width_all(2)
		glow.shadow_color = Color(0.93, 0.67, 0.24, 0.55)
		glow.shadow_size = 3
		highlight.add_theme_stylebox_override("panel", glow)
		slot.add_child(highlight)
		highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		highlight.hide()
		_slot_highlights.append(highlight)

	_build_collection()

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(112, 112)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	detail.add_child(_icon)
	_title = _label(detail, "", &"SectionTitle")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_specialty = _label(detail, "", &"Eyebrow")
	_specialty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_effect_panel = PanelContainer.new()
	_effect_panel.theme_type_variation = &"Summary"
	detail.add_child(_effect_panel)
	var effect_margin := MarginContainer.new()
	effect_margin.add_theme_constant_override("margin_left", 6)
	effect_margin.add_theme_constant_override("margin_right", 6)
	effect_margin.add_theme_constant_override("margin_top", 8)
	effect_margin.add_theme_constant_override("margin_bottom", 8)
	_effect_panel.add_child(effect_margin)
	_effect = Label.new()
	_effect.theme_type_variation = &"Secondary"
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect.add_theme_constant_override("line_spacing", 4)
	effect_margin.add_child(_effect)

	# Actions remain above Equipped, outside the details scroll.
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	right_column.add_child(actions)
	right_column.move_child(actions, loadout.get_index())
	_state = _label(actions, "", &"AccentText")
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice = _label(actions, "", &"AccentText")
	_action = Button.new()
	_action.theme_type_variation = &"Primary"
	_action.custom_minimum_size.y = 43
	_action.pressed.connect(_change_equipment)
	actions.add_child(_action)
	_refresh()


func _build_collection() -> void:
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 8)
	for specialty: StringName in SPECIALTIES:
		var group := VBoxContainer.new()
		group.size_flags_horizontal = SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 3)
		grid.add_child(group)
		var accent: Color = SPECIALTY_COLORS[specialty]
		var caption := _label(group, "P113_" + specialty.to_upper(), &"OfferTitle")
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.add_theme_color_override("font_color", accent.lightened(0.16))
		caption.add_theme_font_size_override("font_size", 16)
		var row := GridContainer.new()
		row.columns = 4
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation", 6)
		group.add_child(row)
		for id in Catalog.ids():
			if Catalog.ENTRIES[id].specialty != specialty:
				continue
			var tile := _tile(row, _select.bind(id))
			tile.custom_minimum_size = Vector2(54, 56)
			var normal := tile.get_theme_stylebox("normal") as StyleBoxFlat
			if normal != null:
				var style := normal.duplicate() as StyleBoxFlat
				style.border_color = Color(accent, 0.65)
				style.bg_color = normal.bg_color.lerp(Color(accent, normal.bg_color.a), 0.07)
				tile.add_theme_stylebox_override("normal", style)
			_tiles[id] = tile
			tile.set_drag_forwarding(_drag_collection.bind(id), Callable(), Callable())


func _slot_symbol(locked: bool) -> Texture2D:
	# Generate once per Lobby; no external asset or per-frame processing.
	var shape := '<path d="M16 9v14M9 16h14" stroke="#c9c1b2" stroke-width="2.5" stroke-linecap="round"/>'
	if locked:
		shape = '<rect x="9" y="14" width="14" height="12" rx="2" fill="#aaa294"/><path d="M12 14v-4a4 4 0 0 1 8 0v4" fill="none" stroke="#aaa294" stroke-width="2.5"/><circle cx="16" cy="19" r="1.4" fill="#292725"/><path d="M16 20v2" stroke="#292725" stroke-width="1.4"/>'
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">%s</svg>' % shape
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)


func refresh_locale() -> void:
	_refresh()


func _refresh() -> void:
	var owned := profile.relic_collection()
	var equipped := profile.equipped_relics()
	var capacity := profile.relic_capacity()
	var positions := profile.relic_slots()
	%Summary.text = tr("P113_COUNT").format({"count": owned.size(), "total": _tiles.size()})
	_capacity.text = "%d / %d" % [equipped.size(), capacity]
	_capacity.accessibility_name = tr("P113_LOADOUT").format({"count": equipped.size(), "capacity": capacity})
	for index in _slots.size():
		var slot := _slots[index]
		var id: StringName = positions[index]
		slot.disabled = index >= capacity
		if id.is_empty() and not slot.disabled:
			slot.add_theme_stylebox_override("normal", slot.get_theme_stylebox("disabled"))
		else:
			slot.remove_theme_stylebox_override("normal")
		if not id.is_empty():
			slot.present(Icons.icon_for(id), Catalog.localized(id, "name"))
		elif index < capacity:
			slot.present(_empty_slot_icon, tr(&"SANCTUARY_EMPTY_SLOT"))
		else:
			slot.present(_locked_slot_icon, tr(&"P113_LOCKED"))
	for id in _tiles:
		var tile := _tiles[id]
		var known := id in owned
		var caption := Catalog.localized(id, "name") if known else tr(&"P113_UNKNOWN")
		tile.present(_collection_icon(id, known), caption)
		tile.set_pressed_no_signal(id == selected)
	_show_details(owned, equipped, capacity)


func _show_details(owned: Array[StringName], equipped: Array[StringName], capacity: int) -> void:
	var known := selected in owned
	var is_equipped := selected in equipped
	var full := not is_equipped and equipped.size() >= capacity
	_icon.texture = _collection_icon(selected, known)
	_icon.visible = _icon.texture != null
	_title.text = Catalog.localized(selected, "name") if known else tr("P113_UNKNOWN" if not selected.is_empty() else "P113_SELECT")
	_specialty.text = _specialty_name(Catalog.ENTRIES[selected].specialty) if known else ""
	_specialty.visible = known
	if known:
		var accent: Color = SPECIALTY_COLORS[Catalog.ENTRIES[selected].specialty]
		_specialty.add_theme_color_override("font_color", accent.lightened(0.16))
	_effect.text = Catalog.localized(selected, "description") if known else ""
	_effect_panel.visible = known
	_action.visible = known
	_action.text = tr("P113_REMOVE" if is_equipped else "P113_EQUIP")
	_action.disabled = full
	_state.visible = known and full
	_state.text = tr("P113_FULL") if _state.visible else ""
	_notice.visible = not profile.notice.is_empty()
	_notice.text = tr(profile.notice) if _notice.visible else ""


func _collection_icon(id: StringName, known: bool) -> Texture2D:
	if id.is_empty():
		return null
	var art := Icons.icon_for(id)
	if known:
		return art
	if art == null:
		return UNKNOWN
	var silhouette := Silhouette.shade(art)
	return silhouette if silhouette != null else UNKNOWN


func _specialty_name(specialty: StringName) -> String:
	return tr("P113_" + specialty.to_upper())


func _change_equipment() -> void:
	if _action.disabled or selected not in profile.relic_collection():
		return
	var next := profile.relic_slots()
	var index := next.find(selected)
	if index >= 0:
		next[index] = &""
	else:
		index = next.find(&"")
		if index < 0 or index >= profile.relic_capacity():
			return
		next[index] = selected
	_commit_slots(next)


func _commit_slots(next: Array[StringName]) -> void:
	if profile.set_relic_slots(next):
		equipment_changed.emit()
	_refresh()


func _drag_collection(_position: Vector2, id: StringName) -> Variant:
	if id not in profile.relic_collection():
		return null
	return _begin_drag(_tiles[id], id, -1)


func _drag_slot(_position: Vector2, index: int) -> Variant:
	if index >= profile.relic_capacity():
		return null
	var id: StringName = profile.relic_slots()[index]
	if id.is_empty():
		return null
	return _begin_drag(_slots[index], id, index)


func _begin_drag(source: Tile, id: StringName, origin: int) -> Variant:
	if profile.in_combat or not _drag_id.is_empty():
		return null
	var art := Icons.icon_for(id)
	if art == null:
		return null
	_drag_id = id
	_drag_origin = origin
	_released_outside = false
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = art
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(-28, -28)
	icon.size = Vector2(56, 56)
	preview.add_child(icon)
	source.set_drag_preview(preview)
	for index in _slot_highlights.size():
		_slot_highlights[index].visible = index < profile.relic_capacity()
	return {"relic": id, "view": get_instance_id(), "origin": origin}


func _can_drop_slot(_position: Vector2, data: Variant, index: int) -> bool:
	return (data is Dictionary and not _drag_id.is_empty()
		and data.get("view") == get_instance_id() and data.get("relic") == _drag_id
		and data.get("origin") == _drag_origin and index >= 0 and index < profile.relic_capacity()
		and _drag_id in profile.relic_collection() and not profile.in_combat)


func _drop_slot(position: Vector2, data: Variant, index: int) -> void:
	if not _can_drop_slot(position, data, index):
		return
	var next := profile.relic_slots()
	var previous := next.find(_drag_id)
	if previous == index:
		return
	if previous >= 0:
		next[previous] = &""
	# Replacing an occupied slot unequips its old relic, without a duplicate.
	next[index] = _drag_id
	selected = _drag_id
	_commit_slots(next)


func _input(event: InputEvent) -> void:
	if _drag_id.is_empty() or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		_released_outside = false
		get_viewport().set_input_as_handled()
		get_viewport().gui_cancel_drag()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var point := get_global_mouse_position()
		_released_outside = get_global_rect().has_point(point)
		for slot in _slots:
			if slot.get_global_rect().has_point(point):
				_released_outside = false
				break


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END or _drag_id.is_empty():
		return
	var id := _drag_id
	var origin := _drag_origin
	var remove := _released_outside and origin >= 0 and not get_viewport().gui_is_drag_successful()
	_drag_id = &""
	_drag_origin = -1
	_released_outside = false
	for highlight in _slot_highlights:
		highlight.hide()
	if remove and is_visible_in_tree():
		_unequip_dragged.call_deferred(id, origin)


func _unequip_dragged(id: StringName, origin: int) -> void:
	if not is_visible_in_tree():
		return
	var next := profile.relic_slots()
	if origin >= 0 and origin < next.size() and next[origin] == id:
		next[origin] = &""
		_commit_slots(next)


func _select(id: StringName) -> void:
	selected = id
	%DetailScroll.scroll_vertical = 0
	_refresh()


func _select_slot(index: int) -> void:
	var positions := profile.relic_slots()
	if index >= 0 and index < positions.size() and not positions[index].is_empty():
		_select(positions[index])
