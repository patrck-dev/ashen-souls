class_name EnemySpecies
extends Resource

enum Kind { COMMON, BOSS, EVENT_SPECIAL }
enum Runtime { CATALOG_ONLY, LIGHTWEIGHT_E11, PROVISIONAL_BOSS }

@export var id: StringName
@export var kind: Kind
@export var runtime: Runtime
@export var bestiary_eligible: bool
@export var legacy_sheet: Texture2D
@export_range(0.25, 4.0, 0.25) var visual_scale: float = 1.0
@export var catalog_level: int
@export var threat_cost: int
@export var catalog_stats: EnemyStats
