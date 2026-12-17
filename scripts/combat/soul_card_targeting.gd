class_name SoulCardTargeting
extends RefCounted

const Target := SoulCardEffect.Target

class Selection:
	var center := Vector2.INF
	var heroes: Array[CombatHero] = []

class Score:
	var count := 0
	var deficit := 0.0
	var sum := Vector2.ZERO

## Activation centers are world-space constraints, independent of impact radius and camera.
class ActivationRegion:
	var bounds: Rect2
	var origin: Vector2
	var minimum_squared: float
	var maximum_squared: float

	func contains(point: Vector2) -> bool:
		if not point.is_finite() or not bounds.has_point(point):
			return false
		var squared := GroundArea.distance_squared(point - origin)
		return squared >= minimum_squared and squared <= maximum_squared


static func resolve_near_tower(combat: ArenaCombat, strategy: SoulCardEffect.Target,
		radius: float, rng: RandomNumberGenerator, minimum: float, maximum: float) -> Selection:
	var result := Selection.new()
	if maximum <= 0.0 or minimum < 0.0 or minimum > maximum:
		return result
	var region := ActivationRegion.new()
	region.origin = combat.arena.tower.global_position
	region.bounds = combat.arena.combat_bounds
	if combat.arena.world_bounds.has_area():
		region.bounds = region.bounds.intersection(combat.arena.world_bounds)
	region.minimum_squared = minimum * minimum
	region.maximum_squared = maximum * maximum
	if not region.bounds.has_area():
		return result
	if strategy == Target.ENEMY_CLUSTER:
		result.center = _cluster(combat.enemy_targets(), region.bounds, radius, false, region)
	if not result.center.is_finite():
		result.center = _random_center(region, rng)
	return result


## Uniform in the annular area. Rejection preserves uniformity on the arena intersection.
## The bounded fallback finds a legal point even in a very small intersection, or returns INF.
static func _random_center(region: ActivationRegion, rng: RandomNumberGenerator) -> Vector2:
	var axis: Vector2 = GroundArea.settings.axis_scale
	for attempt in 32:
		var distance := sqrt(rng.randf_range(region.minimum_squared, region.maximum_squared))
		var point := region.origin + Vector2.from_angle(rng.randf_range(0.0, TAU)) * axis * distance
		if region.contains(point):
			return point
	var high := region.bounds.end - Vector2.ONE * 0.001
	if high.x < region.bounds.position.x or high.y < region.bounds.position.y:
		return Vector2.INF
	var nearest := region.origin.clamp(region.bounds.position, high)
	var farthest := Vector2(
		region.bounds.position.x if absf(region.bounds.position.x - region.origin.x) > absf(high.x - region.origin.x) else high.x,
		region.bounds.position.y if absf(region.bounds.position.y - region.origin.y) > absf(high.y - region.origin.y) else high.y)
	var nearest_squared := GroundArea.distance_squared(nearest - region.origin)
	var farthest_squared := GroundArea.distance_squared(farthest - region.origin)
	var low := maxf(nearest_squared, region.minimum_squared)
	var upper := minf(farthest_squared, region.maximum_squared)
	if low > upper:
		return Vector2.INF
	if region.contains(nearest):
		return nearest
	if region.contains(farthest):
		return farthest
	# Distance is monotonic along the segment from the closest to the farthest corner.
	var goal := (low + upper) * 0.5
	var left := 0.0
	var right := 1.0
	for attempt in 32:
		var fraction := (left + right) * 0.5
		var point := nearest.lerp(farthest, fraction)
		if region.contains(point):
			return point
		if GroundArea.distance_squared(point - region.origin) < goal:
			left = fraction
		else:
			right = fraction
	return Vector2.INF


static func resolve(combat: ArenaCombat, strategy: SoulCardEffect.Target, radius: float,
		rng: RandomNumberGenerator) -> Selection:
	var result := Selection.new()
	var visible := combat.arena.get_visible_world_rect()
	var battlefield := combat.arena.combat_bounds
	var bounds := battlefield.intersection(visible)
	if not bounds.has_area():
		bounds = battlefield if battlefield.has_area() else visible
	match strategy:
		Target.TOWER:
			result.center = combat.arena.tower.global_position
		Target.ALL_LIVING_HEROES:
			result.heroes = combat.living_heroes(false)
		Target.WOUNDED_HERO_CLUSTER:
			var living := combat.living_heroes(false)
			var wounded: Array[CombatHero] = []
			for hero in living:
				if hero.health.current < hero.health.maximum:
					wounded.append(hero)
			result.center = _cluster(wounded if not wounded.is_empty() else living, bounds, radius, true)
			if result.center.is_finite():
				for hero: CombatHero in HeroSkills.in_radius(living, result.center, radius):
					result.heroes.append(hero)
		Target.RANDOM_POSITION:
			result.center = Vector2(rng.randf_range(bounds.position.x, bounds.end.x - PersistentDamageAreas.EPSILON),
				rng.randf_range(bounds.position.y, bounds.end.y - PersistentDamageAreas.EPSILON))
		Target.ENEMY_CLUSTER, Target.BOSS_PRIORITY:
			if strategy == Target.BOSS_PRIORITY:
				for boss in combat._bosses:
					if boss.is_targetable():
						result.center = boss.global_position
						break
			if not result.center.is_finite():
				result.center = _cluster(combat.enemy_targets(), bounds, radius)
			if not result.center.is_finite():
				return resolve(combat, Target.RANDOM_POSITION, radius, rng)
	return result


