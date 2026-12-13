class_name AttributeResolver
extends RefCounted
## Núcleo numérico sob demanda. Uma Reference contém apenas valores de origem.

enum Scope { ATTRIBUTE, BASIC, SKILL }
enum Operation {
	ADD, ADD_PERCENT, REFERENCE_PERCENT, MULTIPLY, FREQUENCY, INTERVAL_REDUCTION,
	SECONDS_REDUCTION, SET,
}
enum Stage { FIXED, PERCENT, SCOPED, CONDITIONAL }


class Reference:
	var _values: Dictionary[StringName, float]

	func _init(values: Dictionary[StringName, float]) -> void:
		_values = values.duplicate()
		_values.make_read_only()


class Modifier:
	var source: StringName
	var application: StringName
	var scope: Scope
	var field: StringName
	var operation: Operation
	var amount: float
	var stage: Stage
	var order: int
	var eligible: bool = true

	func _init(source_id: StringName, target_scope: Scope, target_field: StringName,
			op: Operation, magnitude: float, at: Stage = Stage.FIXED, application_id: StringName = &"",
			precedence: int = 0) -> void:
		source = source_id
		scope = target_scope
		field = target_field
		operation = op
		amount = magnitude
		stage = at
		application = application_id
		order = precedence

	func same_operation(other: Modifier) -> bool:
		return operation == other.operation and amount == other.amount \
			and stage == other.stage and order == other.order


class Bounds:
	var minimum: float
	var maximum: float

	func _init(lower: float = -INF, upper: float = INF) -> void:
		minimum = lower
		maximum = upper


class Resolution:
	var values: Dictionary[StringName, float] = {}
	var before_limits: Dictionary[StringName, float] = {}
	var errors: PackedStringArray

	func value(scope: Scope, field: StringName) -> float:
		return values[AttributeResolver.key(scope, field)]


static func key(scope: Scope, field: StringName) -> StringName:
	return StringName("%s.%s" % [Scope.keys()[scope], field])


static func attack_reach(reach: float, baseline: float, override: float, multiplier: float) -> float:
	return reach * (override / baseline if override > 0.0 else 1.0) * multiplier


static func resolve(baseline: Reference, modifiers: Array[Modifier],
		limits: Dictionary[StringName, Bounds] = {}) -> Resolution:
	var result := Resolution.new()
	if baseline == null:
		result.errors.append("Referência ausente.")
		return result
	for field in baseline._values:
		var value: float = baseline._values[field]
		if is_finite(value):
			result.values[field] = value
		else:
			result.errors.append("Referência não finita: %s" % field)

	var by_identity: Dictionary[Array, Modifier] = {}
	var conflicts: Dictionary[Array, bool] = {}
	for modifier in modifiers:
		if modifier == null:
			result.errors.append("Modificador ausente.")
			continue
		if not modifier.eligible:
			continue
		if not _valid_modifier(modifier, result):
			result.errors.append("Modificador inválido: %s/%s/%s" % [
				modifier.source, modifier.application, modifier.field])
			continue
		var field := key(modifier.scope, modifier.field)
		var identity := [modifier.source, modifier.application, field]
		var previous: Modifier = by_identity.get(identity)
		if previous == null:
			by_identity[identity] = modifier
		elif not previous.same_operation(modifier):
			conflicts[identity] = true

	var ordered: Array[Modifier] = []
	for identity in by_identity:
		if conflicts.has(identity):
			result.errors.append("Aplicações conflitantes: %s/%s/%s" % identity)
		else:
			ordered.append(by_identity[identity])
	ordered.sort_custom(_comes_before)
	var start := 0
	while start < ordered.size():
		var first := ordered[start]
		var field := key(first.scope, first.field)
		var end := start + 1
		while end < ordered.size():
			var next := ordered[end]
			if next.stage != first.stage or next.scope != first.scope or next.field != first.field:
				break
			end += 1
		_apply_stage(field, baseline._values[field], ordered, start, end, result)
		start = end

	for field in limits:
		var bounds: Bounds = limits[field]
		if not result.values.has(field) or bounds == null or is_nan(bounds.minimum) \
				or is_nan(bounds.maximum) or bounds.minimum > bounds.maximum \
				or bounds.minimum == INF or bounds.maximum == -INF:
			result.errors.append("Limite inválido: %s" % field)
			continue
		result.before_limits[field] = result.values[field]
		result.values[field] = clampf(result.values[field], bounds.minimum, bounds.maximum)
	result.errors.sort()
	return result


static func _valid_modifier(modifier: Modifier, result: Resolution) -> bool:
	if modifier.source.is_empty() or modifier.field.is_empty() or not is_finite(modifier.amount) \
			or modifier.scope not in Scope.values() or modifier.stage not in Stage.values() \
			or modifier.operation not in Operation.values():
		return false
	if modifier.operation in [Operation.FREQUENCY, Operation.INTERVAL_REDUCTION, Operation.SECONDS_REDUCTION]:
		if modifier.scope != Scope.ATTRIBUTE or modifier.field not in [&"attack_interval", &"reposition_interval"]:
			return false
		if modifier.operation != Operation.FREQUENCY and modifier.amount < 0.0:
			return false
	return result.values.has(key(modifier.scope, modifier.field))


static func _comes_before(a: Modifier, b: Modifier) -> bool:
	if a.scope != b.scope:
		return a.scope < b.scope
	if a.field != b.field:
		return String(a.field) < String(b.field)
	if a.stage != b.stage:
		return a.stage < b.stage
	if a.order != b.order:
		return a.order < b.order
	if a.source != b.source:
		return String(a.source) < String(b.source)
	return String(a.application) < String(b.application)


static func _apply_stage(field: StringName, baseline: float, modifiers: Array[Modifier],
		start: int, end: int, result: Resolution) -> void:
	# Operações sequenciais precedem os percentuais agrupados do mesmo estágio.
	var value: float = result.values[field]
	var percent := 0.0
	var frequency := 0.0
	var interval_reduction := 0.0
	for index in range(start, end):
		var modifier := modifiers[index]
		match modifier.operation:
			Operation.ADD: value += modifier.amount
			Operation.REFERENCE_PERCENT: value += baseline * modifier.amount
			Operation.MULTIPLY: value *= modifier.amount
			Operation.SECONDS_REDUCTION: value -= modifier.amount
			Operation.SET: value = modifier.amount
			Operation.ADD_PERCENT: percent += modifier.amount
			Operation.FREQUENCY: frequency += modifier.amount
			Operation.INTERVAL_REDUCTION: interval_reduction += modifier.amount
	if frequency <= -1.0 or interval_reduction > 1.0:
		result.errors.append("Composição de intervalo inválida: %s no estágio %d" % [
			field, modifiers[start].stage])
		return
	value = value * (1.0 + percent) * (1.0 - interval_reduction) / (1.0 + frequency)
	if not is_finite(value):
		result.errors.append("Resultado não finito: %s no estágio %d" % [field, modifiers[start].stage])
		return
	result.values[field] = value

