class_name MasteryUpgrade
extends Resource

enum Effect {
	NONE, COIN_CAPACITY, COMMON_OFFER, RARE_OFFER, EPIC_OFFER, KNIGHT_HP, DRAG_TENTHS, TOWER_HP, MASTERY_PERCENT,
	TOWER_ATK, TOWER_SPEED_PERCENT, HERO_REACH, HERO_ATK, HERO_MOVE, HERO_PROJECTILE, HERO_HP,
	COMMON_TIER, RARE_TIER, EPIC_TIER, HERO_MASTERY,
}

@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var group: StringName
@export var center: Vector2i
@export var icon: Texture2D
@export_range(1, 999) var cost: int = 5
@export var requires: Array[StringName] = []
@export var effect: Effect
@export var amount: int

enum Target { LOADOUT, BASIC, SKILL }
enum Operation { ADD, MULTIPLY, SET }

const ATTRIBUTES := [&"max_hp", &"attack_damage", &"attack_interval", &"attack_reach",
	&"move_speed", &"projectile_speed", &"mastery_cdr"]
const ACTION_PARAMETERS := [&"damage", &"reach", &"radius", &"width", &"limit",
	&"duration", &"secondary", &"knockback", &"magnitude", &"blessing_power", &"vulnerability"]

@export var hero_id: StringName
@export var hero_tier: int
@export var hero_order: int
@export var target: Target
@export var parameter: StringName
@export var operation: Operation
@export var value: float


func apply_modifier(setup: HeroLoadout) -> void:
	var recipient: Object = setup
	match target:
		Target.BASIC: recipient = setup.effective_basic
		Target.SKILL: recipient = setup.effective_skill
	var previous := float(recipient.get(parameter))
	var result := value
	match operation:
		Operation.ADD: result = previous + value
		Operation.MULTIPLY: result = previous * value
	if parameter == &"limit":
		recipient.set(parameter, int(result))
	else:
		recipient.set(parameter, result)
