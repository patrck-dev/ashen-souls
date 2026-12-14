class_name HeroSkill
extends RefCounted

enum Action { SINGLE, MISSILE, TWIN, CONE, CIRCLE, HEAL, ANTHEM, JUDGMENT,
	LINE, GRASP, SUMMON, FLASK, TARGET_AREA }

const CATALOG := preload("res://data/hero_skills.json")
const BASIC_CATALOG := preload("res://data/hero_basic_attacks.json")
static var _basics: Dictionary[StringName, HeroSkill] = {}
static var _skills: Dictionary[StringName, HeroSkill] = {}

var id: StringName
var title: String
var description: String
var action: Action
var damage := 1.0
var cooldown := 0.0
var radius := 0.0
var reach := 0.0
var reach_multiplier := 1.0
var width := 0.0
var limit := 1
var pulse_limit_bonus := 0
var duration := 0.0
var magnitude := 0.0
var blessing_power := 0.15
var secondary := 0.0
var interval := 0.0
var hits := 1
var angle := 0.0
var tick_interval := 1.0
var color: Color


static func for_class(class_id: StringName) -> HeroSkill:
	return _find(class_id, CATALOG, _skills)


static func basic_for_class(class_id: StringName) -> HeroSkill:
	return _find(class_id, BASIC_CATALOG, _basics)


static func _find(class_id: StringName, catalog: JSON, entries: Dictionary[StringName, HeroSkill]) -> HeroSkill:
	if entries.is_empty():
		for key: String in catalog.data:
			var row: Dictionary = catalog.data[key]
			var skill := HeroSkill.new()
			for field: String in row:
				if field != "color" and field != "action":
					skill.set(field, row[field])
			skill.action = Action[String(row.action).to_upper()]
			skill.color = Color(row.color)
			entries[StringName(key)] = skill
	return entries.get(class_id)


func display_title() -> String:
	return tr("SKILL_" + id.to_upper() + "_NAME") if not id.is_empty() else title


func display_description() -> String:
	return tr("SKILL_" + id.to_upper() + "_DESCRIPTION") if not description.is_empty() else ""


func type_label() -> String:
	return tr("P094_SKILL" if cooldown > 0.0 else "P094_BASIC")


func attack_reach(setup: HeroLoadout) -> float:
	return attack_reach_for(setup.attack_reach, setup.hero_class.attack_reach)


func attack_reach_for(reach_value: float, baseline: float) -> float:
	if action == Action.CIRCLE:
		return radius
	return AttributeResolver.attack_reach(reach_value, baseline, reach, reach_multiplier)




func copy() -> HeroSkill:
	var result := HeroSkill.new()
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.set(property.name, get(property.name))
	return result


func leaves_damage_area() -> bool:
	return action == Action.GRASP or (action == Action.FLASK and duration > 0.0)
