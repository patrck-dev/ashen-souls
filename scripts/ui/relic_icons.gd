extends RefCounted

const Catalog := preload("res://scripts/session/relic_catalog.gd")
const ICONS := {
	&"war": preload("res://data/mastery/icons/heroes_atk.tres"),
	&"protection": preload("res://data/mastery/icons/heroes_hp.tres"),
	&"sanctuary": preload("res://data/mastery/icons/tower_hp.tres"),
	&"arcane": preload("res://data/mastery/icons/heroes_reach.tres"),
	&"soul": preload("res://data/mastery/icons/offer_1.tres"),
}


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
