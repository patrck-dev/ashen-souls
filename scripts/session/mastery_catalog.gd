class_name MasteryCatalog
extends Resource

@export var upgrades: Array[MasteryUpgrade]


func is_valid() -> bool:
	var roots := 0
	var index: Dictionary[StringName, MasteryUpgrade] = {}
	for upgrade in upgrades:
		if not upgrade or upgrade.id.is_empty() or index.has(upgrade.id) or upgrade.cost <= 0:
			return false
		if upgrade.effect == MasteryUpgrade.Effect.HERO_MASTERY:
			var fields := MasteryUpgrade.ATTRIBUTES if upgrade.target == MasteryUpgrade.Target.LOADOUT else MasteryUpgrade.ACTION_PARAMETERS
			if upgrade.hero_id.is_empty() or upgrade.hero_tier not in [1, 2, 3] or upgrade.hero_order not in [1, 2, 3, 4]:
				return false
			if not fields.has(upgrade.parameter) or not is_finite(upgrade.value) or upgrade.value <= 0.0:
				return false
			if not HeroSkill.for_class(upgrade.hero_id) or not HeroSkill.basic_for_class(upgrade.hero_id):
				return false
		elif upgrade.effect != MasteryUpgrade.Effect.NONE and upgrade.amount <= 0:
			return false
		if upgrade.requires.is_empty():
			roots += 1
		for parent in upgrade.requires:
			if upgrade.requires.count(parent) > 1:
				return false
		index[upgrade.id] = upgrade

	var resolved: Dictionary[StringName, bool] = {}
	while resolved.size() < index.size():
		var previous_size := resolved.size()
		for upgrade in upgrades:
			if resolved.has(upgrade.id):
				continue
			var ready := true
			for prerequisite in upgrade.requires:
				if not index.has(prerequisite):
					return false
				if not resolved.has(prerequisite):
					ready = false
			if ready:
				resolved[upgrade.id] = true
		if resolved.size() == previous_size:
			return false
	return roots == 1 and _valid_layout()


class Connection:
	var from: Vector2
	var to: Vector2
	var parent: StringName
	var child: StringName
	var spine: bool

	func _init(start: Vector2, end: Vector2, prerequisite: StringName, destination: StringName, is_spine := false) -> void:
		from = start
		to = end
		parent = prerequisite
		child = destination
		spine = is_spine


func connections() -> Array[Connection]:
	var index: Dictionary[StringName, Vector2] = {}
	var entries: Array[MasteryUpgrade] = []
	for node in upgrades:
		index[node.id] = Vector2(node.center)
		if node.hero_order == 1:
			entries.append(node)
	var edges: Array[Connection] = []
	for node in upgrades:
		if node.hero_order == 1:
			continue
		for parent in node.requires:
			edges.append(Connection.new(index[parent], index[node.id], parent, node.id))
	entries.sort_custom(func(a: MasteryUpgrade, b: MasteryUpgrade) -> bool: return a.center.x < b.center.x)
	var anchor := index.get(&"heroes_atk", Vector2.ZERO) as Vector2
	for node in entries:
		var junction := Vector2(node.center.x, anchor.y)
		edges.append(Connection.new(anchor, junction, &"heroes_atk", node.id, true))
		edges.append(Connection.new(junction, Vector2(node.center), &"heroes_atk", node.id))
		anchor = junction
	return edges


## Mede o catálogo completo, incluindo ramos ainda ocultos.
func _valid_layout() -> bool:
	var edges := connections()
	for node in upgrades:
		var center := Vector2(node.center)
		for other in upgrades:
			if other != node and center.distance_to(Vector2(other.center)) < 56.0:
				return false
		for edge in edges:
			if edge.from == center or edge.to == center:
				continue
			var nearest := Geometry2D.get_closest_point_to_segment(center, edge.from, edge.to)
			if nearest.distance_to(center) < 31.0:
				return false
	for i in edges.size():
		var a := edges[i]
		if a.from == a.to:
			return false
		for j in range(i):
			var b := edges[j]
			if Geometry2D.segment_intersects_segment(a.from, a.to, b.from, b.to) != null:
				var shared := a.from == b.from or a.from == b.to or a.to == b.from or a.to == b.to
				if not shared:
					return false
			# Interseções de segmentos colineares não são retornadas pelo Godot.
			for point in [a.from, a.to]:
				if point != b.from and point != b.to and Geometry2D.get_closest_point_to_segment(point, b.from, b.to).is_equal_approx(point):
					return false
			for point in [b.from, b.to]:
				if point != a.from and point != a.to and Geometry2D.get_closest_point_to_segment(point, a.from, a.to).is_equal_approx(point):
					return false
			if (a.from == b.from and a.to == b.to) or (a.from == b.to and a.to == b.from):
				return false
	return true
