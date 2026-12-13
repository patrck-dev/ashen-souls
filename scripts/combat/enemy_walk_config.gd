class_name EnemyWalkConfig
extends Resource

@export var enabled := true
@export_range(0.0, 15.0, 0.1) var sway_degrees := 3.0
## Pixels na escala da arte de referência, antes da escala do Sprite2D.
@export_range(0.0, 8.0, 0.1) var bob_pixels := 2.0
@export_range(0.0, 10.0, 0.1) var steps_per_second := 2.5
@export_range(0.0, 0.08, 0.001) var settle_seconds := 0.08
@export_range(0.0, 5.0, 0.1) var minimum_speed := 1.0
@export_range(1.0, 5.0, 0.1) var maximum_speed_ratio := 2.0
