class_name HeroCollection
extends RefCounted

var counts: Dictionary[String, int] = {}
var unread: Array[String] = []


static func key_for(id: StringName, rarity: int) -> String:
	return "%s/%d" % [id, rarity]


func record(setup: HeroLoadout) -> bool:
	if setup.rarity == HeroLoadout.Rarity.LEGACY:
		return false
	var key := key_for(setup.hero_class.id, setup.rarity)
	var count: int = counts.get(key, 0)
	counts[key] = count + 1
	if count == 0:
		unread.append(key)
	return count == 0


func count_for(id: StringName, rarity: int) -> int:
	return counts.get(key_for(id, rarity), 0)


func has_news(id: StringName) -> bool:
	for rarity in 3:
		if unread.has(key_for(id, rarity)):
			return true
	return false


func mark_read(id: StringName) -> bool:
	var before := unread.size()
	for rarity in 3:
		unread.erase(key_for(id, rarity))
	return unread.size() < before


func restore(saved: Variant, news: Variant, pool: PackPool) -> bool:
	if not saved is Dictionary or not news is Array:
		return false
	var allowed: Dictionary[String, bool] = {}
	for hero in pool.classes:
		for rarity in 3:
			allowed[key_for(hero.id, rarity)] = true
	for key: Variant in saved:
		var count := ProgressSave.number(saved[key])
		if not key is String or not allowed.has(key) or count <= 0:
			return false
		counts[key] = count
	for key: Variant in news:
		if not key is String or not counts.has(key) or unread.has(key):
			return false
		unread.append(key)
	return true
