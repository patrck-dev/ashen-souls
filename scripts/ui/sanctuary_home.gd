extends Control

signal purchase_requested(index: int)
signal menu_requested

const OFFER := preload("res://scenes/ui/sanctuary_contract_offer.tscn")
const ITEM_SLOT := preload("res://scenes/ui/cinematic_item_slot.tscn")
const TIER_LABELS: Array[StringName] = [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]
const CONTRACT_ICONS: Array[Texture2D] = [
	preload("res://data/ui/contract_common_cinematic.tres"),
	preload("res://data/ui/contract_rare_cinematic.tres"),
	preload("res://data/ui/contract_epic_cinematic.tres"),
]
const RELIC_ICONS := preload("res://scripts/ui/relic_icons.gd")
const RELIC_CATALOG := SoulContractProfile.Relics.Catalog
const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")

@export_range(0.0, 0.5, 0.01, "suffix:s") var entry_reveal_duration := 0.2

@onready var actions: Dictionary[StringName, Button] = {
	&"P092_TREE": %Mastery, &"P06_HEROES": %Heroes, &"P112_RELIC_TAB": %Relics,
	&"P12_BESTIARY": %Bestiary, &"P092_LAB": %HeroLab, &"UI_SETTINGS": %Settings,
	&"SANCTUARY_BATTLE": %Battle,
}
@onready var offer_scroll: ScrollContainer = %OfferScroll
@onready var offers: GridContainer = %Offers

var _reserved_style: StyleBoxFlat
var _preview_count := 0
var _preview_tiles: Array[PanelContainer] = []
var _real_offer_count := 0
var _preparation_items: HBoxContainer
var _preparation_count: Label
var _preparation_counts: Array[int] = []

@export_range(0.05, 0.5, 0.01) var hover_duration := 0.18
@export_range(0.1, 0.8, 0.01) var purchase_duration := 0.36


func _ready() -> void:
	_reserved_style = StyleBoxFlat.new()
	_reserved_style.bg_color = Color("#253b32")
	_reserved_style.border_color = Color("#749b70")
	_reserved_style.set_border_width_all(1)
	_reserved_style.border_width_bottom = 2
	_reserved_style.content_margin_left = 8.0
	_reserved_style.content_margin_right = 8.0
	_reserved_style.content_margin_top = 4.0
	_reserved_style.content_margin_bottom = 4.0
	offer_scroll.resized.connect(_resize_grid)
	_resize_grid.call_deferred()
	_build_preparation()
	for button: Button in actions.values():
		_animate_button(button)
	var gear := Image.new()
	gear = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var point := Vector2(x - 15.5, y - 15.5)
			var radius := point.length()
			var tooth := cos(point.angle() * 8.0) > 0.25
			if radius >= 5.0 and (radius <= 10.5 or (tooth and radius <= 14.0)):
				gear.set_pixel(x, y, Color("#d6bc89"))
	%Settings.icon = ImageTexture.create_from_image(gear)
	%Settings.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _resize_grid() -> void:
	offers.columns = clampi(int((offer_scroll.size.x - 10.0) / 150.0), 2, 5)


func enable_main_menu() -> void:
	pass


func reveal_entry() -> void:
	Reveal.play($Margins, entry_reveal_duration, 0.5)
	if get_viewport().gui_get_focus_owner() == null:
		%Mastery.grab_focus()


func refresh(profile: SoulContractProfile, _selected: int) -> void:
	_clear_preview()
	var stock := profile.shop
	_real_offer_count = stock.offer_count()
	%CoinsValue.text = str(stock.coins)
	var reserves_node := profile.mastery.find(&"capacity_1")
	if reserves_node != null and reserves_node.icon != null:
		var coin_icon: TextureRect = %CoinsValue.get_parent().get_parent().get_node("Icon") as TextureRect
		coin_icon.texture = reserves_node.icon
	%AshesValue.text = str(profile.ashes)
	%SoulsValue.text = str(profile.hero_souls)
	refresh_relics(profile)
	_refresh_preparation(stock)
	%Battle.disabled = stock.reservation_count() == 0
	%Battle.tooltip_text = tr(&"SANCTUARY_NO_CONTRACTS") if %Battle.disabled else ""

	var scroll_position := offer_scroll.scroll_vertical
	%OfferCount.text = tr(&"SANCTUARY_OFFER_COUNT") % stock.offer_count()
	if offers.get_child_count() != stock.offer_count():
		_clear(offers)
		for index in stock.offer_count():
			var tile := OFFER.instantiate() as PanelContainer
			offers.add_child(tile)
			var button := tile.get_node("%Purchase") as Button
			button.pressed.connect(purchase_requested.emit.bind(index))
			_animate_button(button, tile.get_node("%ContractIcon") as TextureRect)
	for index in stock.offer_count():
		_refresh_offer(stock, index)
	offer_scroll.set_deferred(&"scroll_vertical", scroll_position)
	%Notice.visible = not profile.notice.is_empty()
	%Notice.text = tr(profile.notice) if %Notice.visible else ""
	_append_preview()



