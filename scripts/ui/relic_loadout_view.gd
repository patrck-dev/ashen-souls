extends Control

signal closed

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const DISPLAY := preload("res://assets/runtime/ui/fonts/Cinzel.ttf")
const EMBER := Color("#efa16d")
const ICONS := {
	&"war": preload("res://data/mastery/icons/heroes_atk.tres"),
	&"protection": preload("res://data/mastery/icons/heroes_hp.tres"),
	&"sanctuary": preload("res://data/mastery/icons/tower_hp.tres"),
	&"arcane": preload("res://data/mastery/icons/heroes_reach.tres"),
	&"soul": preload("res://data/mastery/icons/offer_1.tres"),
}

var profile: SoulContractProfile
var selected: StringName
var _slots: Array[Button] = []
var _tiles: Dictionary[StringName, Button] = {}
var _grid := GridContainer.new()
var _count: Label
var _capacity: Label
var _icon: TextureRect
var _title: Label
var _specialty: Label
var _effect: Label
var _state: Label
var _notice: Label
var _action: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("#101011")
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	body.add_child(header)
	var back := Button.new()
	back.text = tr("P04_BACK")
	back.pressed.connect(closed.emit)
	header.add_child(back)
	var heading := _label(header, tr("P112_RELIC_TAB"), 30)
	heading.add_theme_font_override("font", DISPLAY)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_count = _label(header, "", 20)
	_count.autowrap_mode = TextServer.AUTOWRAP_OFF

	var loadout := _panel(body)
	_capacity = _label(loadout, "", 19)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	loadout.add_child(slots)
	for index in 4:
		var slot := _item_button(slots, 54)
		slot.pressed.connect(_select_slot.bind(index))
		_slots.append(slot)

	var split := HBoxContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	body.add_child(split)
	var collection := _panel(split)
	collection.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_label(collection, tr("P113_COLLECTION"), 22)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	collection.add_child(scroll)
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	for id in Catalog.ids():
		var tile := _item_button(_grid, 72)
		tile.toggle_mode = true
		tile.pressed.connect(_select.bind(id))
		_tiles[id] = tile
	scroll.resized.connect(_resize_grid)
	_resize_grid()

	var details := _panel(split)
	details.get_parent().custom_minimum_size.x = 290
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(52, 52)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_horizontal = SIZE_SHRINK_BEGIN
	details.add_child(_icon)
	_title = _label(details, "", 24)
	_title.add_theme_font_override("font", DISPLAY)
	_specialty = _label(details, "", 16)
	_specialty.add_theme_color_override("font_color", EMBER)
	_effect = _label(details, "", 19)
	_state = _label(details, "", 16)
	_action = Button.new()
	_action.pressed.connect(_change_equipment)
	details.add_child(_action)
	_notice = _label(details, "", 16)
	back.grab_focus()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _resize_grid() -> void:
	_grid.columns = clampi(floori((_grid.get_parent().size.x + 8.0) / 143.0), 1, 5)


func _refresh() -> void:
	var owned := profile.relic_collection()
	var equipped := profile.equipped_relics()
	var capacity := profile.relic_capacity()
	_count.text = tr("P113_COUNT") % [owned.size(), _tiles.size()]
	_capacity.text = tr("P113_LOADOUT") % [equipped.size(), capacity]
	for index in _slots.size():
		var slot := _slots[index]
		var id: StringName = equipped[index] if index < equipped.size() else &""
		slot.disabled = id.is_empty()
		slot.text = Catalog.localized(id, "name") if not id.is_empty() else 			tr("P112_RELIC_NONE" if index < capacity else "P113_LOCKED")
		slot.icon = _texture(id)
	for id in _tiles:
		var tile := _tiles[id]
		tile.text = "◆  " + Catalog.localized(id, "name") if id in equipped else 			(Catalog.localized(id, "name") if id in owned else tr("P113_UNKNOWN"))
		tile.icon = _texture(id) if id in owned else null
		tile.modulate = Color.WHITE if id in owned else Color("#aaa6a0")
		tile.tooltip_text = tr("P113_EQUIPPED") if id in equipped else tile.text
		tile.set_pressed_no_signal(id == selected)
	var known := selected in owned
	_icon.texture = _texture(selected) if known else null
	_icon.visible = known
	_title.text = Catalog.localized(selected, "name") if known else tr("P113_UNKNOWN" if not selected.is_empty() else "P113_SELECT")
	_specialty.text = tr("P113_" + String(Catalog.ENTRIES[selected].specialty).to_upper()) if known else ""
	_effect.text = Catalog.localized(selected, "description") if known else ""
	_action.visible = known
	var is_equipped := selected in equipped
	_action.text = tr("P113_REMOVE" if is_equipped else "P113_EQUIP")
	_action.disabled = not is_equipped and equipped.size() >= capacity
	_state.text = tr("P113_EQUIPPED" if is_equipped else ("P113_FULL" if _action.disabled else "P113_DISCOVERED")) if known else ""
	_notice.text = tr(profile.notice) if not profile.notice.is_empty() else ""


func _change_equipment() -> void:
	if selected not in profile.relic_collection():
		return
	var next := profile.equipped_relics()
	if selected in next:
		next.erase(selected)
	else:
		next.append(selected)
	profile.set_relic_equipment(next)
	_refresh()


func _select(id: StringName) -> void:
	selected = id
	_refresh()


func _select_slot(index: int) -> void:
	var equipped := profile.equipped_relics()
	if index < equipped.size():
		_select(equipped[index])


static func _texture(id: StringName) -> Texture2D:
	return ICONS[Catalog.ENTRIES[id].specialty] if not id.is_empty() else null


func _item_button(parent: Container, height: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(button)
	return button


func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _panel(parent: Container) -> VBoxContainer:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#19191a")
	style.border_color = Color("#524b46")
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	frame.add_child(body)
	return body
