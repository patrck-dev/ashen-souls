class_name TimeDistortionProfile
extends Resource

@export_group("Gameplay")
@export_range(0, 1000, 1) var common_speed := 5.0
@export var affects_bosses := true
@export_range(0.05, 1.0, 0.01) var boss_speed_factor := 0.15

@export_group("Presentation")
@export var tint := Color("#7936d8")
@export_range(0, 1, 0.01) var opacity := 0.78
@export_range(0, 1, 0.01) var desaturation := 0.18
@export_range(0, 1, 0.01) var vignette := 0.58
@export_range(0.05, 3, 0.05) var fade_in := 0.35
@export_range(0.05, 3, 0.05) var fade_out := 0.5
@export_range(0, 0.3, 0.01) var pulse := 0.03

@export var chromatic_enabled := false
@export_range(0.0, 0.04, 0.001) var chromatic_intensity := 0.012
