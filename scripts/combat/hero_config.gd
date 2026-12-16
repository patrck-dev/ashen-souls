class_name HeroConfig
extends Resource

enum Attack { MELEE, MAGIC, ARROW }

const TIER_HP: Array[int] = [4, 7, 9]
const TIER_ATK: Array[int] = [2, 3, 4]
const TIER_COLORS: Array[Color] = [Color("#e5ddd2"), Color("#8dc8ee"), Color("#d4a4e3")]

@export var id: StringName
@export var texture: Texture2D
@export var sprite_offset_y: int
@export var animation: HeroAnimation
@export_range(1, 3) var tier: int = 1
## Zero usa o HP legado do tier e os pontos de classe.
@export_range(0.0, 9999.0, 0.01) var base_max_hp: float = 0.0
@export_range(0, 10) var hp_points: int
@export_range(0, 10) var attack_points: int
@export_range(0, 10) var move_speed_points: int
@export_range(0, 10) var attack_speed_points: int
@export_range(0, 10) var reach_points: int
@export_range(0.0, 1.0, 0.01) var percent_per_point: float = 0.10
@export var attack: Attack
@export_range(0.05, 30.0) var attack_interval: float = 1.5
@export_range(1.0, 360.0) var attack_reach: float = 40.0
@export_range(1.0, 400.0) var move_speed: float = 75.0
@export_range(1.0, 1000.0) var projectile_speed: float = 300.0
@export_range(1.0, 2000.0) var detection_radius: float = 273.0
@export_range(1.0, 400.0) var patrol_speed: float = 24.0
@export_range(0.1, 30.0) var patrol_interval: float = 2.0


## A chave pertence à apresentação. O ID continua sendo a referência do gameplay.
static func name_key(class_id: StringName) -> StringName:
	return StringName("HERO_%s_NAME" % String(class_id).to_upper())


func tier_label() -> String:
	return "Tier %d" % tier


func tier_color() -> Color:
	return TIER_COLORS[tier - 1]
