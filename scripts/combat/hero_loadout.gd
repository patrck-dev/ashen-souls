class_name HeroLoadout
extends Resource

enum Rarity { LEGACY = -1, COMMON, RARE, EPIC }
const RARITY_NAMES: Array[String] = ["Common", "Rare", "Epic"]
const RARITY_COLORS: Array[Color] = [Color("#e5ddd2"), Color("#8dc8ee"), Color("#d4a4e3")]

@export var hero_class: HeroConfig:
	set(value):
		hero_class = value
		_resolve()

@export var rarity: Rarity = Rarity.LEGACY:
	set(value):
		rarity = value
		_resolve()

var effective_basic: HeroSkill
var effective_skill: HeroSkill
var mastery_cdr: float

var max_hp: float
var attack_damage: float
var move_speed: float
var attack_interval: float
var attack_reach: float
var projectile_speed: float


func rank_label() -> String:
	return hero_class.tier_label() if rarity == Rarity.LEGACY else "%s · %s" % [hero_class.tier_label(), RARITY_NAMES[rarity]]


func rank_color() -> Color:
	return hero_class.tier_color() if rarity == Rarity.LEGACY else RARITY_COLORS[rarity]


func _resolve() -> void:
	if not hero_class or hero_class.tier < 1 or hero_class.tier > HeroConfig.TIER_HP.size():
		max_hp = 0
		return
	var tier_index := hero_class.tier - 1
	var factor := hero_class.percent_per_point
	var rarity_bonus := maxi(0, rarity)
	max_hp = HeroConfig.TIER_HP[tier_index] + hero_class.hp_points + rarity_bonus
	attack_damage = HeroConfig.TIER_ATK[tier_index] + hero_class.attack_points + rarity_bonus
	move_speed = hero_class.move_speed * (1.0 + hero_class.move_speed_points * factor)
	attack_interval = hero_class.attack_interval / (1.0 + hero_class.attack_speed_points * factor)
	attack_reach = hero_class.attack_reach * (1.0 + hero_class.reach_points * factor)
	projectile_speed = hero_class.projectile_speed
