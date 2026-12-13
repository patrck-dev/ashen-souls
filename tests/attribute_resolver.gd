extends SceneTree

const R := preload("res://scripts/combat/attribute_resolver.gd")
const A := preload("res://scripts/combat/legacy_attribute_adapter.gd")
const POOL: PackPool = preload("res://data/packs/tier_pool.tres")
const CATALOG: MasteryCatalog = preload("res://data/mastery/tree.tres")
const TOWER := preload("res://scenes/tower.tscn")
const BASELINE := "res://tests/fixtures/p02_1_attribute_baseline.json"
const TOLERANCE := 0.0001
const VARIANTS := {"legacy": -1, "common": 0, "rare": 1, "epic": 2}
const FIELDS := {"hp": &"max_hp", "atk": &"attack_damage", "move_px_s": &"move_speed",
	"interval_s": &"attack_interval", "base_reach_px": &"attack_reach",
	"projectile_px_s": &"projectile_speed", "mastery_cdr": &"mastery_cdr"}

var _failures: PackedStringArray
var _case_failures: PackedStringArray
var _cases: Array[Dictionary] = []
var _checks: int
var _max_error: float


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	_begin_case()
	_expect(POOL.classes.size() == 14 and baseline.heroes.size() == 14, "Elenco de 14 classes")
	_expect(CATALOG.upgrades.size() == 89 and baseline.global_masteries.size() == 33
		and baseline.individual_masteries.size() == 56, "Inventário 33 + 56")
	for upgrade in CATALOG.upgrades:
		var rows: Dictionary = baseline.global_masteries if upgrade.hero_id.is_empty() else baseline.individual_masteries
		_expect(rows.has(String(upgrade.id)), "ID congelado %s" % upgrade.id)
		if upgrade.hero_id.is_empty() and rows.has(String(upgrade.id)):
			var row: Dictionary = rows[String(upgrade.id)]
			_expect(MasteryUpgrade.Effect.keys()[upgrade.effect] == row.effect and upgrade.amount == row.amount,
				"Efeito global %s" % upgrade.id)
	_finish_case("Inventário")

	for config in POOL.classes:
		for variant: String in VARIANTS:
			_begin_case()
			var profile := _hero(config, VARIANTS[variant])
			_check_hero(profile, baseline.heroes[String(config.id)].variants[variant])
			_near(profile.attributes.value(R.Scope.ATTRIBUTE, &"detection_radius"),
				baseline.heroes[String(config.id)].reference.detection_px, "detecção")
			_finish_case("%s/%s" % [config.id, variant])
		_begin_case()
		_check_hero(_hero(config, 0, CATALOG.upgrades), baseline.all_masteries_common[String(config.id)])
		_finish_case("%s · cadeia completa e globais" % config.id)
	for id: String in baseline.isolated_hero_globals_mage_common:
		_begin_case()
		_check_hero(_hero(POOL.find_class(&"mage"), 0, _select([id])),
			baseline.isolated_hero_globals_mage_common[id])
		_finish_case("Global isolada · " + id)
	for upgrade in CATALOG.upgrades:
		if upgrade.hero_id.is_empty():
			continue
		_begin_case()
		_check_individual(upgrade, baseline.individual_masteries[String(upgrade.id)])
		_finish_case(String(upgrade.id))
	for name: String in baseline.tower:
		_begin_case()
		_check_tower(name, baseline.tower[name])
		_finish_case("Torre · " + name)

	_begin_case()
	_check_conditions(baseline.conditions)
	_finish_case("Condições legadas e snapshots")
	_begin_case()
	_check_future()
	_finish_case("Composição aditiva e caps sintéticos")
	_begin_case()
	_check_determinism_and_invalid_inputs()
	_finish_case("Determinismo, identidade e entradas inválidas")
	print("ATTRIBUTE_RESOLVER_MATRIX=", JSON.stringify(_cases))
	if _failures.is_empty():
		print("GODOT_ATTRIBUTE_RESOLVER_OK")
	quit(0 if _failures.is_empty() else 1)


func _begin_case() -> void:
	_checks = 0
	_max_error = 0.0
	_case_failures = PackedStringArray()


func _finish_case(label: String) -> void:
	_cases.append({"case": label, "checks": _checks, "max_abs_error": _max_error, "failures": _case_failures})
	for failure in _case_failures:
		var message := "%s · %s" % [label, failure]
		_failures.append(message)
		push_error(message)


func _expect(passed: bool, message: String) -> void:
	_checks += 1
	if not passed:
		_case_failures.append(message)


