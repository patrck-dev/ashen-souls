extends Control

signal purchase_requested(index: int)
signal reroll_requested
signal menu_requested

const OFFER := preload("res://scenes/ui/sanctuary_contract_offer.tscn")
const OFFERS_PER_PAGE := 8
const OFFER_COLORS: Array[Color] = [Color("#a87a46"), Color("#619ac7"), Color("#b576c0")]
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
@onready var offers: Control = %Offers

var _reserved_style: StyleBoxFlat
var _offer_styles: Array[StyleBoxFlat] = []
var _profile: SoulContractProfile
var _page := 0
var _consuming := false
var _shop_animation: Tween
const CARD_GAP := 8.0
const SLIDE_DURATION := 0.28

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
	var panel_style := get_theme_stylebox(&"panel", &"Summary").duplicate() as StyleBoxFlat
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color("#b98d55")
	panel_style.set_corner_radius_all(7)
	panel_style.bg_color = Color(0.052, 0.049, 0.052, 0.95)
	$Shop.add_theme_stylebox_override(&"panel", panel_style)
	%RelicsSlots.get_parent().get_parent().add_theme_stylebox_override(&"panel", panel_style)
	for tint in OFFER_COLORS:
		var style := get_theme_stylebox(&"panel", &"ItemSlot").duplicate() as StyleBoxFlat
		style.set_border_width_all(1)
		style.border_color = tint
		style.bg_color = Color("#161417")
		style.set_corner_radius_all(7)
		_offer_styles.append(style)
	offers.resized.connect(_size_cards)
	%Previous.pressed.connect(_change_page.bind(-1))
	%Next.pressed.connect(_change_page.bind(1))
	%Previous.accessibility_name = &"SANCTUARY_PREVIOUS_OFFERS"
	%Next.accessibility_name = &"SANCTUARY_NEXT_OFFERS"
	%OpenRelics.accessibility_name = &"P112_RELIC_TAB"
	%OpenRelics.pressed.connect(actions[&"P112_RELIC_TAB"].pressed.emit)
	%Reroll.pressed.connect(reroll_requested.emit)
	var reroll_style := panel_style.duplicate() as StyleBoxFlat
	reroll_style.bg_color = Color("#30241c")
	reroll_style.set_content_margin_all(5.0)
	var reroll_disabled := reroll_style.duplicate() as StyleBoxFlat
	reroll_disabled.bg_color = Color("#181719")
	%Reroll.add_theme_stylebox_override(&"normal", reroll_style)
	%Reroll.add_theme_stylebox_override(&"hover", reroll_style)
	%Reroll.add_theme_stylebox_override(&"disabled", reroll_disabled)
	_animate_button(%Reroll)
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


func _card_width() -> float:
	return minf(154.0, maxf(100.0, floorf((offers.size.x - CARD_GAP * (OFFERS_PER_PAGE - 1)) / OFFERS_PER_PAGE)))


func _size_cards() -> void:
	if _consuming:
		return
	for i in offers.get_child_count():
		var tile := offers.get_child(i) as Control
		tile.size = Vector2(_card_width(), offers.size.y)
		tile.position = Vector2(i * (_card_width() + CARD_GAP), 0)


func enable_main_menu() -> void:
	pass


func reveal_entry() -> void:
	Reveal.play($Margins, entry_reveal_duration, 0.5)
	if get_viewport().gui_get_focus_owner() == null:
		%Mastery.grab_focus()


func refresh(profile: SoulContractProfile, _selected: int, animate_recruit := false, contract_tier := -1) -> void:
	_profile = profile
	%CoinsValue.text = str(profile.shop.coins)
	var reserves_node := profile.mastery.find(&"capacity_1")
	if reserves_node != null and reserves_node.icon != null:
		var coin_icon: TextureRect = %CoinsValue.get_parent().get_parent().get_node("Icon") as TextureRect
		coin_icon.texture = reserves_node.icon
	%AshesValue.text = str(profile.ashes)
	%SoulsValue.text = str(profile.hero_souls)
	refresh_relics(profile)
	var lineup := profile.team()
	var contract_icon: Texture2D = CONTRACT_ICONS[contract_tier] if contract_tier >= 0 and contract_tier < CONTRACT_ICONS.size() else null
	%Formation.present(lineup, animate_recruit, contract_icon, contract_tier)
	%Battle.disabled = not profile.has_valid_team(lineup)
	%Battle.tooltip_text = tr(&"SANCTUARY_NO_CONTRACTS") if lineup.is_empty() else ""
	%Reroll.text = tr(&"SANCTUARY_REROLL") % [profile.rerolls_remaining(), profile.reroll_limit()]
	%Reroll.disabled = not profile.can_reroll()
	%Notice.visible = not profile.notice.is_empty()
	%Notice.text = tr(profile.notice) if %Notice.visible else ""
	if not animate_recruit and not _consuming:
		_refresh_page()