func refresh_relics(profile: SoulContractProfile) -> void:
	var relics := profile.equipped_relics()
	var capacity := profile.relic_capacity()
	%RelicsCount.text = "%d / %d" % [relics.size(), capacity]
	_clear(%RelicsSlots)
	for relic in relics:
		_add_slot(%RelicsSlots, RELIC_CATALOG.localized(relic, "name"), RELIC_ICONS.icon_for(relic))
	for index in range(relics.size(), capacity):
		_add_slot(%RelicsSlots, tr(&"SANCTUARY_EMPTY_SLOT"))


# Read-only summary of the real reserved stock; no changes to purchase or save state.
func _build_preparation() -> void:
	var loadout := %RelicsSlots.get_parent().get_parent().get_parent() as Control
	var column := loadout.get_parent() as VBoxContainer
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Summary"
	column.add_child(panel)
	column.move_child(panel, loadout.get_index())
	var body := VBoxContainer.new()
	panel.add_child(body)
	var heading := HBoxContainer.new()
	body.add_child(heading)
	var title := Label.new()
	title.text = &"JOURNEY_PREPARATION"
	title.theme_type_variation = &"Secondary"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_preparation_count = Label.new()
	_preparation_count.theme_type_variation = &"AccentText"
	heading.add_child(_preparation_count)
	_preparation_items = HBoxContainer.new()
	_preparation_items.custom_minimum_size.y = 48
	body.add_child(_preparation_items)


func _refresh_preparation(stock: ShopStock) -> void:
	var counts: Array[int] = [0, 0, 0]
	for index in stock.offer_count():
		if stock.state(index) == ShopStock.OfferState.RESERVED:
			counts[stock.offer(index).type] += 1
	if counts == _preparation_counts:
		return
	var previous := _preparation_counts.duplicate()
	_preparation_counts = counts
	_preparation_count.text = str(stock.reservation_count())
	_clear(_preparation_items)
	if stock.reservation_count() == 0:
		var empty := Label.new()
		empty.text = &"SANCTUARY_NO_CONTRACTS"
		empty.theme_type_variation = &"Footnote"
		empty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_preparation_items.add_child(empty)
		return
	for tier in counts.size():
		if counts[tier] == 0:
			continue
		var group := HBoxContainer.new()
		_preparation_items.add_child(group)
		var slot := ITEM_SLOT.instantiate() as PanelContainer
		group.add_child(slot)
		slot.get_node("Icon").texture = CONTRACT_ICONS[tier]
		slot.get_node("EmptyMark").hide()
		var caption := tr(&"SANCTUARY_CONTRACT_NAME") % tr(TIER_LABELS[tier])
		group.tooltip_text = "%s ×%d" % [caption, counts[tier]]
		slot.tooltip_text = group.tooltip_text
		slot.accessibility_name = group.tooltip_text
		var quantity := Label.new()
		quantity.text = "×%d" % counts[tier]
		quantity.theme_type_variation = &"AccentText"
		quantity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(quantity)
		if not previous.is_empty() and counts[tier] > previous[tier]:
			group.modulate = Color(1.25, 1.35, 1.05, 0.35)
			_tween_tint(group, Color.WHITE, purchase_duration)


func purchase_button(index: int) -> Button:
	return offers.get_child(index).get_node("%Purchase") as Button


