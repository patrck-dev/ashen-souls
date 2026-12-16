extends Resource

@export_group("Soul Bar")
@export_range(1, 1000, 1, "or_greater") var soul_bar_initial: int
@export_range(1, 1000, 1, "or_greater") var soul_bar_increment: int

@export_group("XP acumulada")
@export_range(1.0, 10000.0, 0.25, "or_greater") var level_2_xp: float
@export_range(1.0, 10000.0, 0.25, "or_greater") var level_3_xp: float
@export_range(1.0, 10000.0, 0.25, "or_greater") var level_4_xp: float
@export_range(1.0, 10000.0, 0.25, "or_greater") var level_5_xp: float


func xp_thresholds() -> PackedFloat64Array:
	return PackedFloat64Array([level_2_xp, level_3_xp, level_4_xp, level_5_xp])
