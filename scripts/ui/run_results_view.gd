class_name RunResultsView
extends Control

signal action_requested

const RELICS := preload("res://scripts/session/relic_catalog.gd")
const ASHES := preload("res://data/ui/ashes_cinematic.tres")
const SOULS := preload("res://data/ui/souls_cinematic.tres")
const ROMAN := ["I", "II", "III", "IV", "V"]

@export var victory_art: Texture2D
@export var defeat_art: Texture2D

@onready var action: Button = %Action
@onready var discoveries: Label = %Discoveries
@onready var save_state: Label = %SaveState

var confirmed := false


func _ready() -> void:
	action.pressed.connect(action_requested.emit)
	%AshIcon.texture = ASHES
	%SoulIcon.texture = SOULS


func present(journey: CombatJourney, result: RunResult, choices: SoulChoices,
		profile: SoulContractProfile, before: Dictionary, settled: bool) -> void:
	var victorious := journey.ending == CombatJourney.Ending.VICTORY
	var art := $Backdrop/Art as TextureRect
	art.texture = victory_art if victorious else defeat_art
	%Outcome.text = &"RESULT_VICTORY" if victorious else &"RESULT_DEFEAT"
	%Depth.text = tr(&"ARENA_RESULT_DEPTH") % [ROMAN[journey.depth_index], ROMAN.back()]
	%Duration.text = tr(&"ARENA_RESULT_DURATION") % ArenaRunHUD.clock(result.elapsed_seconds)
	var boss_count := 0
	for boss in SoulContractProfile.Bestiary.CATALOG.planned_bosses:
		boss_count += result.species_kills.get(boss.id, 0)
	var monster_count := 0
	for monster in SoulContractProfile.Bestiary.CATALOG.lightweight_pool:
		monster_count += result.species_kills.get(monster.id, 0)
	%Kills.text = tr(&"ARENA_RESULT_KILLS") % [monster_count, boss_count]
	%Team.text = tr(&"ARENA_RESULT_TEAM") % [result.hero_survivors, result.hero_deaths]
	%Ashes.text = "%d  %s" % [choices.total_ashes, tr(&"SANCTUARY_ASHES")]
	%Souls.text = "%d  %s" % [choices.total_hero_souls, tr(&"SANCTUARY_SOULS")]
	var highlights := PackedStringArray()
	if settled:
		var found := 0
		var mastered := 0
		for id in profile.bestiary.totals:
			found += int(not before.totals.has(id))
		for id in profile.bestiary.unlocked:
			mastered += int(id not in before.unlocked)
		highlights.append(tr(&"P12_RESULTS") % [found, mastered])
		if not result.awakenings.is_empty():
			var names := PackedStringArray()
			for id in result.awakenings:
				names.append(tr(HeroConfig.name_key(id)))
			highlights.append(tr(&"P06_NEW_AWAKENINGS") % ", ".join(names))
		if not choices.confirmed_relic.is_empty() and choices.confirmed_relic in profile.relic_collection():
			highlights.append(tr(&"P113_NEW") % RELICS.localized(choices.confirmed_relic, "name"))
	discoveries.text = "\n".join(highlights)
	discoveries.visible = not highlights.is_empty()
	confirmed = settled
	save_state.text = tr(&"ARENA_RESULT_SAVED") if settled else tr(&"ARENA_RESULT_PENDING")
	if not settled and not profile.notice.is_empty():
		save_state.text += "\n" + tr(profile.notice)
	action.text = &"ARENA_BACK_SANCTUARY" if settled else &"P04_RETRY"
	%BackHint.visible = settled
	show()
	action.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and confirmed and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		action_requested.emit()