func _refresh_offer(stock: ShopStock, index: int) -> void:
	var definition := stock.offer(index)
	var state := stock.state(index)
	var tile := offers.get_child(index) as PanelContainer
	var icon := tile.get_node("%ContractIcon") as TextureRect
	var name_label := tile.get_node("%OfferName") as Label
	var state_label := tile.get_node("%State") as Label
	var button := purchase_button(index)
	icon.texture = CONTRACT_ICONS[definition.type]
	name_label.text = tr(&"SANCTUARY_CONTRACT_NAME") % tr(TIER_LABELS[definition.type])
	button.disabled = state != ShopStock.OfferState.AVAILABLE
	button.remove_theme_stylebox_override(&"disabled")
	button.remove_theme_color_override(&"font_disabled_color")
	_show_price(button, definition.price)
	_tween_tint(button, Color.WHITE, 0.1)
	_tween_scale(button, Vector2.ONE, 0.1)
	_tween_scale(icon, Vector2.ONE, 0.15)
	var icon_color := Color.WHITE
	match state:
		ShopStock.OfferState.RESERVED:
			state_label.text = &"P04_RESERVED"
			button.text = "✓"
			button.get_node("PriceContent").hide()
			button.add_theme_stylebox_override(&"disabled", _reserved_style)
			button.add_theme_color_override(&"font_disabled_color", Color("#c1e1a7"))
		ShopStock.OfferState.UNAFFORDABLE:
			state_label.text = ""
		ShopStock.OfferState.LOCKED:
			state_label.text = &"P04_LOCKED"
			icon_color = Color(0.55, 0.55, 0.55)
		_:
			state_label.text = &"SANCTUARY_AVAILABLE"
	_tween_tint(icon, icon_color, 0.15)
	state_label.theme_type_variation = &"AccentText" if state == ShopStock.OfferState.RESERVED else &"Footnote"
	if state == ShopStock.OfferState.LOCKED and definition.price > stock.max_coins:
		button.tooltip_text = tr(&"SANCTUARY_CONTRACT_CAPACITY") % definition.price
	else:
		button.tooltip_text = tr(&"P04_TIER_INFO") % [definition.type + 1, definition.price]
	tile.tooltip_text = button.tooltip_text
	var accessible_state := tr(&"P04_NO_COINS") if state == ShopStock.OfferState.UNAFFORDABLE else tr(state_label.text)
	button.accessibility_name = "%s · %s · %s" % [name_label.text,
		tr(&"SANCTUARY_COIN_PRICE") % definition.price, accessible_state]


func _show_price(button: Button, price: int) -> void:
	button.text = ""
	button.icon = null
	var content := button.get_node("PriceContent") as CenterContainer
	var coin := content.get_node("Row/Coin") as TextureRect
	var amount := content.get_node("Row/Amount") as Label
	var header_coin := %CoinsValue.get_parent().get_parent().get_node("Icon") as TextureRect
	coin.texture = header_coin.texture
	coin.modulate = Color(0.65, 0.65, 0.65) if button.disabled else Color.WHITE
	amount.text = str(price)
	amount.add_theme_font_override(&"font", button.get_theme_font(&"font"))
	amount.add_theme_font_size_override(&"font_size", button.get_theme_font_size(&"font_size"))
	amount.add_theme_color_override(&"font_color", button.get_theme_color(&"font_disabled_color" if button.disabled else &"font_color"))
	content.show()


func _animate_button(button: Button, artwork: TextureRect = null) -> void:
	var update := func() -> void:
		if button.disabled:
			return
		var target := Color.WHITE
		if button.is_hovered() or button.has_focus():
			target = Color(1.16, 1.09, 0.93)
		_tween_tint(button, target, hover_duration)
		_tween_scale(button, Vector2(1.025, 1.025) if button.is_hovered() or button.has_focus() else Vector2.ONE, hover_duration)
		if is_instance_valid(artwork):
			_tween_tint(artwork, target, hover_duration)
			_tween_scale(artwork, Vector2(1.06, 1.06) if button.is_hovered() or button.has_focus() else Vector2.ONE, hover_duration)
	button.mouse_entered.connect(update)
	button.mouse_exited.connect(update)
	button.focus_entered.connect(update)
	button.focus_exited.connect(update)
	button.button_down.connect(func() -> void:
		if not button.disabled:
			_tween_tint(button, Color(0.78, 0.69, 0.56), 0.07)
			_tween_scale(button, Vector2(0.96, 0.96), 0.07)
	)
	button.button_up.connect(update)