func _near(actual: float, expected: float, field: String) -> void:
	var error := absf(actual - expected)
	if is_finite(error):
		_max_error = maxf(_max_error, error)
	_expect(is_finite(error) and error <= TOLERANCE, "%s: %.12f vs %.12f" % [field, actual, expected])


func _select(ids: Array) -> Array[MasteryUpgrade]:
	var upgrades: Array[MasteryUpgrade] = []
	for node in CATALOG.upgrades:
		if ids.has(String(node.id)):
			upgrades.append(node)
	return upgrades


func _hero(config: HeroConfig, rarity: int, upgrades: Array[MasteryUpgrade] = [],
		conditions: A.Conditions = null) -> A.HeroProfile:
	return A.resolve_hero(config, rarity, HeroSkill.basic_for_class(config.id), HeroSkill.for_class(config.id),
		upgrades, conditions)


func _check_hero(profile: A.HeroProfile, expected: Dictionary) -> void:
	_expect(profile.attributes.errors.is_empty(), "Erros de resolução: " + str(profile.attributes.errors))
	if not profile.attributes.errors.is_empty():
		return
	for field: String in FIELDS:
		_near(profile.attributes.value(R.Scope.ATTRIBUTE, FIELDS[field]), expected[field], field)
	_check_action(profile.basic, profile.basic_reach, expected.basic)
	_check_action(profile.skill, profile.skill_reach, expected.skill)
	_near(profile.skill_cooldown, expected.skill.cooldown * (1.0 - minf(expected.mastery_cdr, 0.25)), "skill efetiva")
	_near(profile.nominal_basic_frequency(), 1.0 / expected.interval_s, "frequência nominal")


func _check_action(action: HeroSkill, reach: float, expected: Dictionary) -> void:
	_expect(action != null, "Descritor esperado")
	if action == null:
		return
	_expect(action.id == expected.id and action.title == expected.title
		and HeroSkill.Action.keys()[action.action] == expected.action, "Identidade do descritor")
	_near(reach, expected.effective_reach_px, "alcance efetivo " + String(action.id))
	for field in A.ACTION_FIELDS:
		if field in [&"limit", &"hits"]:
			var actual: Variant = action.get(field)
			_expect(actual is int and actual == int(expected[String(field)]), String(field))
		else:
			_near(float(action.get(field)), expected[String(field)], String(field))


func _check_individual(upgrade: MasteryUpgrade, row: Dictionary) -> void:
	var config := POOL.find_class(upgrade.hero_id)
	var scope := R.Scope.ATTRIBUTE
	if upgrade.target == MasteryUpgrade.Target.BASIC:
		scope = R.Scope.BASIC
	elif upgrade.target == MasteryUpgrade.Target.SKILL:
		scope = R.Scope.SKILL
	var before := _hero(config, 0)
	var after := _hero(config, 0, [upgrade])
	_expect(before.attributes.errors.is_empty() and after.attributes.errors.is_empty(), "Referências e regra válidas")
	_expect(R.Scope.keys()[scope] == ("ATTRIBUTE" if row.scope == "LOADOUT" else row.scope)
		and String(upgrade.parameter) == row.parameter, "Escopo e parâmetro congelados")
	_near(before.attributes.value(scope, upgrade.parameter), row.before, "antes")
	_near(after.attributes.value(scope, upgrade.parameter), row.after, "depois")
	for field in before.attributes.values:
		if field != R.key(scope, upgrade.parameter):
			_near(after.attributes.values[field], before.attributes.values[field], "campo vizinho " + String(field))


func _check_tower(name: String, expected: Dictionary) -> void:
	var node: CombatTower = TOWER.instantiate()
	var health: CombatHealth = node.get_node("Health")
	var reference := A.TowerReference.new(health.maximum, node.attack_damage, node.attack_interval,
		node.attack_radius, node.arrow_speed)
	node.free()
	var ids: Array = []
	if name == "all":
		ids = ["tower_hp", "tower_atk", "tower_atk_spd"]
	elif name != "reference":
		ids = [name]
	var profile := A.resolve_tower(reference, _select(ids))
	_expect(profile.attributes.errors.is_empty(), "Referência de torre válida")
	_near(profile.attributes.value(R.Scope.ATTRIBUTE, &"max_hp"), expected.hp, "HP máximo")
	_expect(profile.attack_damage == int(expected.attack), "ATK inteiro")
	_near(profile.nominal_basic_frequency(), expected.frequency_hz, "frequência")
	_near(profile.attributes.value(R.Scope.ATTRIBUTE, &"attack_interval"), expected.interval_s, "intervalo")
	_near(profile.attributes.value(R.Scope.ATTRIBUTE, &"attack_reach"), expected.range_px, "alcance")
	_near(profile.attributes.value(R.Scope.ATTRIBUTE, &"projectile_speed"), expected.projectile_px_s, "projétil")
	_expect(reference.max_hp != 0 and not profile.attributes.values.has(&"ATTRIBUTE.current_hp"),
		"Resolução sem estado de HP atual")


