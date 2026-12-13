extends RefCounted

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const VERSION := 1
const MAX_MISSES := 2

var _owned: Array[StringName] = []
var _equipped: Array[StringName] = []
var _misses := 0
var _receipt: Dictionary = {}


static func valid_ids(ids: Variant, limit: int) -> bool:
	if not ids is Array or ids.size() > limit:
		return false
	var seen := {}
	for id in ids:
		if not (id is String or id is StringName) or not Catalog.ENTRIES.has(id) or seen.has(StringName(id)):
			return false
		seen[StringName(id)] = true
	return true


func collection() -> Array[StringName]:
	return _owned.duplicate()


func equipment() -> Array[StringName]:
	return _equipped.duplicate()


func snapshot() -> Dictionary:
	return {"version": VERSION, "owned": collection(), "equipped": equipment(),
		"misses": _misses, "receipt": _receipt.duplicate(true)}


func restore(data: Variant, capacity: int, cycle: int, allow_fixture := false) -> bool:
	if not data is Dictionary or data.get("version") != VERSION or capacity < 1 or capacity > 4:
		return false
	var owned: Variant = data.get("owned")
	var equipped: Variant = data.get("equipped")
	var misses := ProgressSave.number(data.get("misses"), MAX_MISSES)
	var receipt: Variant = data.get("receipt")
	if not valid_ids(owned, Catalog.ENTRIES.size()) or not valid_ids(equipped, capacity) \
			or misses < 0 or not receipt is Dictionary:
		return false
	if misses != 0 and (owned.is_empty() or owned.size() == Catalog.ENTRIES.size()):
		return false
	for id in equipped:
		if id not in owned:
			return false
	if not receipt.is_empty():
		var committed_cycle := ProgressSave.number(receipt.get("cycle"))
		if committed_cycle < 1 or committed_cycle >= cycle or not _valid_receipt(receipt, misses):
			return false
		var id: StringName = receipt.id
		if owned.is_empty() or (id != &"" and id not in owned):
			return false
	elif not allow_fixture and not owned.is_empty():
		return false
	_owned.assign(owned)
	_equipped.assign(equipped)
	_misses = misses
	_receipt = _normalized_receipt(receipt)
	return true


func set_equipment(ids: Array, capacity: int) -> bool:
	if capacity < 1 or capacity > 4 or not valid_ids(ids, capacity):
		return false
	for id in ids:
		if id not in _owned:
			return false
	_equipped.assign(ids)
	return true


func apply_confirmed(receipt: Dictionary, cycle: int) -> bool:
	if receipt.is_empty():
		return true
	if _receipt.get("cycle", 0) == cycle:
		return _valid_receipt(receipt, _misses) and _receipt == _normalized_receipt(receipt)
	var misses := ProgressSave.number(receipt.get("misses"), MAX_MISSES)
	if receipt.get("cycle") != cycle or _receipt.get("cycle", 0) > cycle \
			or not _valid_receipt(receipt, misses) or misses < 0 \
			or _owned.size() == Catalog.ENTRIES.size():
		return false
	var id: StringName = receipt.id
	if id == &"":
		if _owned.is_empty() or _misses >= MAX_MISSES or misses != _misses + 1:
			return false
	elif id in _owned:
		return false
	else:
		_owned.append(id)
	_misses = misses
	_receipt = _normalized_receipt(receipt)
	return true


static func _normalized_receipt(receipt: Dictionary) -> Dictionary:
	if receipt.is_empty():
		return {}
	return {"cycle": int(receipt.cycle), "chest": int(receipt.chest), "boss": StringName(receipt.boss),
		"id": StringName(receipt.id), "misses": int(receipt.misses)}


static func _valid_receipt(receipt: Dictionary, misses: int) -> bool:
	var id: Variant = receipt.get("id")
	return ProgressSave.number(receipt.get("cycle")) > 0 and ProgressSave.number(receipt.get("chest")) > 0 \
		and receipt.get("boss") in GreaterBossSpec.IDS \
		and receipt.get("misses") == misses and (id is String or id is StringName) \
		and ((id == &"" and misses > 0) or (Catalog.ENTRIES.has(id) and misses == 0))
