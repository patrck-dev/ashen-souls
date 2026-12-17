class_name SoulCardEffect
extends Resource

enum Target { RANDOM_POSITION, ENEMY_CLUSTER, BOSS_PRIORITY, WOUNDED_HERO_CLUSTER, ALL_LIVING_HEROES, TOWER }
enum Visual { METEOR, LIGHTNING, FIRE, FREEZE, BLACK_HOLE, ARROWS, HEALING, SACRED, FURY, GUARDIAN, TOWER, RENEWAL }

@export var sprite: CardEffectSprite
@export var summon_reference: HeroConfig
@export var summon_ring_radius := 116.0
@export var travel_speed := 0.0
@export var retarget_interval := 0.5
@export var retarget_radius := 220.0
@export var time_distortion: TimeDistortionProfile

@export_group("Gameplay")
@export var target := Target.ENEMY_CLUSTER
## Horizontal ground-space radii around the tower. A zero maximum retains legacy targeting.
@export_range(0, 1000, 1, "or_greater") var activation_min_radius := 0.0
@export_range(0, 1000, 1, "or_greater") var activation_max_radius := 0.0
@export var first_impact_cluster := false
@export_range(0, 999, 0.01, "or_greater") var damage := 0.0
@export_range(0, 999, 0.1, "or_greater") var boss_damage := 0.0
@export_range(0, 1000, 1, "or_greater") var radius := 0.0
@export_range(0, 60, 0.1, "or_greater") var duration := 0.0
@export_range(0.05, 10, 0.05) var pulse_interval := 1.0
@export_range(0, 30, 1) var impact_count := 0
@export_range(0.05, 10, 0.05) var impact_interval := 0.6
@export_range(0, 1, 0.01) var healing := 0.0
@export_range(0, 1, 0.01) var attack_bonus := 0.0
@export_range(0, 1, 0.01) var attack_speed_bonus := 0.0
@export_range(0, 1, 0.01) var damage_reduction := 0.0

@export_range(0, 300, 1) var pull_speed := 0.0
@export_range(0, 100, 1) var pull_stop_radius := 12.0
@export_range(0, 120, 1) var pulse_limit := 0
@export_range(0, 1, 0.01) var freeze_movement := 0.0
@export_range(1, 3, 0.01) var freeze_damage_received := 1.2

@export_group("Visual")
@export var core_color := Color("#0a050f")
@export var freeze_tint_color := Color(0.556863, 0.847059, 1, 1)
@export_range(0, 1, 0.01) var freeze_tint_strength := 1.0
@export var visual := Visual.METEOR
@export var color := Color("#efa554")
@export_range(0, 1, 0.01) var opacity := 0.38
@export_range(0.5, 8, 0.5) var outline := 2.0
## Scales decorative accents. The outline of an area always uses its gameplay radius.
@export_range(0.25, 3, 0.05) var visual_scale := 1.0
@export_range(0.05, 3, 0.05) var visual_duration := 0.45
@export_range(0, 3, 0.05) var area_fade_in := 0.0
@export_range(0, 3, 0.05) var area_fade_out := 0.0
@export_range(0, 12, 1) var z_index := 6
