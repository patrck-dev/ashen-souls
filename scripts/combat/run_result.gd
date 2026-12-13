class_name RunResult
extends RefCounted

var outcome: RunProgress.Outcome
var context: ArenaCombat.Context
var elapsed_seconds: float
var enemy_kills: int
var species_kills: Dictionary[StringName, int]
var crystals: int
var mastery_points: int
var mastery_awarded: int
var level: int
var hero_deaths: int
var hero_survivors: int
var boss_defeated: bool
var tower_hp: int

var run_id: int
var new_record: bool
var discoveries: Array[String] = []
var awakenings: Array[StringName] = []
