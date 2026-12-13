extends Control

const BRONZE := preload("res://data/ui/b01_bronze.tres")
const IRON := preload("res://data/ui/b01_iron.tres")
const OFFER := preload("res://scenes/ui/b01_offer.tscn")
const DISPLAY := preload("res://scripts/ui/b01_display.gd")
const COIN := preload("res://assets/runtime/ui/roguelike-rpg-pack/coin.png")
const CRYSTAL := preload("res://assets/runtime/crystal/blue.png")
const TOWER := preload("res://assets/runtime/tower/sprite.png")
const KNIGHT := preload("res://data/heroes/knight_portrait.tres")
const PIXEL_CURSOR := preload("res://scripts/ui/pixel_cursor.gd")
const CHESTS: Array[Texture2D] = [
	preload("res://assets/runtime/ui/roguelike-rpg-pack/common.png"),
	preload("res://assets/runtime/ui/roguelike-rpg-pack/rare.png"),
	preload("res://assets/runtime/ui/roguelike-rpg-pack/epic.png"),
]
const TIERS: Array[String] = ["Common", "Rare", "Epic"]
const COSTS: Array[int] = [3, 5, 7]
const TIER_INKS: Array[Color] = [Color("#ead5ac"), Color("#a4cae4"), Color("#d9b3e0")]

var _iron := false
var _formation := false
var _status: Label
var _prep_title: Label
var _prep_detail: Label
var _prep_button: Button
var _reserved_icon: TextureRect
var _reserved_label: Label
var _switch_button: Button
var _layout: MarginContainer
var _background: Control
var _notice := "Prévia visual · ofertas ilustrativas"


func _ready() -> void:
	PIXEL_CURSOR.apply()
	_build()


func _exit_tree() -> void:
	PIXEL_CURSOR.restore()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: _show_theme(false)
		KEY_2: _show_theme(true)
		_: return
	get_viewport().set_input_as_handled()


func _show_theme(iron: bool) -> void:
	if _iron == iron:
		return
	_iron = iron
	_build()
	_switch_button.grab_focus()


func _build() -> void:
	theme = IRON if _iron else BRONZE
	if _layout:
		remove_child(_layout)
		_layout.queue_free()
		remove_child(_background)
		_background.queue_free()

	var vault := DISPLAY.new()
	vault.architecture = true
	vault.iron = _iron
	add_child(vault)
	vault.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background = vault
	_layout = MarginContainer.new()
	add_child(_layout)
	_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [&"left", &"right"]:
		_layout.add_theme_constant_override(StringName("margin_" + side), 34)
	for side in [&"top", &"bottom"]:
		_layout.add_theme_constant_override(StringName("margin_" + side), 23)

	var page := _box(_layout, true, 8)
	var header := _box(page, false, 12)
	var signature := _box(header, true, 0)
	signature.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(signature, "ASHEN SOULS", 27, &"Heading")
	_label(signature, "A  /  VITRINE DE BRONZE" if not _iron else "B  /  ARSENAL DE FERRO", 13, &"Caption")
	var mastery := _button(header, "Mastery Tree", "A árvore será demonstrada em uma entrega futura.")
	mastery.disabled = true
	mastery.mouse_default_cursor_shape = Control.CURSOR_ARROW
	mastery.custom_minimum_size.x = 144
	_resource(header, "Moedas", "5 / 5", COIN, "Exemplo de saldo e capacidade da loja.")
	_resource(header, "Maestria", "0", CRYSTAL, "Exemplo de cristais de maestria.")
	_switch_button = _button(header, "Ver bronze  [1]" if _iron else "Ver ferro  [2]", "Alterna a direção visual.")
	_switch_button.custom_minimum_size.x = 155
	_switch_button.pressed.connect(func() -> void: _show_theme(not _iron))

	var title_row := _box(page, false, 16)
	var title := _label(title_row, "Loja de pacotes", 37, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var summary := _label(title_row, "2 ofertas disponíveis", 18, &"Muted")
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = theme.get_color(&"rule_color", &"Label")
	rule.custom_minimum_size.y = 2
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rule)

	if _iron:
		var columns := _box(page, false, 16)
		columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var ledger := _panel(columns, &"FramedPanel")
		ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stack := _box(ledger, true, 8)
		_add_offers(stack, true)
		var preparation := _panel(columns, &"FramedPanel")
		preparation.custom_minimum_size.x = 360
		_build_preparation(preparation)
	else:
		var shelf := _box(page, false, 12)
		shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_add_offers(shelf, false)
		var preparation := _panel(page, &"FramedPanel")
		_build_preparation(preparation)

	var footer := _box(page, false, 10)
	_status = _label(footer, _notice, 16, &"Muted")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(footer, "1 / 2  Alternativas     Tab  Foco     F11  Tela cheia", 16, &"Muted")