func _check_conditions(expected: Dictionary) -> void:
	var assassin := POOL.find_class(&"assassin")
	var upgrades := _select(["hero.assassin.quick_hands", "hero.assassin.relentless_assassin"])
	var before := _hero(assassin, 0, upgrades)
	var conditions := A.Conditions.new()
	conditions.anthem = 0.25
	conditions.blessing = 0.15
	conditions.lab_skill_cdr = 0.80
	conditions.stagger_reduction = 0.50
	var after := _hero(assassin, 0, upgrades, conditions)
	var interval := after.attributes.value(R.Scope.ATTRIBUTE, &"attack_interval")
	var clock_rate := after.attributes.value(R.Scope.ATTRIBUTE, &"basic_clock_rate")
	_near(interval, expected.assassin_interval_s, "intervalo legado")
	_near(after.nominal_basic_interval(), 1.5 / (1.10 * 1.10 * 1.25), "intervalo nominal sob Anthem")
	_near(interval - 0.1 * clock_rate, expected.assassin_basic_remaining_after_0_1_s_with_anthem, "passo do relógio")
	_near(after.attributes.value(R.Scope.ATTRIBUTE, &"attack_damage"), expected.assassin_atk_with_blessing, "Blessing")
	_near(before.skill_cooldown, expected.mastery_cooldown_s, "CDR individual")
	_near(after.skill_cooldown, expected.capped_cooldown_s, "CDR limitado")
	_near(after.attributes.value(R.Scope.ATTRIBUTE, &"mastery_cdr"), expected.capped_cdr, "clamp legado")
	var charge := A.skill_charge(before.skill_cooldown, before.skill_cooldown * 0.5)
	_near(A.remaining_at_charge(after.skill_cooldown, charge) - 0.1, expected.skill_remaining_after_0_1_s,
		"conversão proporcional e relógio independente")
	_near(A.remaining_at_charge(after.skill_cooldown, 0.0), after.skill_cooldown, "carga inicial vazia")
	_near(after.attributes.value(R.Scope.ATTRIBUTE, &"stagger_reduction"), 0.0, "stagger inelegível")
	conditions.stagger_active = true
	_near(_hero(assassin, 0, upgrades, conditions).attributes.value(R.Scope.ATTRIBUTE, &"stagger_reduction"),
		0.25, "proteção experimental")
	conditions.lab_skill_cdr = 0.0
	_near(_hero(assassin, 0, upgrades, conditions).skill_cooldown, before.skill_cooldown, "Anthem não reduz CD")

	var lancer := _hero(POOL.find_class(&"lancer"), 0, _select(["heroes_move", "hero.lancer.swift_advance"]))
	_near(lancer.attributes.value(R.Scope.ATTRIBUTE, &"move_speed"), 99.0, "Lancer legado")
	var archer := _hero(POOL.find_class(&"archer"), 0, _select(["heroes_projectile_speed", "hero.archer.swift_arrows"]))
	_near(archer.attributes.value(R.Scope.ATTRIBUTE, &"projectile_speed"), 422.4, "Archer legado")
	var mage := _hero(POOL.find_class(&"mage"), 0, _select(["heroes_atk", "hero.mage.arcane_knowledge"]), conditions)
	_near(mage.attributes.value(R.Scope.ATTRIBUTE, &"attack_damage"), 5.06, "Mage legado")
	var drag := A.resolve_reposition(5.0, _select(["drag_1", "drag_2", "drag_3", "drag_4"]))
	_near(drag.value(R.Scope.ATTRIBUTE, &"reposition_interval"), 3.8, "drag adquirido")
	_near(A.resolve_reposition(0.0).value(R.Scope.ATTRIBUTE, &"reposition_interval"), 0.1, "piso drag legado")
	var fast := assassin.duplicate() as HeroConfig
	fast.attack_interval = 0.15
	_expect(_hero(fast, 0).nominal_basic_interval() < 0.20, "Básico legado sem piso futuro")

	var necromancer := POOL.find_class(&"necromancer")
	var summon_upgrades := _select(["hero.necromancer.reinforced_bones", "hero.necromancer.undead_mastery"])
	var summoner := _hero(necromancer, 0, summon_upgrades)
	var inherited := A.capture_summon_inheritance(summoner)
	_near(inherited.max_hp, 4.5, "HP herdado")
	_near(inherited.attack_damage, 3.0, "ATK herdado")
	var blessed := A.capture_summon_inheritance(_hero(necromancer, 0, summon_upgrades, conditions))
	_near(blessed.attack_damage, 3.45, "ATK efetivo no novo snapshot")
	_near(inherited.attack_damage, 3.0, "snapshot anterior permanece")