func refresh_relics(profile: SoulContractProfile) -> void:
	var equipped := profile.equipped_relics()
	var slots := profile.relic_slots()
	var capacity := profile.relic_capacity()
	%RelicsCount.text = "(%d/%d)" % [equipped.size(), capacity]
	_clear(%RelicsSlots)
	for index in capacity:
		var relic := slots[index]
		if relic.is_empty():
			_add_slot(%RelicsSlots, tr(&"SANCTUARY_EMPTY_SLOT"))
		else:
			_add_slot(%RelicsSlots, RELIC_CATALOG.localized(relic, "name"), RELIC_ICONS.icon_for(relic))


func _change_page(direction: int) -> void:
	if _consuming:
		return
	_page += direction
	_refresh_page()


func _remaining_slots() -> Array[int]:
	var slots: Array[int] = []
	var sold := _profile.shop.purchased_slots()
	for index in _profile.shop.offer_count():
		if index not in sold:
			slots.append(index)
	return slots


func _refresh_page(animate := false) -> void:
	var remaining := _remaining_slots()
	var pages := maxi(1, ceili(float(remaining.size()) / OFFERS_PER_PAGE))
	_page = clampi(_page, 0, pages - 1)
	%Paging.visible = pages > 1
	%Previous.disabled = _page == 0 or _consuming
	%Next.disabled = _page == pages - 1 or _consuming
	%PageNumber.text = "%d / %d" % [_page + 1, pages]
	var first := _page * OFFERS_PER_PAGE
	var visible_slots := remaining.slice(first, first + OFFERS_PER_PAGE)
	var existing := {}
	for tile in offers.get_children():
		var slot: int = tile.get_meta(&"stock_slot")
		if slot in visible_slots:
			existing[slot] = tile
		else:
			offers.remove_child(tile)
			tile.queue_free()
	for i in visible_slots.size():
		var slot: int = visible_slots[i]
		var tile := existing.get(slot) as PanelContainer
		var fresh := tile == null
		if fresh:
			tile = OFFER.instantiate() as PanelContainer
			tile.set_meta(&"stock_slot", slot)
			offers.add_child(tile)
			var button := tile.get_node("%Purchase") as Button
			button.pressed.connect(_request_purchase.bind(slot))
			_animate_button(button, tile.get_node("%ContractIcon") as TextureRect)
		offers.move_child(tile, i)
		tile.size = Vector2(_card_width(), offers.size.y)
		var target := Vector2(i * (_card_width() + CARD_GAP), 0)
		_refresh_offer(_profile.shop, slot)
		if animate:
			if fresh:
				tile.position = target + Vector2(20, 0)
				tile.modulate.a = 0.0
				_shop_animation.parallel().tween_property(tile, "modulate:a", 1.0, SLIDE_DURATION)
			_shop_animation.parallel().tween_property(tile, "position", target, SLIDE_DURATION)
		else:
			tile.position = target


func _request_purchase(slot: int) -> void:
	if not _consuming:
		purchase_requested.emit(slot)


func purchase_button(index: int) -> Button:
	for tile in offers.get_children():
		if tile.get_meta(&"stock_slot") == index:
			return tile.get_node("%Purchase") as Button
	return null