func _add_offers(parent: Container, compact: bool) -> void:
	var tier_by_slot: Array[int] = [0, 0, 1, 2]
	for slot in tier_by_slot.size():
		var tier := tier_by_slot[slot]
		var offer := OFFER.instantiate()
		parent.add_child(offer)
		offer.configure(slot, TIERS[tier], COSTS[tier], CHESTS[tier], TIER_INKS[tier], tier == 0, compact)
		offer.action_requested.connect(_select_offer)


func _select_offer(slot: int) -> void:
	_notice = "Oferta Common %02d selecionada para prévia." % (slot + 1)
	_status.text = _notice


func _build_preparation(parent: PanelContainer) -> void:
	var frame := _box(parent, _iron, 16)
	var art := DISPLAY.new()
	art.ink = theme.get_color(&"accent_color", &"Label")
	art.image = KNIGHT
	art.tower = TOWER
	art.custom_minimum_size = Vector2(286, 196) if _iron else Vector2(332, 192)
	if _iron:
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(art)
	var details := _box(frame, true, 7)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(details, "PRÓXIMA RUN", 14, &"Caption")
	_prep_title = _label(details, "", 25, &"Heading")
	_prep_detail = _label(details, "", 19, &"Muted")
	_prep_button = _button(details, "", "Alterna o slot vazio e a formação ilustrativa.")
	_prep_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_prep_button.custom_minimum_size.x = 200
	_prep_button.pressed.connect(_toggle_preparation)
	var slots := _box(frame, true, 4)
	if not _iron:
		slots.custom_minimum_size.x = 300
		slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(slots, "SLOTS DE PREPARAÇÃO", 12, &"Caption")
	var row := _box(slots, false, 8)
	for index in 2:
		var slot := _panel(row, &"InsetPanel")
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot_content := _box(slot, false, 8)
		var icon := _icon(slot_content, CHESTS[0], 32)
		icon.modulate = Color("#756e76")
		var caption := _label(slot_content, "Vazio", 16, &"Muted")
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if index == 0:
			_reserved_icon = icon
			_reserved_label = caption
	_render_preparation()


func _toggle_preparation() -> void:
	_formation = not _formation
	_render_preparation()


func _render_preparation() -> void:
	_prep_title.text = "Formação de exemplo" if _formation else "Preparação"
	_prep_detail.text = "Knight · herói de exemplo" if _formation else "Pacotes reservados  ·  0"
	_prep_button.text = "Voltar à preparação" if _formation else "Ver formação"
	var reserved_texture: Texture2D = CHESTS[0]
	if _formation:
		reserved_texture = KNIGHT
	_reserved_icon.texture = reserved_texture
	_reserved_icon.modulate = Color.WHITE if _formation else Color("#756e76")
	_reserved_label.text = "Knight" if _formation else "Vazio"


func _resource(parent: Container, title: String, value: String, icon: Texture2D, hint: String) -> void:
	var socket := _panel(parent, &"SlotPanel")
	socket.custom_minimum_size.x = 142
	socket.tooltip_text = hint
	var row := _box(socket, false, 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon(row, icon, 32)
	var readings := _box(row, true, 0)
	readings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(readings, title, 13, &"Caption")
	_label(readings, value, 23, &"Heading")


func _icon(parent: Container, texture: Texture2D, dimension: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = Vector2(dimension, dimension)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture


func _box(parent: Control, vertical: bool, separation: int) -> BoxContainer:
	var box: BoxContainer
	if vertical:
		box = VBoxContainer.new()
	else:
		box = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	parent.add_child(box)
	return box


func _panel(parent: Container, variation: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	parent.add_child(panel)
	return panel


func _label(parent: Container, copy: String, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.text = copy
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Container, copy: String, hint: String) -> Button:
	var button := Button.new()
	button.text = copy
	button.tooltip_text = hint
	button.custom_minimum_size.y = 40
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(button)
	return button
