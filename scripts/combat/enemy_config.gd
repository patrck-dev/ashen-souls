class_name EnemyConfig
extends Resource

@export var texture: Texture2D
@export var sprite_offset_y: int
@export var tint: Color = Color.WHITE
@export var stats: EnemyStats
@export_range(0.0, 1.0) var knockback_scale := 1.0
@export var root_immune := false
@export_range(0.0, 1000.0, 1.0, "or_greater") var detection_radius: float = 120.0
