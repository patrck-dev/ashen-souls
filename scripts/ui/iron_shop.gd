extends Control

const MASTERY_VIEW := preload("res://scripts/ui/mastery_tree_view.gd")

@onready var begin: Button = %Begin
@onready var _offers_grid: GridContainer = %Offers
@onready var _inventory_grid: GridContainer = %Inventory
@onready var _mastery_page: MASTERY_VIEW = %MasteryPage
@onready var _codex: HeroCodex = %Codex

var _session: GameSession
var _offers: Array[InventorySlot] = []


func _ready() -> void:
	%Tree.pressed.connect(_show_mastery)
	%CollectionTab.pressed.connect(_show_collection)
	_codex.mastery_requested.connect(_focus_class)
	var options: PopupMenu = %Options.get_popup()
	options.add_item("Alternar tela cheia (F11)", 0)
	if OS.is_debug_build():
		options.add_item("Hero Lab", 1)
	options.add_separator()
	options.add_item("Recomeçar progresso…", 2)
	options.id_pressed.connect(_option_selected)
	%RestartDialog.confirmed.connect(_restart)
	for grid in [_offers_grid, _inventory_grid]:
		grid.get_parent().resized.connect(_fit_grid.bind(grid))


func bind_session(session: GameSession) -> void:
	_session = session
	_mastery_page.bind_session(session)
	_codex.bind_session(session)
	_show_mastery()


func _fit_grid(grid: GridContainer) -> void:
	var width: float = grid.get_parent().size.x
	grid.columns = clampi(floori((width - 14.0) / 96.0), 2, 5)
	if grid == _offers_grid:
		var rows := ceili(float(grid.get_child_count()) / grid.columns)
		grid.get_parent().custom_minimum_size.y = minf(rows * 85.0, 255.0)


func _sync_offers() -> void:
	var total := _session.shop.offer_count()
	while _offers.size() > total:
		var old: InventorySlot = _offers.pop_back()
		_offers_grid.remove_child(old)
		old.queue_free()
	for index in range(_offers.size(), total):
		var offer := InventorySlot.new()
		_offers_grid.add_child(offer)
		_offers.append(offer)
		offer.pressed.connect(_session.buy_offer.bind(index))


func _sync_inventory(packs: Array[PackDefinition]) -> void:
	while _inventory_grid.get_child_count() > packs.size():
		var old := _inventory_grid.get_child(-1)
		_inventory_grid.remove_child(old)
		old.queue_free()
	for index in range(_inventory_grid.get_child_count(), packs.size()):
		var slot := InventorySlot.new()
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		slot.focus_mode = FOCUS_NONE
		_inventory_grid.add_child(slot)
	for index in packs.size():
		var slot: InventorySlot = _inventory_grid.get_child(index)
		slot.portrait.texture = packs[index].texture
		slot.heading.text = packs[index].display_name
		slot.caption.text = ""
		slot.caption.modulate = packs[index].color


func render() -> void:
	_sync_offers()
	var stock := _session.shop
	_fit_grid(_offers_grid)
	%SaveNotice.text = _session.save_notice
	%Coins.text = "%d / %d" % [stock.coins, stock.max_coins]
	%Mastery.text = "%d PM" % _session.mastery_crystals
	%Best.text = "Recorde · nível %d" % _session.best_level if _session.best_level else ""
	var count := stock.reservation_count()
	%InventoryCount.text = "%d %s" % [count, "pacote reservado" if count == 1 else "pacotes reservados"]
	_sync_inventory(stock.reservations())
	begin.disabled = count == 0
	begin.tooltip_text = "Reserve um pacote para entrar na arena." if begin.disabled else ""
	for index in _offers.size():
		var pack := stock.offer(index)
		var slot := _offers[index]
		var state := stock.state(index)
		slot.disabled = state != ShopStock.OfferState.AVAILABLE
		slot.heading.text = pack.display_name
		slot.caption.text = str(pack.price)
		slot.caption.modulate = pack.color
		slot.portrait.texture = pack.texture
		slot.portrait.modulate = Color.WHITE
		slot.price_icon.show()
		slot.tooltip_text = _offer_tooltip(pack)
		match state:
			ShopStock.OfferState.RESERVED:
				slot.caption.text = "Comprado"
				slot.price_icon.hide()
				slot.portrait.texture = null
				slot.tooltip_text = "Este pacote está no inventário da próxima batalha."
			ShopStock.OfferState.UNAFFORDABLE:
				slot.caption.text = "%d · sem saldo" % pack.price
				slot.portrait.modulate = Color(0.60, 0.58, 0.54)
			ShopStock.OfferState.LOCKED:
				slot.caption.text = "Bloqueado"
				slot.price_icon.hide()
	%CollectionTab.text = "Coleção · %d novas" % _session.collection.unread.size() if not _session.collection.unread.is_empty() else "Coleção"
	if _mastery_page.visible:
		_mastery_page.render()
	elif _codex.visible:
		_codex.render()


func _offer_tooltip(pack: PackDefinition) -> String:
	var highest := 0
	var pairs := 0
	for hero in _session.pack_pool.classes:
		for rarity in 3:
			if pack.allows(hero.id, rarity):
				highest = maxi(highest, hero.tier - 1)
				pairs += 1
	var weights := pack.adjusted_weights(highest, _session._tier_bonuses().get(pack.type, 0))
	return "%s · %d variantes elegíveis\nTier I %.0f%% · Tier II %.0f%% · Tier III %.0f%%" % [
		pack.display_name, pairs, weights[0], weights[1], weights[2]]


func focus_action() -> void:
	if not begin.disabled:
		begin.grab_focus()
		return
	for offer in _offers:
		if not offer.disabled:
			offer.grab_focus()
			return
	%Tree.grab_focus()


func _option_selected(id: int) -> void:
	match id:
		0:
			var display := get_node_or_null("/root/DisplayLayout")
			if display:
				display.toggle_fullscreen()
		1: _session.open_hero_lab()
		2:
			%RestartDialog.popup_centered()
			%RestartDialog.get_cancel_button().grab_focus()


func _restart() -> void:
	if _session.restart_progress():
		_show_mastery()
		_mastery_page.reset_view()
		focus_action()


func _show_mastery() -> void:
	%Tree.set_pressed_no_signal(true)
	%CollectionTab.set_pressed_no_signal(false)
	_codex.hide()
	_mastery_page.show()
	_mastery_page.render()


func _show_collection() -> void:
	%Tree.set_pressed_no_signal(false)
	%CollectionTab.set_pressed_no_signal(true)
	_mastery_page.hide()
	_codex.show()
	_codex.render()


func _focus_class(id: StringName) -> void:
	_show_mastery()
	_mastery_page.focus_hero.call_deferred(id)