func _refresh_offer(stock: ShopStock, index: int) -> void:
	var definition := stock.offer(index)
	var state := stock.state(index)
	var tile := purchase_button(index).get_parent().get_parent() as PanelContainer
	var icon := tile.get_node("%ContractIcon") as TextureRect
	var name_label := tile.get_node("%OfferName") as Label
	var state_label := tile.get_node("%State") as Label
	var button := purchase_button(index)
	tile.add_theme_stylebox_override(&"panel", _offer_styles[definition.type])
	icon.texture = CONTRACT_ICONS[definition.type]
	var tier := tr(TIER_LABELS[definition.type])
	name_label.text = tr(&"SANCTUARY_CONTRACT_CARD") % tier
	button.disabled = state != ShopStock.OfferState.AVAILABLE or not _profile.can_recruit() or _consuming
	button.remove_theme_stylebox_override(&"disabled")
	button.remove_theme_color_override(&"font_disabled_color")
	_show_price(button, definition.price)
	_tween_tint(button, Color.WHITE, 0.1)
	_tween_scale(button, Vector2.ONE, 0.1)
	_tween_scale(icon, Vector2.ONE, 0.15)
	var icon_color := Color.WHITE
	match state:
		ShopStock.OfferState.RESERVED:
			state_label.text = "✓  " + tr(&"P04_RESERVED")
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
	if state == ShopStock.OfferState.AVAILABLE and not _profile.can_recruit():
		button.tooltip_text = tr(&"SANCTUARY_TEAM_FULL")
	elif state == ShopStock.OfferState.LOCKED and definition.price > stock.max_coins:
		button.tooltip_text = tr(&"SANCTUARY_CONTRACT_CAPACITY") % definition.price
	else:
		button.tooltip_text = tr(&"P04_TIER_INFO") % [definition.type + 1, definition.price]
	tile.tooltip_text = button.tooltip_text
	var accessible_state := tr(&"P04_NO_COINS") if state == ShopStock.OfferState.UNAFFORDABLE else tr(state_label.text)
	button.accessibility_name = "%s · %s · %s" % [tr(&"SANCTUARY_CONTRACT_NAME") % tier,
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
	var button := purchase_button(index)
	if button == null:
		_refresh_page()
		return
	_consuming = true
	%Reroll.disabled = true
	%Previous.disabled = true
	%Next.disabled = true
	for child in offers.get_children():
		(child.get_node("%Purchase") as Button).disabled = true
	var tile := button.get_parent().get_parent() as PanelContainer
	tile.pivot_offset = tile.size * 0.5
	# Brief amber flash, then the entire purchased offer dissolves and contracts.
	_shop_animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shop_animation.tween_property(tile, "modulate", Color(1.7, 1.25, 0.65), 0.10)
	_shop_animation.tween_property(tile, "modulate", Color(1.3, 0.75, 0.25, 0.0), purchase_duration)
	_shop_animation.parallel().tween_property(tile, "scale", Vector2(0.86, 0.86), purchase_duration)
	_shop_animation.tween_callback(_slide_after_purchase.bind(index))


func _slide_after_purchase(index: int) -> void:
	_shop_animation = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Seed a parallel group even when the last offer has been consumed.
	_shop_animation.tween_interval(SLIDE_DURATION)
	_refresh_page(true)
	_shop_animation.tween_callback(_finish_purchase.bind(index))


func _finish_purchase(index: int) -> void:
	_consuming = false
	%Reroll.disabled = not _profile.can_reroll()
	_refresh_page()
	focus_after_purchase(index)


func focus_action(action: StringName) -> void:
	var button := actions.get(action) as Button
	if is_instance_valid(button) and not button.disabled:
		button.grab_focus()


func focus_after_purchase(start: int) -> void:
	if _consuming:
		return
	var fallback: Button
	for tile in offers.get_children():
		var button := tile.get_node("%Purchase") as Button
		if button.disabled:
			continue
		if fallback == null:
			fallback = button
		if int(tile.get_meta(&"stock_slot")) >= start:
			button.grab_focus()
			return
	if fallback != null:
		fallback.grab_focus()
	else:
		focus_action(&"SANCTUARY_BATTLE")


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _add_slot(container: HBoxContainer, caption: String, texture: Texture2D = null) -> void:
	var slot := ITEM_SLOT.instantiate() as PanelContainer
	var icon := slot.get_node("Icon") as TextureRect
	var empty := slot.get_node("EmptyMark") as Label
	icon.texture = texture
	empty.text = "+"
	empty.add_theme_font_size_override(&"font_size", 22)
	empty.visible = texture == null
	if empty.visible:
		slot.theme_type_variation = &"EmptySlot"
	slot.tooltip_text = caption
	slot.accessibility_name = caption
	container.add_child(slot)
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			%OpenRelics.pressed.emit()
	)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		%Settings.pressed.emit()
