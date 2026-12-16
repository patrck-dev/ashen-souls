class_name SoulCardStyle
extends Resource

@export_group("Layout")
## The original 2:3 faces fit inside these bounds.
@export var card_bounds := Vector2(272, 408)
@export_range(0, 128, 1) var spacing := 36.0
@export var viewport_margin := Vector2(40, 38)
@export_range(0, 144, 1) var prompt_clearance := 44.0
@export_range(0, 180, 1) var prompt_top := 108.0
@export_range(0, 48, 1) var combat_stage_offset := 18.0
@export var inner_margin := Vector2(30, 27)
## Regions use fractions of the area inside the inner margins.
@export var title_region := Rect2(0.0, 0.041, 1.0, 0.177)
@export var illustration_region := Rect2(0.0, 0.221, 1.0, 0.415)
@export var illustration_offset := Vector2.ZERO
@export_range(0.25, 2, 0.05) var illustration_scale := 1.0
@export var description_region := Rect2(0.02, 0.633, 0.96, 0.232)
@export var tag_region := Rect2(0.0, 0.868, 1.0, 0.070)
@export_range(12, 42, 1) var title_font_size := 21
@export_range(12, 30, 1) var body_font_size := 18
@export_range(10, 28, 1) var tag_font_size := 15
@export var emphasis_color := Color("#ffd487")
@export var category_colors: Array[Color] = [
	Color("#f39880"), Color("#91d6ac"), Color("#e9c475"),
	Color("#d6a6ec"), Color("#e5ddd2"), Color("#9cbfe5"),
]
@export var contract_colors: Array[Color] = [
	Color("#e5ddd2"), Color("#8dc8ee"), Color("#d4a4e3"),
]

@export_group("Motion")
@export_range(0.01, 3, 0.01) var entry_duration := 0.22
@export_range(0, 1, 0.01) var entry_stagger := 0.065
@export_range(0.01, 3, 0.01) var flip_duration := 0.25
@export_range(0, 20, 0.5) var floating_amplitude := 4.0
@export_range(0.1, 10, 0.1) var floating_period := 2.8
@export_range(0, 3, 0.1) var floating_rotation := 0.0
@export_range(1, 1.35, 0.01) var hover_scale := 1.08
@export_range(0, 50, 1) var hover_lift := 8.0
@export_range(0.01, 2, 0.01) var hover_duration := 0.15
@export_range(1, 2, 0.01) var selection_scale := 1.25
@export_range(0.01, 2, 0.01) var selection_duration := 0.25
@export_range(0.01, 2, 0.01) var rejected_exit := 0.30
@export_range(0.0, 1.0, 0.01) var overlay_opacity := 0.55
@export var entry_curve: Tween.TransitionType = Tween.TRANS_CUBIC
@export var flip_curve: Tween.TransitionType = Tween.TRANS_SINE
@export var interaction_curve: Tween.TransitionType = Tween.TRANS_CUBIC
@export var exit_curve: Tween.TransitionType = Tween.TRANS_QUAD
@export var selection_sound: AudioStream
@export_range(-40, 0, 0.5) var sound_volume_db := -17.0

@export_group("Ashen Burn")
@export_range(0.01, 3, 0.01) var burn_duration := 0.70
@export_range(0, 1, 0.01) var burn_intensity := 0.88
@export var burn_red := Color("#ae2920")
@export var burn_orange := Color("#f56a32")
@export var burn_gold := Color("#ffd579")
@export var ash_color := Color("#55504b")
@export_range(0, 60, 1) var particles := 26


func face_size() -> Vector2:
	var width := minf(card_bounds.x, card_bounds.y * 2.0 / 3.0)
	return Vector2(width, width * 1.5).round()
