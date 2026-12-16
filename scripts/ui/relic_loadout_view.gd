extends "res://scripts/ui/cinematic_collection.gd"

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const ICONS := {
	&"war": preload("res://data/mastery/icons/heroes_atk.tres"),
	&"protection": preload("res://data/mastery/icons/heroes_hp.tres"),
	&"sanctuary": preload("res://data/mastery/icons/tower_hp.tres"),
	&"arcane": preload("res://data/mastery/icons/heroes_reach.tres"),
	&"soul": preload("res://data/mastery/icons/offer_1.tres"),
}
const EMPTY_SLOT := preload("res://assets/runtime/ui/cinematic/states/empty-slot.png")
const LOCKED_SLOT := preload("res://assets/runtime/ui/cinematic/states/locked-slot.png")
const EQUIPPED := preload("res://assets/runtime/ui/cinematic/states/equipped.png")
const SPECIALTIES: Array[StringName] = [&"", &"war", &"protection", &"sanctuary", &"arcane", &"soul"]

var profile: SoulContractProfile
var selected: StringName
var recent_id: StringName
var specialty_filter := 0
var _slots: Array[Tile] = []
var _tiles: Dictionary[StringName, Tile] = {}
var _filter := OptionButton.new()
var _capacity: Label
var _icon: TextureRect
var _title: Label
var _specialty: Label
var _effect: Label
var _state: Label
var _notice: Label
var _empty: Label
var _action: Button


func _ready() -> void:
	super()
	%Heading.text = &"P112_RELIC_TAB"
	%Utility.show()
	var loadout := PanelContainer.new()
	loadout.theme_type_variation = &"Summary"
	%Utility.add_child(loadout)
	var row := HBoxContainer.new()
	loadout.add_child(row)
	var heading := VBoxContainer.new()
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.theme_type_variation = &"Stack"
	row.add_child(heading)
	_label(heading, tr(&"CINEMATIC_RELIC_LOADOUT"), &"OfferTitle").autowrap_mode = TextServer.AUTOWRAP_OFF
	_capacity = _label(heading, "", &"Eyebrow")
	_capacity.autowrap_mode = TextServer.AUTOWRAP_OFF
	for index in 4:
		var slot := _tile(row, _select_slot.bind(index))
		slot.custom_minimum_size = Vector2(56, 54)
		slot.toggle_mode = false
		_slots.append(slot)

	var toolbar := HBoxContainer.new()
	tools.add_child(toolbar)
	var heading_collection := _label(toolbar, tr(&"P113_COLLECTION"), &"OfferTitle")
	heading_collection.size_flags_horizontal = SIZE_EXPAND_FILL
	heading_collection.autowrap_mode = TextServer.AUTOWRAP_OFF
	_filter.theme_type_variation = &"CinematicSelect"
	_filter.accessibility_name = tr(&"CINEMATIC_RELIC_FILTER")
	_filter.add_item(tr(&"P094_ALL"))
	for specialty in SPECIALTIES.slice(1):
		_filter.add_item(_specialty_name(specialty))
	toolbar.add_child(_filter)
	_filter.select(specialty_filter)
	_filter.item_selected.connect(_filter_specialty)
	_empty = _label(tools, tr(&"CINEMATIC_FILTER_EMPTY"))
	for id in Catalog.ids():
		_tiles[id] = _tile(grid, _select.bind(id))

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(112, 112)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	detail.add_child(_icon)
	_state = _label(detail, "", &"AccentText")
	_title = _label(detail, "", &"SectionTitle")
	_specialty = _label(detail, "", &"Eyebrow")
	detail.add_child(HSeparator.new())
	_effect = _label(detail, "")
	_action = Button.new()
	_action.theme_type_variation = &"Primary"
	_action.custom_minimum_size.y = 43
	_action.pressed.connect(_change_equipment)
	detail.add_child(_action)
	_notice = _label(detail, "", &"AccentText")
	_refresh()


