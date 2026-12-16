class_name LegacyAttributeAdapter
extends RefCounted
## Traduz os recursos legados em operações do AttributeResolver sem alterar os recursos.

const R := preload("res://scripts/combat/attribute_resolver.gd")
const SKILL_CDR_MAX := 0.25
const STAGGER_REDUCTION_MAX := 0.25
const ACTION_FIELDS := [&"damage", &"cooldown", &"radius", &"reach", &"reach_multiplier",
	&"width", &"limit", &"duration", &"magnitude", &"blessing_power", &"secondary",
	&"interval", &"hits", &"angle", &"tick_interval", &"pulse_limit_bonus"]


class Conditions:
	## Valores já selecionados pelos donos dos status. Nenhum relógio é mantido aqui.
	var blessing: float
	var anthem: float
	var lab_skill_cdr: float
	var stagger_reduction: float
	var stagger_active: bool


class HeroProfile:
	var attributes: R.Resolution
	var basic: HeroSkill
	var skill: HeroSkill
	var basic_reach: float
	var skill_reach: float
	var skill_cooldown: float

	func nominal_basic_interval() -> float:
		var interval := attributes.value(R.Scope.ATTRIBUTE, &"attack_interval")
		var clock_rate := attributes.value(R.Scope.ATTRIBUTE, &"basic_clock_rate")
		return interval / clock_rate if clock_rate > 0.0 else INF

	func nominal_basic_frequency() -> float:
		var interval := nominal_basic_interval()
		return 1.0 / interval if interval > 0.0 else 0.0


class TowerReference:
	var max_hp: float
	var attack_damage: int
	var attack_interval: float
	var attack_reach: float
	var projectile_speed: float

	func _init(hp: float, damage: int, interval: float, reach: float, speed: float) -> void:
		max_hp = hp
		attack_damage = damage
		attack_interval = interval
		attack_reach = reach
		projectile_speed = speed


class TowerProfile:
	var attributes: R.Resolution
	var attack_damage: int

	func nominal_basic_frequency() -> float:
		var interval := attributes.value(R.Scope.ATTRIBUTE, &"attack_interval")
		return 1.0 / interval if interval > 0.0 else 0.0


class SummonInheritance:
	var max_hp: float
	var attack_damage: float
	var basic_frequency: float


static func capture_summon_inheritance(profile: HeroProfile) -> SummonInheritance:
	if profile == null or profile.skill == null or profile.skill.action != HeroSkill.Action.SUMMON:
		return null
	return summon_inheritance(profile.attributes.value(R.Scope.ATTRIBUTE, &"max_hp"),
		profile.attributes.value(R.Scope.ATTRIBUTE, &"attack_damage"), profile.skill)


static func summon_inheritance(max_hp: float, cast_power: float, skill: HeroSkill) -> SummonInheritance:
	var inheritance := SummonInheritance.new()
	inheritance.max_hp = max_hp * skill.magnitude
	inheritance.attack_damage = cast_power * skill.damage
	return inheritance


