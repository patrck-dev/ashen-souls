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
static func _cluster(units: Array, bounds: Rect2, radius: float, heal := false) -> Vector2:
	var step: Vector2 = GroundArea.settings.axis_scale * maxf(1.0, radius / 4.0)
	var scores: Dictionary[Vector2i, Score] = {}
	var points := PackedVector2Array()
	var deficits := PackedFloat32Array()
	var reach_squared := radius * radius
	var axes: Vector2 = GroundArea.settings.axis_scale * radius
	var candidate_bounds := Rect2(bounds.position - axes, bounds.size + axes * 2.0)
	for unit: CombatTarget in units:
		if not is_instance_valid(unit) or not unit.is_targetable():
			continue
		var point := unit.global_position
		if not candidate_bounds.has_point(point):
			continue
		var hero := unit as CombatHero
		var deficit := 1.0 - hero.health.current / hero.health.maximum if heal and hero != null else 0.0
		points.append(point)
		deficits.append(deficit)
		var cell := Vector2i((point / step).floor())
		for y in range(cell.y - 4, cell.y + 6):
			for x in range(cell.x - 4, cell.x + 6):
				var sample := Vector2(x, y) * step
				if bounds.has_point(sample) and GroundArea.contains(point, sample, reach_squared):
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
	if not center.is_finite():
		return center
	var centroid := best.sum / best.count
	var center_candidates := [centroid.clamp(bounds.position, bounds.end)]
	for y in range(-2, 3):
		for x in range(-2, 3):
			center_candidates.append((center + Vector2(x, y) * step * 0.4).clamp(bounds.position, bounds.end))
	for sample: Vector2 in center_candidates:
		var score := Score.new()
		for index in points.size():
			if GroundArea.contains(points[index], sample, reach_squared):
				score.count += 1
				score.deficit += deficits[index]
				score.sum += points[index]
		if _better(score, sample, best, center):
			best = score
			center = sample
	return center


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
