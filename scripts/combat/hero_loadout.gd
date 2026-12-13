class_name HeroLoadout
extends Resource

enum Rarity { LEGACY = -1, COMMON, RARE, EPIC }
const RARITY_NAMES: Array[String] = ["Common", "Rare", "Epic"]
const RARITY_COLORS: Array[Color] = [Color("#e5ddd2"), Color("#8dc8ee"), Color("#d4a4e3")]
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")

@export var hero_class: HeroConfig:
	set(value):
		hero_class = value
		_invalidate()

@export var rarity: Rarity = Rarity.LEGACY:
	set(value):
		rarity = value
		_invalidate()

var effective_basic: HeroSkill:
	get:
		var profile := resolved_profile()
		return profile.basic if profile != null else null
var effective_skill: HeroSkill:
	get:
		var profile := resolved_profile()
		return profile.skill if profile != null else null
var mastery_cdr: float:
	get:
		var profile := resolved_profile()
		return profile.attributes.before_limits[&"ATTRIBUTE.mastery_cdr"] if profile != null else 0.0

var max_hp: float:
	get: return _attribute(&"ATTRIBUTE.max_hp")
var attack_damage: float:
	get: return _attribute(&"ATTRIBUTE.attack_damage")
var move_speed: float:
	get: return _attribute(&"ATTRIBUTE.move_speed")
var attack_interval: float:
	get: return _attribute(&"ATTRIBUTE.attack_interval")
var attack_reach: float:
	get: return _attribute(&"ATTRIBUTE.attack_reach")
var projectile_speed: float:
	get: return _attribute(&"ATTRIBUTE.projectile_speed")

var _upgrades: Array[MasteryUpgrade] = []
var _mastery_modifiers: Array[AttributeResolver.Modifier] = []
var _inheritance: ADAPTER.SummonInheritance
var _profile: ADAPTER.HeroProfile
var _resolved := false
var has_individual_upgrades := false


static func for_summon(config: HeroConfig, inheritance: ADAPTER.SummonInheritance) -> HeroLoadout:
	var setup := HeroLoadout.new()
	setup.hero_class = config
	setup._inheritance = inheritance
	return setup


func with_upgrades(upgrades: Array[MasteryUpgrade],
		modifiers: Array[AttributeResolver.Modifier] = []) -> HeroLoadout:
	var setup := HeroLoadout.new()
	setup.hero_class = hero_class
	setup.rarity = rarity
	setup._inheritance = _inheritance
	setup._upgrades = upgrades.duplicate()
	setup._mastery_modifiers = modifiers.duplicate()
	setup.has_individual_upgrades = not modifiers.is_empty()
	for upgrade in upgrades:
		if upgrade.effect == MasteryUpgrade.Effect.HERO_MASTERY:
			setup.has_individual_upgrades = true
			break
	return setup


func resolved_profile() -> ADAPTER.HeroProfile:
	if not _resolved:
		_resolved = true
		if hero_class == null:
			return null
		var profile := ADAPTER.resolve_hero(hero_class, rarity, HeroSkill.basic_for_class(hero_class.id),
			HeroSkill.for_class(hero_class.id), _upgrades, null, _inheritance, _mastery_modifiers)
		if not profile.attributes.errors.is_empty():
			push_warning("Ficha rejeitada (%s): %s" % [hero_class.id, str(profile.attributes.errors)])
		elif profile.attributes.values[&"ATTRIBUTE.max_hp"] <= 0.0 \
				or profile.attributes.values[&"ATTRIBUTE.attack_interval"] <= 0.0:
			push_warning("Ficha rejeitada (%s): HP ou intervalo inválido." % hero_class.id)
		else:
			_profile = profile
	return _profile


func _invalidate() -> void:
	_resolved = false
	_profile = null


func _attribute(key: StringName) -> float:
	var profile := resolved_profile()
	return profile.attributes.values[key] if profile != null else 0.0


func rank_label() -> String:
	return hero_class.tier_label() if rarity == Rarity.LEGACY else "%s · %s" % [hero_class.tier_label(), RARITY_NAMES[rarity]]


func rank_color() -> Color:
	return hero_class.tier_color() if rarity == Rarity.LEGACY else RARITY_COLORS[rarity]