static func resolve_hero(config: HeroConfig, rarity: int, basic_reference: HeroSkill,
		skill_reference: HeroSkill, upgrades: Array[MasteryUpgrade] = [],
		conditions: Conditions = null, inheritance: SummonInheritance = null,
		mastery_modifiers: Array[R.Modifier] = []) -> HeroProfile:
	var profile := HeroProfile.new()
	if config == null or config.tier < 1 or config.tier > HeroConfig.TIER_HP.size() \
			or rarity < -1 or rarity > 2 or config.attack_reach <= 0.0:
		profile.attributes = R.Resolution.new()
		profile.attributes.errors.append("Referência de herói inválida.")
		return profile

	var tier_index := config.tier - 1
	var baseline: Dictionary[StringName, float] = {
		&"ATTRIBUTE.max_hp": config.base_max_hp if config.base_max_hp > 0.0 else HeroConfig.TIER_HP[tier_index],
		&"ATTRIBUTE.attack_damage": HeroConfig.TIER_ATK[tier_index],
		&"ATTRIBUTE.attack_interval": config.attack_interval,
		&"ATTRIBUTE.move_speed": config.move_speed,
		&"ATTRIBUTE.attack_reach": config.attack_reach,
		&"ATTRIBUTE.detection_radius": config.detection_radius,
		&"ATTRIBUTE.projectile_speed": config.projectile_speed,
		&"ATTRIBUTE.mastery_cdr": 0.0,
		&"ATTRIBUTE.basic_clock_rate": 1.0,
		&"ATTRIBUTE.stagger_reduction": 0.0,
		&"ATTRIBUTE.mastery_damage_reduction": 0.0,
		&"ATTRIBUTE.mastery_basic_frequency": 0.0,
		&"ATTRIBUTE.mastery_skill_cdr_bonus": 0.0,
		&"ATTRIBUTE.mastery_basic_reach": 0.0,
		&"ATTRIBUTE.mastery_basic_damage": 0.0,
		&"ATTRIBUTE.mastery_summon_frequency": 0.0,
	}
	_add_action_reference(baseline, R.Scope.BASIC, basic_reference)
	_add_action_reference(baseline, R.Scope.SKILL, skill_reference)
	var operations := _class_operations(config, rarity)
	if inheritance != null:
		operations.append(R.Modifier.new(&"summon_inheritance", R.Scope.ATTRIBUTE, &"max_hp",
			R.Operation.SET, inheritance.max_hp, R.Stage.SCOPED))
		operations.append(R.Modifier.new(&"summon_inheritance", R.Scope.ATTRIBUTE, &"attack_damage",
			R.Operation.SET, inheritance.attack_damage, R.Stage.SCOPED))
		if inheritance.basic_frequency > 0.0:
			operations.append(R.Modifier.new(&"summon_inheritance", R.Scope.ATTRIBUTE, &"attack_interval",
				R.Operation.FREQUENCY, inheritance.basic_frequency))
	operations.append_array(mastery_modifiers)
	for upgrade in upgrades:
		if inheritance == null:
			if upgrade != null and upgrade.effect == MasteryUpgrade.Effect.HERO_MASTERY \
					and upgrade.hero_id == config.id and (upgrade.operation not in MasteryUpgrade.Operation.values() \
					or upgrade.target not in MasteryUpgrade.Target.values()):
				profile.attributes = R.Resolution.new()
				profile.attributes.errors.append("Operação ou escopo inválido: %s" % upgrade.id)
				return profile
			_add_hero_upgrade(operations, upgrade, config)
	if conditions != null:
		_add_conditions(operations, conditions)
	var limits: Dictionary[StringName, R.Bounds] = {
		&"ATTRIBUTE.mastery_cdr": R.Bounds.new(0.0, SKILL_CDR_MAX),
		&"ATTRIBUTE.stagger_reduction": R.Bounds.new(0.0, STAGGER_REDUCTION_MAX),
	}
	profile.attributes = R.resolve(R.Reference.new(baseline), operations, limits)
	if not profile.attributes.errors.is_empty():
		return profile
	profile.basic = _copy_action(profile.attributes, R.Scope.BASIC, basic_reference)
	profile.skill = _copy_action(profile.attributes, R.Scope.SKILL, skill_reference)
	var reach := profile.attributes.value(R.Scope.ATTRIBUTE, &"attack_reach")
	profile.basic_reach = _effective_reach(profile.basic, reach, config.attack_reach) \
		* (1.0 + profile.attributes.value(R.Scope.ATTRIBUTE, &"mastery_basic_reach"))
	profile.skill_reach = _effective_reach(profile.skill, reach, config.attack_reach)
	if profile.skill != null:
		profile.skill_cooldown = effective_skill_cooldown(profile.skill.cooldown,
			profile.attributes.value(R.Scope.ATTRIBUTE, &"mastery_cdr"))
	return profile


## Composição provisória P06 sobre a referência permanente, antes de Blessing/Anthem.
static func resolve_hero_level(permanent_profile: HeroProfile, evolutions: int,
		hp_attack := 0.10, movement := 0.05, interval_reduction := 0.05,
		extra: Dictionary[StringName, float] = {}) -> R.Resolution:
	var baseline: Dictionary[StringName, float] = {}
	for key: StringName in [&"max_hp", &"attack_damage", &"move_speed", &"attack_interval"]:
		baseline[StringName("ATTRIBUTE." + String(key))] = permanent_profile.attributes.value(R.Scope.ATTRIBUTE, key)
	var operations: Array[R.Modifier] = []
	var slopes: Dictionary[StringName, float] = {
		&"max_hp": hp_attack, &"attack_damage": hp_attack,
		&"move_speed": movement, &"attack_interval": -interval_reduction,
	}
	for key: StringName in slopes:
		var bonus: float = evolutions * slopes[key] + extra.get(key, 0.0)
		if bonus != 0.0:
			operations.append(R.Modifier.new(&"hero_level", R.Scope.ATTRIBUTE, key,
				R.Operation.MULTIPLY, 1.0 + bonus))
	return R.resolve(R.Reference.new(baseline), operations)


static func resolve_diagnostic_factors(baseline: Dictionary[StringName, float],
		factors: Dictionary[StringName, float]) -> R.Resolution:
	var operations: Array[R.Modifier] = []
	for key: StringName in factors:
		operations.append(R.Modifier.new(&"run_passives", R.Scope.ATTRIBUTE, key, R.Operation.MULTIPLY, factors[key]))
	return R.resolve(R.Reference.new(baseline), operations)