func _check_future() -> void:
	var values: Dictionary[StringName, float] = {&"ATTRIBUTE.attack_damage": 2.0,
		&"SKILL.damage": 5.0, &"SKILL.radius": 100.0, &"ATTRIBUTE.attack_interval": 1.0,
		&"ATTRIBUTE.mastery_cdr": 0.0, &"ATTRIBUTE.reposition_interval": 5.0,
		&"ATTRIBUTE.damage_reduction": 0.0, &"ATTRIBUTE.soul_bar_reduction": 0.0}
	var modifiers: Array[R.Modifier] = [
		R.Modifier.new(&"fixed", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, 1.0),
		R.Modifier.new(&"test_level", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD_PERCENT, 0.40, R.Stage.PERCENT),
		R.Modifier.new(&"test_pct", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD_PERCENT, 0.30, R.Stage.PERCENT),
		R.Modifier.new(&"test_second_pct", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD_PERCENT, 0.15, R.Stage.PERCENT),
		R.Modifier.new(&"test_a", R.Scope.SKILL, &"damage", R.Operation.ADD_PERCENT, 0.20, R.Stage.PERCENT),
		R.Modifier.new(&"test_b", R.Scope.SKILL, &"damage", R.Operation.ADD_PERCENT, 0.25, R.Stage.PERCENT),
		R.Modifier.new(&"test_a", R.Scope.SKILL, &"radius", R.Operation.ADD_PERCENT, 0.10, R.Stage.PERCENT),
		R.Modifier.new(&"test_b", R.Scope.SKILL, &"radius", R.Operation.ADD_PERCENT, 0.20, R.Stage.PERCENT),
		R.Modifier.new(&"test_level", R.Scope.ATTRIBUTE, &"attack_interval", R.Operation.INTERVAL_REDUCTION, 0.20, R.Stage.PERCENT),
	]
	var result := R.resolve(R.Reference.new(values), modifiers)
	_expect(result.errors.is_empty(), "Casos sintéticos válidos")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_damage"), 5.55, "Knight sintético")
	_near(result.value(R.Scope.SKILL, &"damage"), 7.25, "Meteor sintético")
	_near(result.value(R.Scope.SKILL, &"radius"), 130.0, "raio sintético")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_interval"), 0.80, "−20% de intervalo")
	modifiers.append(R.Modifier.new(&"test_frequency", R.Scope.ATTRIBUTE, &"attack_interval",
		R.Operation.FREQUENCY, 0.20, R.Stage.PERCENT))
	result = R.resolve(R.Reference.new(values), modifiers)
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_interval"), 0.8 / 1.2, "frequência após redução direta")
	modifiers.append(R.Modifier.new(&"test_coefficient", R.Scope.SKILL, &"damage",
		R.Operation.MULTIPLY, 1.5, R.Stage.SCOPED))
	var limits: Dictionary[StringName, R.Bounds] = {
		&"ATTRIBUTE.mastery_cdr": R.Bounds.new(0.0, 0.5),
		&"ATTRIBUTE.damage_reduction": R.Bounds.new(0.0, 0.6),
		&"ATTRIBUTE.soul_bar_reduction": R.Bounds.new(0.0, 0.3),
		&"ATTRIBUTE.reposition_interval": R.Bounds.new(2.0),
		&"ATTRIBUTE.attack_interval": R.Bounds.new(0.2),
	}
	modifiers.append(R.Modifier.new(&"test_seconds", R.Scope.ATTRIBUTE, &"reposition_interval", R.Operation.SECONDS_REDUCTION, 4.0))
	modifiers.append(R.Modifier.new(&"test_seconds", R.Scope.ATTRIBUTE, &"attack_interval", R.Operation.SECONDS_REDUCTION, 0.9))
	for field: StringName in [&"mastery_cdr", &"damage_reduction", &"soul_bar_reduction"]:
		modifiers.append(R.Modifier.new(&"test_excess", R.Scope.ATTRIBUTE, field, R.Operation.ADD, 0.9))
	result = R.resolve(R.Reference.new(values), modifiers, limits)
	_expect(result.errors.is_empty(), "Caps sintéticos válidos")
	_near(result.value(R.Scope.ATTRIBUTE, &"mastery_cdr"), 0.5, "CDR futuro")
	_near(result.value(R.Scope.ATTRIBUTE, &"damage_reduction"), 0.6, "redução futura")
	_near(result.value(R.Scope.ATTRIBUTE, &"soul_bar_reduction"), 0.3, "Soul Bar sintética")
	_near(result.value(R.Scope.ATTRIBUTE, &"reposition_interval"), 2.0, "drag futuro")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_interval"), 0.20, "piso futuro")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_damage"), 5.55, "CDR e intervalo não alteram ATK")
	_near(result.value(R.Scope.SKILL, &"damage"), 7.25 * 1.5, "coeficiente após percentuais aditivos")


