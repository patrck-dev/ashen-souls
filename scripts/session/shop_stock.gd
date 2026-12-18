class_name ShopStock
extends RefCounted

enum OfferState { AVAILABLE, LOCKED, RESERVED, UNAFFORDABLE }

const PACK_DEFINITIONS: Array[PackDefinition] = [
	preload("res://data/packs/common.tres"),
	preload("res://data/packs/rare.tres"),
	preload("res://data/packs/epic.tres"),
]

var coins: int
var max_coins: int

var _offers: Array[PackDefinition] = []
var _unlocked: Array[PackDefinition.Type] = []
var _sold: Array[int] = []
var _reserved: Array[PackDefinition] = []
var _base_capacity: int
var _rerolled: Dictionary[int, int] = {}


func _init(capacity: int = 5) -> void:
	_base_capacity = capacity
	max_coins = capacity
	coins = capacity
	for definition in PACK_DEFINITIONS:
		if definition.initial_offers > 0:
			_unlocked.append(definition.type)
		for index in definition.initial_offers:
			_offers.append(definition)


func apply_mastery(progress: MasteryProgress) -> void:
	var capacity := _base_capacity + progress.effect(MasteryUpgrade.Effect.COIN_CAPACITY)
	coins = mini(capacity, coins + maxi(0, capacity - max_coins))
	max_coins = capacity
	# O catálogo determina a ordem permanente dos slots, inclusive após recarga.
	var slot := 0
	for definition in PACK_DEFINITIONS:
		slot += definition.initial_offers
	for upgrade in progress.catalog.upgrades:
		if not progress.owns(upgrade.id):
			continue
		var kind: PackDefinition.Type
		match upgrade.effect:
			MasteryUpgrade.Effect.COMMON_OFFER: kind = PackDefinition.Type.COMMON
			MasteryUpgrade.Effect.RARE_OFFER: kind = PackDefinition.Type.RARE
			MasteryUpgrade.Effect.EPIC_OFFER: kind = PackDefinition.Type.EPIC
			_: continue
		if slot == _offers.size():
			_offers.append(PACK_DEFINITIONS[kind])
		if not _unlocked.has(kind):
			_unlocked.append(kind)
		slot += 1


func offer_count() -> int:
	return _offers.size()


func offer(slot: int) -> PackDefinition:
	return PACK_DEFINITIONS[_rerolled[slot]] if _rerolled.has(slot) else _offers[slot]


func price(slot: int) -> int:
	return offer(slot).price


func state(slot: int) -> OfferState:
	if slot < 0 or slot >= offer_count() or not _unlocked.has(offer(slot).type) or price(slot) > max_coins:
		return OfferState.LOCKED
	if _sold.has(slot):
		return OfferState.RESERVED
	if coins < price(slot):
		return OfferState.UNAFFORDABLE
	return OfferState.AVAILABLE


func reroll(rng: RandomNumberGenerator) -> bool:
	var refreshed: Dictionary[int, int] = {}
	for slot in offer_count():
		if slot in _sold or state(slot) == OfferState.LOCKED:
			continue
		var candidates: Array[PackDefinition.Type] = []
		for kind in _unlocked:
			if kind != offer(slot).type and PACK_DEFINITIONS[kind].price <= max_coins:
				candidates.append(kind)
		refreshed[slot] = offer(slot).type if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]
	if refreshed.is_empty():
		return false
	_rerolled.merge(refreshed, true)
	return true


func rerolled_offers() -> Dictionary:
	var serialized := {}
	for slot in _rerolled:
		serialized[str(slot)] = _rerolled[slot]
	return serialized


func restore_rerolled_offers(saved: Dictionary) -> bool:
	for key in saved:
		if not key is String or not key.is_valid_int():
			return false
		var slot := int(key)
		var kind := ProgressSave.number(saved[key], PACK_DEFINITIONS.size() - 1)
		if str(slot) != key or slot < 0 or slot >= offer_count() or kind < 0 \
				or kind not in _unlocked or PACK_DEFINITIONS[kind].price > max_coins:
			return false
		_rerolled[slot] = kind
	return true


func reservation_count() -> int:
	return _reserved.size()


func reservations() -> Array[PackDefinition]:
	return _reserved.duplicate()


func purchased_slots() -> Array[int]:
	return _sold.duplicate()


func buy(slot: int) -> bool:
	if state(slot) != OfferState.AVAILABLE:
		return false
	coins -= price(slot)
	_sold.append(slot)
	_reserved.append(offer(slot))
	return true


func consume_reservations() -> void:
	_reserved.clear()


func refill_coins() -> void:
	coins = max_coins


func renew_offers() -> void:
	_sold.clear()
	_rerolled.clear()