func _tween_tint(item: CanvasItem, target: Color, duration: float) -> void:
	if item.has_meta(&"sanctuary_tween"):
		var previous := item.get_meta(&"sanctuary_tween") as Tween
		if previous != null and previous.is_valid():
			previous.kill()
	var animation := item.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	item.set_meta(&"sanctuary_tween", animation)
	animation.tween_property(item, "modulate", target, duration)


func _tween_scale(item: Control, target: Vector2, duration: float) -> void:
	item.pivot_offset = item.size * 0.5
	if item.has_meta(&"sanctuary_scale_tween"):
		var previous := item.get_meta(&"sanctuary_scale_tween") as Tween
		if previous != null and previous.is_valid():
			previous.kill()
	var animation := item.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	item.set_meta(&"sanctuary_scale_tween", animation)
	animation.tween_property(item, "scale", target, duration)


func confirm_purchase(index: int) -> void:
	var tile := offers.get_child(index) as PanelContainer
	tile.modulate = Color(1.25, 1.45, 1.05)
	_tween_tint(tile, Color.WHITE, purchase_duration)
	var button := purchase_button(index)
	button.pivot_offset = button.size * 0.5
	button.scale = Vector2(1.08, 1.08)
	_tween_scale(button, Vector2.ONE, purchase_duration)


func focus_action(action: StringName) -> void:
	var button := actions.get(action) as Button
	if is_instance_valid(button) and not button.disabled:
		button.grab_focus()


func focus_after_purchase(start: int) -> void:
	for offset in _real_offer_count:
		var button := purchase_button((start + offset) % _real_offer_count)
		if not button.disabled:
			button.grab_focus()
			return
	focus_action(&"SANCTUARY_BATTLE")


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _add_slot(container: HFlowContainer, caption: String, texture: Texture2D = null) -> void:
	var slot := ITEM_SLOT.instantiate() as PanelContainer
	var icon := slot.get_node("Icon") as TextureRect
	var empty := slot.get_node("EmptyMark") as Label
	icon.texture = texture
	empty.visible = texture == null
	if empty.visible:
		slot.theme_type_variation = &"EmptySlot"
	slot.tooltip_text = caption
	slot.accessibility_name = caption
	container.add_child(slot)


# Debug-only visual stock preview. Real offers and purchase signals are untouched.
func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		%Settings.pressed.emit()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		var counts := [0, 6, 12, 24, 48]
		_preview_count = counts[(counts.find(_preview_count) + 1) % counts.size()]
		_clear_preview()
		_append_preview()
		get_viewport().set_input_as_handled()


func _clear_preview() -> void:
	for tile in _preview_tiles:
		offers.remove_child(tile)
		tile.queue_free()
	_preview_tiles.clear()


func _append_preview() -> void:
	if not OS.is_debug_build() or _preview_count == 0:
		%OfferCount.text = tr(&"SANCTUARY_OFFER_COUNT") % _real_offer_count
		return
	for index in range(_real_offer_count, _preview_count):
		var tile := OFFER.instantiate() as PanelContainer
		offers.add_child(tile)
		_preview_tiles.append(tile)
		var tier := index % CONTRACT_ICONS.size()
		var icon := tile.get_node("%ContractIcon") as TextureRect
		icon.texture = CONTRACT_ICONS[tier]
		var name_label := tile.get_node("%OfferName") as Label
		name_label.text = tr(&"SANCTUARY_CONTRACT_NAME") % tr(TIER_LABELS[tier])
		var state_label := tile.get_node("%State") as Label
		state_label.text = &"SANCTUARY_AVAILABLE"
		var button := tile.get_node("%Purchase") as Button
		_show_price(button, tier + 2)
		button.accessibility_name = "%s · %s" % [name_label.text, tr(&"SANCTUARY_COIN_PRICE") % (tier + 2)]
		_animate_button(button, icon)
		button.pressed.connect(func() -> void:
			button.disabled = true
			button.text = "✓"
			button.get_node("PriceContent").hide()
			button.add_theme_stylebox_override(&"disabled", _reserved_style)
			button.add_theme_color_override(&"font_disabled_color", Color("#c1e1a7"))
			state_label.text = &"P04_RESERVED"
			_tween_tint(tile, Color.WHITE, purchase_duration)
		)
	%OfferCount.text = "%s · F3" % (tr(&"SANCTUARY_OFFER_COUNT") % offers.get_child_count())
