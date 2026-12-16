extends Control

signal offer_selected(index: int)
signal menu_requested

const OFFER := preload("res://scenes/ui/sanctuary_contract_offer.tscn")
const ITEM_SLOT := preload("res://scenes/ui/cinematic_item_slot.tscn")
const TIER_LABELS: Array[StringName] = [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]
const CONTRACT_ICONS: Array[Texture2D] = [
	preload("res://data/ui/contract_common_cinematic.tres"),
	preload("res://data/ui/contract_rare_cinematic.tres"),
	preload("res://data/ui/contract_epic_cinematic.tres"),
]
const RELIC_VIEW := preload("res://scripts/ui/relic_loadout_view.gd")
const RELIC_CATALOG := SoulContractProfile.Relics.Catalog
const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")

@export_range(0.0, 0.5, 0.01, "suffix:s") var entry_reveal_duration := 0.2

@onready var actions: Dictionary[StringName, Button] = {
	&"P092_TREE": %Mastery, &"P06_HEROES": %Heroes, &"P112_RELIC_TAB": %Relics,
	&"P12_BESTIARY": %Bestiary, &"P092_LAB": %HeroLab, &"UI_SETTINGS": %Settings,
	&"UI_ENTER_ARENA": %Arena, &"SANCTUARY_BATTLE": %Battle,
}
@onready var acquire: Button = %Acquire
@onready var offer_scroll: ScrollContainer = %OfferScroll
@onready var offers: VBoxContainer = %Offers


func enable_main_menu() -> void:
	%MainMenu.show()
	%MainMenu.pressed.connect(menu_requested.emit)


func reveal_entry() -> void:
	Reveal.play($Margins, entry_reveal_duration, 0.5)
	if get_viewport().gui_get_focus_owner() == null:
		%Mastery.grab_focus()


func refresh(profile: SoulContractProfile, selected: int) -> void:
	var stock := profile.shop
	%CoinsValue.text = "%d / %d" % [stock.coins, stock.max_coins]
	%AshesValue.text = str(profile.ashes)
	%SoulsValue.text = str(profile.hero_souls)
	%ContractsCount.text = str(stock.reservation_count())
	%NoReservations.visible = stock.reservation_count() == 0
	_clear(%ContractsSlots)
	for contract in stock.reservations():
		var caption := tr(&"SANCTUARY_CONTRACT_NAME") % tr(TIER_LABELS[contract.type])
		_add_slot(%ContractsSlots, caption, CONTRACT_ICONS[contract.type])
	var relics := profile.equipped_relics()
	var capacity := profile.relic_capacity()
	%RelicsCount.text = "%d / %d" % [relics.size(), capacity]
	_clear(%RelicsSlots)
	for relic in relics:
		_add_slot(%RelicsSlots, RELIC_CATALOG.localized(relic, "name"), RELIC_VIEW.icon_for(relic))
	for index in range(relics.size(), capacity):
		_add_slot(%RelicsSlots, tr(&"SANCTUARY_EMPTY_SLOT"))
	%Battle.disabled = stock.reservation_count() == 0
	%Arena.disabled = %Battle.disabled
	%Battle.tooltip_text = tr(&"SANCTUARY_NO_CONTRACTS") if %Battle.disabled else ""

	var scroll_position := offer_scroll.scroll_vertical
	%OfferCount.text = tr(&"SANCTUARY_OFFER_COUNT") % stock.offer_count()
	_clear(offers)
	for index in stock.offer_count():
		var definition := stock.offer(index)
		var state := stock.state(index)
		var row := OFFER.instantiate() as Button
		var icon := row.get_node("%ContractIcon") as TextureRect
		var name_label := row.get_node("%OfferName") as Label
		var description := row.get_node("%OfferDescription") as Label
		var price := row.get_node("%Price") as Label
		icon.texture = CONTRACT_ICONS[definition.type]
		name_label.text = tr(&"SANCTUARY_CONTRACT_NAME") % tr(TIER_LABELS[definition.type])
		description.text = tr(&"SANCTUARY_CONTRACT_TIER") % (definition.type + 1)
		price.text = tr(&"SANCTUARY_COIN_PRICE") % definition.price
		if state == ShopStock.OfferState.LOCKED and definition.price > stock.max_coins:
			row.tooltip_text = tr(&"SANCTUARY_CONTRACT_CAPACITY") % definition.price
		else:
			row.tooltip_text = tr(&"P04_TIER_INFO") % [definition.type + 1, definition.price]
		row.disabled = state != ShopStock.OfferState.AVAILABLE
		row.pressed.connect(offer_selected.emit.bind(index))
		offers.add_child(row)
	offer_scroll.set_deferred(&"scroll_vertical", scroll_position)
	%Notice.visible = not profile.notice.is_empty()
	%Notice.text = tr(profile.notice) if %Notice.visible else ""
	select_offer(stock, selected)


func select_offer(stock: ShopStock, selected: int) -> void:
	for index in offers.get_child_count():
		var row := offers.get_child(index) as Button
		var state_label := row.get_node("%State") as Label
		var is_selected := index == selected and not row.disabled
		row.set_pressed_no_signal(is_selected)
		match stock.state(index):
			ShopStock.OfferState.RESERVED: state_label.text = &"P04_RESERVED"
			ShopStock.OfferState.UNAFFORDABLE: state_label.text = &"P04_NO_COINS"
			ShopStock.OfferState.LOCKED: state_label.text = &"P04_LOCKED"
			_: state_label.text = &"SANCTUARY_SELECTED" if is_selected else &"SANCTUARY_AVAILABLE"
		state_label.theme_type_variation = &"AccentText" if is_selected else &"Footnote"
		var name_label := row.get_node("%OfferName") as Label
		var price := row.get_node("%Price") as Label
		row.accessibility_name = "%s · %s · %s" % [name_label.text, price.text, tr(state_label.text)]
	acquire.disabled = stock.state(selected) != ShopStock.OfferState.AVAILABLE
	acquire.text = tr(&"P04_BUY") if acquire.disabled else tr(&"P04_BUY_SELECTED") % tr(TIER_LABELS[stock.offer(selected).type])


func focus_action(action: StringName) -> void:
	var button := actions.get(action) as Button
	if is_instance_valid(button) and not button.disabled:
		button.grab_focus()


func focus_after_purchase(start: int) -> void:
	if not acquire.disabled:
		acquire.grab_focus()
		return
	for offset in offers.get_child_count():
		var row := offers.get_child((start + offset) % offers.get_child_count()) as Button
		if not row.disabled:
			row.grab_focus()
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
