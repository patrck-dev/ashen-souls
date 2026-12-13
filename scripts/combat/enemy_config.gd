class_name EnemyConfig
extends Resource

@export var texture: Texture2D
@export var sprite_offset_y: int
@export var tint: Color = Color.WHITE
@export var stats: EnemyStats
@export_range(0.0, 1000.0, 1.0, "or_greater") var detection_radius: float = 120.0
## Centro do apoio visível em coordenadas locais da pose neutra, sem espelhamento.
@export var walk_feet := Vector2.ZERO
## Escala do recorte em relação à arte de referência de 64 px.
@export_range(0.1, 4.0, 0.01) var walk_art_scale := 1.0
@export var walk: EnemyWalkConfig