func _refresh() -> void:
	var owned := profile.relic_collection()
	var equipped := profile.equipped_relics()
	var capacity := profile.relic_capacity()
	%Summary.text = tr("P113_COUNT").format({"count": owned.size(), "total": _tiles.size()})
	_capacity.text = "%d / %d" % [equipped.size(), capacity]
	_capacity.accessibility_name = tr("P113_LOADOUT").format({"count": equipped.size(), "capacity": capacity})
	for index in _slots.size():
		var slot := _slots[index]
		var id: StringName = equipped[index] if index < equipped.size() else &""
		slot.disabled = id.is_empty()
		if not id.is_empty():
			slot.present(icon_for(id), Catalog.localized(id, "name") + " · " + tr(&"P113_EQUIPPED"), EQUIPPED)
		elif index < capacity:
			slot.present(EMPTY_SLOT, tr(&"SANCTUARY_EMPTY_SLOT"))
		else:
			slot.present(LOCKED_SLOT, tr(&"P113_LOCKED"))
	var specialty := SPECIALTIES[specialty_filter]
	var visible_count := 0
	for id in _tiles:
		var tile := _tiles[id]
		var known := id in owned
		var is_equipped := id in equipped
		var is_recent := known and id == recent_id
		tile.visible = specialty.is_empty() or (known and Catalog.ENTRIES[id].specialty == specialty)
		visible_count += int(tile.visible)
		var caption := Catalog.localized(id, "name") if known else tr(&"P113_UNKNOWN")
		if is_equipped:
			caption += " · " + tr(&"P113_EQUIPPED")
		if is_recent:
			caption += " · " + tr(&"CINEMATIC_NEW_DISCOVERY")
		tile.present(icon_for(id) if known else UNKNOWN, caption, EQUIPPED if is_equipped else null,
			NEW if is_recent else null)
		tile.set_pressed_no_signal(id == selected)
	_empty.visible = visible_count == 0
	_show_details(owned, equipped, capacity)


func _show_details(owned: Array[StringName], equipped: Array[StringName], capacity: int) -> void:
	var known := selected in owned
	var is_equipped := selected in equipped
	var full := not is_equipped and equipped.size() >= capacity
	_icon.texture = icon_for(selected) if known else (UNKNOWN if not selected.is_empty() else null)
	_icon.visible = _icon.texture != null
	_title.text = Catalog.localized(selected, "name") if known else tr("P113_UNKNOWN" if not selected.is_empty() else "P113_SELECT")
	_specialty.text = _specialty_name(Catalog.ENTRIES[selected].specialty) if known else ""
	_specialty.visible = known
	_effect.text = Catalog.localized(selected, "description") if known else ""
	_effect.visible = known
	_action.visible = known
	_action.text = tr("P113_REMOVE" if is_equipped else "P113_EQUIP")
	_action.disabled = full
	var statuses := PackedStringArray()
	if known:
		statuses.append(tr("P113_EQUIPPED" if is_equipped else "P113_DISCOVERED"))
		if selected == recent_id:
			statuses.append(tr(&"CINEMATIC_NEW_DISCOVERY"))
		if full:
			statuses.append(tr(&"P113_FULL"))
	_state.visible = not statuses.is_empty()
	_state.text = " · ".join(statuses)
	_notice.visible = not profile.notice.is_empty()
	_notice.text = tr(profile.notice) if _notice.visible else ""


func _specialty_name(specialty: StringName) -> String:
	return tr("P113_" + specialty.to_upper())


func _filter_specialty(index: int) -> void:
	specialty_filter = index
	var specialty := SPECIALTIES[index]
	if not specialty.is_empty() and not selected.is_empty():
		if selected not in profile.relic_collection() or Catalog.ENTRIES[selected].specialty != specialty:
			selected = &""
	%GridScroll.scroll_vertical = 0
	_refresh()


func _change_equipment() -> void:
	if _action.disabled or selected not in profile.relic_collection():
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
	%DetailScroll.scroll_vertical = 0
	_refresh()


func _select_slot(index: int) -> void:
	var equipped := profile.equipped_relics()
	if index < equipped.size():
		var id := equipped[index]
		if not _tiles[id].visible:
			specialty_filter = 0
			_filter.select(0)
		_select(id)


static func icon_for(id: StringName) -> Texture2D:
	if not Catalog.ENTRIES.has(id):
		return null
	var specialty: StringName = Catalog.ENTRIES[id].specialty
	var path := "res://assets/runtime/ui/relics/%s/%s.png" % [specialty, String(id).replace("_", "-")]
	if ResourceLoader.exists(path, "Texture2D"):
		var texture := load(path) as Texture2D
		if texture != null:
			return texture
	return ICONS[specialty]