static func resolve_tower(baseline: TowerReference, upgrades: Array[MasteryUpgrade] = []) -> TowerProfile:
	var profile := TowerProfile.new()
	if baseline == null:
		profile.attributes = R.Resolution.new()
		profile.attributes.errors.append("Referência de torre ausente.")
		return profile
	var values: Dictionary[StringName, float] = {
		&"ATTRIBUTE.max_hp": baseline.max_hp,
		&"ATTRIBUTE.attack_damage": baseline.attack_damage,
		&"ATTRIBUTE.attack_interval": baseline.attack_interval,
		&"ATTRIBUTE.attack_reach": baseline.attack_reach,
		&"ATTRIBUTE.projectile_speed": baseline.projectile_speed,
	}
	var operations: Array[R.Modifier] = []
	for upgrade in upgrades:
		if upgrade == null:
			continue
		match upgrade.effect:
			MasteryUpgrade.Effect.TOWER_HP:
				operations.append(R.Modifier.new(upgrade.id, R.Scope.ATTRIBUTE, &"max_hp",
					R.Operation.ADD, upgrade.amount))
			MasteryUpgrade.Effect.TOWER_ATK:
				operations.append(R.Modifier.new(upgrade.id, R.Scope.ATTRIBUTE, &"attack_damage",
					R.Operation.ADD, upgrade.amount))
			MasteryUpgrade.Effect.TOWER_SPEED_PERCENT:
				operations.append(R.Modifier.new(upgrade.id, R.Scope.ATTRIBUTE, &"attack_interval",
					R.Operation.FREQUENCY, upgrade.amount / 100.0))
	profile.attributes = R.resolve(R.Reference.new(values), operations)
	profile.attack_damage = int(profile.attributes.values.get(&"ATTRIBUTE.attack_damage", 0.0))
	return profile


static func resolve_reposition(seconds: float, upgrades: Array[MasteryUpgrade] = [], minimum := 0.1) -> R.Resolution:
	var baseline: Dictionary[StringName, float] = {&"ATTRIBUTE.reposition_interval": seconds}
	var limits: Dictionary[StringName, R.Bounds] = {
		&"ATTRIBUTE.reposition_interval": R.Bounds.new(minimum),
	}
	var operations: Array[R.Modifier] = []
	for upgrade in upgrades:
		if upgrade != null and upgrade.effect == MasteryUpgrade.Effect.DRAG_TENTHS:
			operations.append(R.Modifier.new(upgrade.id, R.Scope.ATTRIBUTE, &"reposition_interval",
				R.Operation.SECONDS_REDUCTION, upgrade.amount / 10.0))
	return R.resolve(R.Reference.new(baseline), operations, limits)


static func skill_charge(cooldown: float, remaining: float) -> float:
	return clampf(1.0 - remaining / cooldown, 0.0, 1.0) if cooldown > 0.0 else 0.0


static func effective_skill_cooldown(base_seconds: float, resolved_cdr: float) -> float:
	return base_seconds * (1.0 - resolved_cdr)


static func stagger_reduction(value: float, active: bool) -> float:
	return clampf(value, 0.0, STAGGER_REDUCTION_MAX) if active else 0.0


static func resolve_attack_conditions(attack_damage: float, blessing: float, anthem: float,
		fury_attack := 0.0, fury_frequency := 0.0) -> R.Resolution:
	var baseline: Dictionary[StringName, float] = {
		&"ATTRIBUTE.attack_damage": attack_damage, &"ATTRIBUTE.basic_clock_rate": 1.0,
	}
	var operations: Array[R.Modifier] = []
	_add_attack_conditions(operations, blessing + fury_attack, anthem + fury_frequency)
	return R.resolve(R.Reference.new(baseline), operations)


static func remaining_at_charge(cooldown: float, charge: float) -> float:
	return cooldown * (1.0 - charge)


static func _class_operations(config: HeroConfig, rarity: int) -> Array[R.Modifier]:
	var factor := config.percent_per_point
	var result: Array[R.Modifier] = [
		R.Modifier.new(config.id, R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, config.attack_points),
		R.Modifier.new(config.id, R.Scope.ATTRIBUTE, &"attack_interval", R.Operation.FREQUENCY,
			config.attack_speed_points * factor),
		R.Modifier.new(config.id, R.Scope.ATTRIBUTE, &"move_speed", R.Operation.ADD_PERCENT,
			config.move_speed_points * factor),
		R.Modifier.new(config.id, R.Scope.ATTRIBUTE, &"attack_reach", R.Operation.ADD_PERCENT,
			config.reach_points * factor),
	]
	if config.base_max_hp == 0.0 and config.hp_points > 0:
		result.append(R.Modifier.new(config.id, R.Scope.ATTRIBUTE, &"max_hp", R.Operation.ADD, config.hp_points))
	if rarity > 0:
		result.append(R.Modifier.new(&"legacy_rarity", R.Scope.ATTRIBUTE, &"max_hp", R.Operation.ADD, rarity))
		result.append(R.Modifier.new(&"legacy_rarity", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, rarity))
	return result


