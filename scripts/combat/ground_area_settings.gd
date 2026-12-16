@tool
extends Resource
## Projeção compartilhada pelas áreas circulares de chão.

var axis_scale := Vector2(1.0, 0.5)
var inverse_y_ratio_squared := 4.0

@export_range(0.05, 1.0, 0.01, "or_greater") var ground_area_y_ratio := 0.5:
	set(value):
		ground_area_y_ratio = maxf(value, 0.05)
		axis_scale.y = ground_area_y_ratio
		inverse_y_ratio_squared = 1.0 / (ground_area_y_ratio * ground_area_y_ratio)
		emit_changed()
