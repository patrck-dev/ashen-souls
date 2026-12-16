class_name SkillStatus
extends RefCounted

var remaining: float
var source: int
var magnitude: float
var secondary_magnitude: float
var tick_damage: float
var interval: float
var next_tick: float
var ticks: int
var pulse: Callable


func _init(duration: float, owner_id: int, strength: float = 0.0) -> void:
	remaining = duration
	source = owner_id
	magnitude = strength