static func _add_hero_upgrade(operations: Array[R.Modifier], upgrade: MasteryUpgrade, config: HeroConfig) -> void:
	if upgrade == null:
		return
	var field: StringName
	var operation := R.Operation.ADD
	var amount: float = upgrade.amount
	var factor := config.percent_per_point
	match upgrade.effect:
		MasteryUpgrade.Effect.HERO_HP: field = &"max_hp"
		MasteryUpgrade.Effect.HERO_ATK: field = &"attack_damage"
		MasteryUpgrade.Effect.HERO_REACH:
			field = &"attack_reach"
			operation = R.Operation.REFERENCE_PERCENT
			amount *= factor
		MasteryUpgrade.Effect.HERO_MOVE:
			field = &"move_speed"
			operation = R.Operation.REFERENCE_PERCENT
			amount *= factor
		MasteryUpgrade.Effect.HERO_PROJECTILE:
			if config.attack == HeroConfig.Attack.MELEE:
				return
			field = &"projectile_speed"
			operation = R.Operation.ADD_PERCENT
			amount *= factor
		MasteryUpgrade.Effect.HERO_MASTERY:
			if upgrade.hero_id == config.id:
				var scope := R.Scope.ATTRIBUTE
				match upgrade.target:
					MasteryUpgrade.Target.BASIC: scope = R.Scope.BASIC
					MasteryUpgrade.Target.SKILL: scope = R.Scope.SKILL
				var operation_map := [R.Operation.ADD, R.Operation.MULTIPLY, R.Operation.SET]
				operations.append(R.Modifier.new(upgrade.id, scope, upgrade.parameter,
					operation_map[upgrade.operation] as R.Operation, upgrade.value,
					R.Stage.SCOPED, &"", upgrade.hero_order))
			return
		_: return
	operations.append(R.Modifier.new(upgrade.id, R.Scope.ATTRIBUTE, field, operation, amount, R.Stage.PERCENT))


static func _add_conditions(operations: Array[R.Modifier], conditions: Conditions) -> void:
	_add_attack_conditions(operations, conditions.blessing, conditions.anthem)
	operations.append(R.Modifier.new(&"lab_cdr", R.Scope.ATTRIBUTE, &"mastery_cdr",
		R.Operation.ADD, conditions.lab_skill_cdr, R.Stage.CONDITIONAL))
	var stagger := R.Modifier.new(&"stagger", R.Scope.ATTRIBUTE, &"stagger_reduction",
		R.Operation.SET, conditions.stagger_reduction, R.Stage.CONDITIONAL)
	stagger.eligible = conditions.stagger_active
	operations.append(stagger)


static func _add_attack_conditions(operations: Array[R.Modifier], blessing: float, anthem: float) -> void:
	operations.append(R.Modifier.new(&"blessing", R.Scope.ATTRIBUTE, &"attack_damage",
		R.Operation.MULTIPLY, 1.0 + blessing, R.Stage.CONDITIONAL))
	operations.append(R.Modifier.new(&"anthem", R.Scope.ATTRIBUTE, &"basic_clock_rate",
		R.Operation.ADD, anthem, R.Stage.CONDITIONAL))


static func _add_action_reference(values: Dictionary[StringName, float], scope: R.Scope,
		baseline: HeroSkill) -> void:
	if baseline != null:
		for field in ACTION_FIELDS:
			values[R.key(scope, field)] = float(baseline.get(field))


static func _copy_action(attributes: R.Resolution, scope: R.Scope, baseline: HeroSkill) -> HeroSkill:
	if baseline == null:
		return null
	var copy := baseline.copy()
	for field in ACTION_FIELDS:
		var value := attributes.value(scope, field)
		if field in [&"limit", &"hits", &"pulse_limit_bonus"]:
			copy.set(field, int(value))
		else:
			copy.set(field, value)
	if copy.action == HeroSkill.Action.RECTANGLE and baseline.radius > 0.0:
		copy.area_size *= copy.radius / baseline.radius
	elif copy.action == HeroSkill.Action.CIRCLE and baseline.reach > 0.0:
		copy.radius += copy.reach - baseline.reach
	copy.radius += baseline.area_radius_bonus
	copy.width += baseline.area_width_bonus
	return copy


static func _effective_reach(action: HeroSkill, reach: float, reference_reach: float) -> float:
	return action.attack_reach_for(reach, reference_reach) if action != null else reach