func _check_determinism_and_invalid_inputs() -> void:
	var raw: Dictionary[StringName, float] = {&"ATTRIBUTE.attack_damage": 2.0, &"SKILL.damage": 1.0,
		&"BASIC.damage": 1.0, &"ATTRIBUTE.attack_interval": 1.0, &"ATTRIBUTE.invalid": INF}
	var reference := R.Reference.new(raw)
	_expect(reference._values.is_read_only(), "Referência protegida de alterações no dicionário")
	raw[&"ATTRIBUTE.attack_damage"] = 999.0
	var first := R.Modifier.new(&"source", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, 1.0)
	var stack := R.Modifier.new(&"source", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, 1.0, R.Stage.FIXED, &"second")
	var hidden := R.Modifier.new(&"hidden", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, 999.0)
	hidden.eligible = false
	var low := R.Modifier.new(&"source", R.Scope.SKILL, &"damage", R.Operation.SET, 3.0, R.Stage.SCOPED)
	var high := R.Modifier.new(&"other", R.Scope.SKILL, &"damage", R.Operation.SET, 4.0, R.Stage.SCOPED, &"", 1)
	var basic := R.Modifier.new(&"source", R.Scope.BASIC, &"damage", R.Operation.SET, 2.0)
	var invalid := R.Modifier.new(&"invalid", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.ADD, NAN)
	var invalid_rate := R.Modifier.new(&"invalid", R.Scope.ATTRIBUTE, &"attack_interval", R.Operation.FREQUENCY, -1.0)
	var modifications: Array[R.Modifier] = [first, first, stack, hidden, low, high, basic, invalid, invalid_rate]
	var result := R.resolve(reference, modifications)
	_expect(result.errors.size() == 3 and not result.values.has(&"ATTRIBUTE.invalid"), "Entrada inválida e não finita diagnosticada")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_damage"), 4.0, "duplicata e stack")
	_near(result.value(R.Scope.ATTRIBUTE, &"attack_interval"), 1.0, "denominador inválido rejeitado")
	_near(result.value(R.Scope.BASIC, &"damage"), 2.0, "efeito distinto no básico")
	_near(result.value(R.Scope.SKILL, &"damage"), 4.0, "precedência do SET")
	modifications.reverse()
	var repeat := R.resolve(reference, modifications)
	_expect(result.values == repeat.values and result.errors == repeat.errors, "Ordem de entrada independente")
	result.values[&"ATTRIBUTE.attack_damage"] = 299.0
	_near(R.resolve(reference, modifications).value(R.Scope.ATTRIBUTE, &"attack_damage"), 4.0, "saída não é referência")
	var conflicting := R.Modifier.new(&"source", R.Scope.ATTRIBUTE, &"attack_damage", R.Operation.SET, 100.0)
	modifications.append(conflicting)
	var conflict := R.resolve(reference, modifications)
	_near(conflict.value(R.Scope.ATTRIBUTE, &"attack_damage"), 3.0, "aplicação conflitante descartada")
	_expect(conflict.errors.size() == 4, "conflito diagnosticado")
	var mage := POOL.find_class(&"mage")
	var shared := HeroSkill.for_class(mage.id)
	var before_damage := shared.damage
	var first_hero := _hero(mage, 0, _select(["hero.mage.arcane_empowerment"]))
	first_hero.skill.damage = 99.0
	var other_hero := _hero(mage, 0, _select(["hero.mage.arcane_empowerment"]))
	_near(shared.damage, before_damage, "catálogo compartilhado preservado")
	_near(other_hero.skill.damage, 1.90, "cópias independentes")
	_near(other_hero.basic.damage, 1.0, "upgrade não afeta básico")