## Each unit votes in a fixed-size neighborhood of grid points. A dense cell costs the
## same work per unit as a sparse cell. Refine the winning region with the real radius.
static func _cluster(units: Array, bounds: Rect2, radius: float, heal := false,
		region: ActivationRegion = null) -> Vector2:
	var step: Vector2 = GroundArea.settings.axis_scale * maxf(1.0, radius / 4.0)
	var scores: Dictionary[Vector2i, Score] = {}
	var points := PackedVector2Array()
	var deficits := PackedFloat32Array()
	var reach_squared := radius * radius
	var axes: Vector2 = GroundArea.settings.axis_scale * radius
	var candidate_bounds := Rect2(bounds.position - axes, bounds.size + axes * 2.0)
	var outer_squared := INF
	var inner_squared := 0.0
	if region != null:
		var outer := sqrt(region.maximum_squared) + radius
		var inner := maxf(0.0, sqrt(region.minimum_squared) - radius)
		outer_squared = outer * outer
		inner_squared = inner * inner
	for unit: CombatTarget in units:
		if not is_instance_valid(unit) or not unit.is_targetable():
			continue
		var point := unit.global_position
		if not candidate_bounds.has_point(point):
			continue
		if region != null:
			var distance := GroundArea.distance_squared(point - region.origin)
			if distance > outer_squared or distance < inner_squared:
				continue
		var hero := unit as CombatHero
		var deficit := 1.0 - hero.health.current / hero.health.maximum if heal and hero != null else 0.0
		points.append(point)
		deficits.append(deficit)
		var cell := Vector2i((point / step).floor())
		for y in range(cell.y - 4, cell.y + 6):
			for x in range(cell.x - 4, cell.x + 6):
				var sample := Vector2(x, y) * step
				if bounds.has_point(sample) and GroundArea.contains(point, sample, reach_squared) \
						and (region == null or region.contains(sample)):
					var key := Vector2i(x, y)
					if not scores.has(key):
						scores[key] = Score.new()
					var vote := scores[key]
					vote.count += 1
					vote.deficit += deficit
					vote.sum += point
	var best := Score.new()
	var center := Vector2.INF
	for cell: Vector2i in scores:
		var vote := scores[cell]
		var sample := Vector2(cell) * step
		if _better(vote, sample, best, center):
			best = vote
			center = sample
	if not center.is_finite() and region != null:
		# A target just touching the annulus may fall between grid samples. Try its radial projection.
		var axis: Vector2 = GroundArea.settings.axis_scale
		var minimum := sqrt(region.minimum_squared)
		var maximum := sqrt(region.maximum_squared)
		for point: Vector2 in points:
			var offset := (point - region.origin) / axis
			var direction := offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
			var projected := region.origin + direction * clampf(offset.length(), minimum, maximum) * axis
			if region.contains(projected) and GroundArea.contains(point, projected, reach_squared):
				center = projected
				best = _score_center(points, deficits, center, reach_squared)
				break
	if not center.is_finite():
		return center
	var centroid := best.sum / best.count
	var center_candidates := [centroid.clamp(bounds.position, bounds.end)]
	for y in range(-2, 3):
		for x in range(-2, 3):
			center_candidates.append((center + Vector2(x, y) * step * 0.4).clamp(bounds.position, bounds.end))
	for sample: Vector2 in center_candidates:
		if region != null and not region.contains(sample):
			continue
		var score := _score_center(points, deficits, sample, reach_squared)
		if _better(score, sample, best, center):
			best = score
			center = sample
	return center


static func _score_center(points: PackedVector2Array, deficits: PackedFloat32Array,
		center: Vector2, reach_squared: float) -> Score:
	var score := Score.new()
	for index in points.size():
		if GroundArea.contains(points[index], center, reach_squared):
			score.count += 1
			score.deficit += deficits[index]
			score.sum += points[index]
	return score


static func _better(score: Score, center: Vector2, previous: Score, origin: Vector2) -> bool:
	if score.count != previous.count:
		return score.count > previous.count
	if not is_equal_approx(score.deficit, previous.deficit):
		return score.deficit > previous.deficit
	if score.count == 0:
		return false
	var distance := center.distance_squared_to(score.sum / score.count)
	var old_distance := origin.distance_squared_to(previous.sum / previous.count)
	if not is_equal_approx(distance, old_distance):
		return distance < old_distance
	return center.y < origin.y or (center.y == origin.y and center.x < origin.x)
