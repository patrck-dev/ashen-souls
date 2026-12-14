class_name SkillVisuals
extends Node2D

const ENEMY_HP_COLOR := Color("#ed534e")
const ENEMY_HP_WIDTH := 18.0
const ENEMY_HP_HEIGHT := 2
const PORTAL_DURATION := CombatBoss.SPAWN_WAIT + 0.12
const PORTAL_REVEAL := 0.22

class SpawnPortal:
	var origin: Vector2
	var radius: float
	var sprite: Sprite2D
	var original_tint: Color
	var elapsed := 0.0

	func reveal(progress: float) -> void:
		if is_instance_valid(sprite):
			sprite.modulate = Color(original_tint, original_tint.a * progress)

class Cue:
	var kind: StringName
	var skill: HeroSkill
	var origin: Vector2
	var end: Vector2
	var visual_origin: Vector2
	var visual_end: Vector2
	var radius: float
	var remaining := 0.32
	var lifetime := 0.32
	var caption: String

var combat: ArenaCombat
var flags: Dictionary[StringName, bool] = {&"vfx": true, &"sprites": true}
var selected: CombatHero:
	set(value):
		selected = value
		queue_redraw()
var _cues: Array[Cue] = []
var _spawn_portals: Array[SpawnPortal] = []
var _portal_layer: Node2D


func _ready() -> void:
	z_index = 8
	_portal_layer = Node2D.new()
	_portal_layer.z_as_relative = false
	# Mesmo Z do terreno, desenhado depois dele e antes das unidades.
	_portal_layer.z_index = -1
	_portal_layer.draw.connect(_draw_spawn_portals)
	add_child(_portal_layer)
	combat.arena.framing_changed.connect(_redraw_portals)


func enabled(key: StringName) -> bool:
	return flags.get(key, false)


func add_spawn_portal(sprite: Sprite2D) -> void:
	if not enabled(&"vfx") or not enabled(&"sprites"):
		return
	var portal := SpawnPortal.new()
	portal.origin = (sprite.get_parent() as Node2D).global_position.round()
	portal.radius = clampf(sprite.get_rect().size.x * 0.41, 18.0, 30.0)
	portal.sprite = sprite
	portal.original_tint = sprite.modulate
	portal.reveal(0.0)
	_spawn_portals.append(portal)
	_portal_layer.queue_redraw()


func clear_spawn_portals() -> void:
	if _spawn_portals.is_empty():
		return
	for portal: SpawnPortal in _spawn_portals:
		portal.reveal(1.0)
	_spawn_portals.clear()
	_portal_layer.queue_redraw()


func add_effect(kind: StringName, skill: HeroSkill, origin: Vector2, end: Vector2, radius: float) -> Cue:
	if not enabled(&"vfx") and not enabled(&"areas") and not enabled(&"basic_areas"):
		return null
	var cue := Cue.new()
	cue.kind = kind
	cue.skill = skill
	cue.origin = origin
	cue.end = end
	cue.visual_origin = origin
	cue.visual_end = end
	cue.radius = radius
	if kind == &"area":
		cue.remaining = 0.45
	if skill.cooldown <= 0.0:
		cue.remaining *= 0.55
	cue.lifetime = cue.remaining
	_append(cue)
	return cue


func add_aimed_area(skill: HeroSkill, origin: Vector2, end: Vector2, visual_origin: Vector2,
		visual_end: Vector2) -> void:
	var cue := add_effect(&"area", skill, origin, end, origin.distance_to(end))
	if cue:
		cue.visual_origin = visual_origin
		cue.visual_end = visual_end


func number(unit: CombatTarget, kind: StringName, amount: float) -> void:
	var key := &"healing" if kind == &"heal" else &"numbers"
	if not enabled(key):
		return
	var cue := Cue.new()
	cue.origin = unit.impact_position()
	cue.kind = kind
	cue.caption = "%s%.2f" % ["+" if kind == &"heal" else "", amount]
	cue.remaining = 0.65
	_append(cue)


func _append(cue: Cue) -> void:
	if _cues.size() >= 384:
		_cues.pop_front()
	_cues.append(cue)
	queue_redraw()


func refresh_flags() -> void:
	_redraw_portals()
	queue_redraw()


func _redraw_portals() -> void:
	if not _spawn_portals.is_empty():
		_portal_layer.queue_redraw()


func advance(delta: float) -> void:
	_redraw_portals()
	for index in range(_spawn_portals.size() - 1, -1, -1):
		var portal := _spawn_portals[index]
		if not is_instance_valid(portal.sprite) or not portal.sprite.is_inside_tree():
			_spawn_portals.remove_at(index)
			continue
		portal.elapsed += delta
		portal.reveal(smoothstep(0.0, PORTAL_REVEAL, portal.elapsed) if enabled(&"vfx") else 1.0)
		if portal.elapsed >= PORTAL_DURATION:
			_spawn_portals.remove_at(index)
	for index in range(_cues.size() - 1, -1, -1):
		_cues[index].remaining -= delta
		if _cues[index].remaining <= 0.0:
			_cues.remove_at(index)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(combat):
		return
	if enabled(&"vfx") or enabled(&"areas"):
		for area: PersistentDamageAreas.Area in combat.skills.persistent_areas.active:
			if area.skill.action == HeroSkill.Action.FLASK:
				_draw_acid_pool(area.center, area.radius, area.skill.color, area.elapsed)
			else:
				_draw_thorn_bed(area.center, area.radius, area.skill.color)
	for cue: Cue in _cues:
		_draw_cue(cue)
	for hero: CombatHero in combat._heroes:
		_draw_unit(hero)
	for enemy: CombatBoss in combat._bosses:
		if enemy.special != null and combat.running:
			enemy.special.draw_on(self)
		_draw_unit(enemy)
	if is_instance_valid(combat.arena.tower):
		var tower := combat.arena.tower
		if enabled(&"hitboxes"):
			draw_rect(tower.get_footprint(), Color("#81dcef"), false, 1.0)
		if enabled(&"reach"):
			draw_arc(tower.global_position, tower.attack_radius, 0, TAU, 48, Color("#ffd57ca0"), 1.0)
	if enabled(&"trajectories"):
		for projectile: CombatProjectile in combat.projectiles_layer.get_children():
			if projectile._active:
				var origin := projectile.launch_origin if projectile.fixed else projectile.global_position
				draw_dashed_line(origin, projectile.destination, Color("#f6c785"), 1.0, 5.0)


func _draw_acid_pool(center: Vector2, radius: float, color: Color, elapsed: float) -> void:
	var edge := Color(color, 0.58)
	if enabled(&"vfx"):
		draw_circle(center, radius, Color(edge, 0.12))
		for index in 9:
			var point := center + Vector2.from_angle(index * 2.4) * (index + 1) * radius / 12.0
			var wave := sin(elapsed * 5.0 + index)
			draw_circle(point + Vector2.UP * wave * 4.0, 1.8 + wave, edge, false, 1.0)
	draw_arc(center, radius, 0, TAU, 40, edge, 1.0)


func _draw_thorn_bed(center: Vector2, radius: float, color: Color) -> void:
	var edge := Color(color, 0.58)
	if enabled(&"vfx"):
		draw_circle(center, radius, Color(color, 0.09))
		for index in 12:
			var point := center + Vector2.from_angle(index * 2.4) * (index + 1) * radius / 15.0
			draw_line(point, point + Vector2(-3, -6), edge, 1.0)
			draw_line(point, point + Vector2(2, -10), edge, 1.0)
			draw_line(point, point + Vector2(5, -5), edge, 1.0)
	draw_arc(center, radius, 0, TAU, 40, edge, 1.0)


func _draw_spawn_portals() -> void:
	if not is_instance_valid(combat) or not enabled(&"vfx") or not enabled(&"sprites"):
		return
	var visible_bounds := combat.arena.get_visible_world_rect().grow(40.0)
	for portal: SpawnPortal in _spawn_portals:
		if visible_bounds.has_point(portal.origin):
			_draw_spawn_portal(portal)


func _draw_spawn_portal(portal: SpawnPortal) -> void:
	var age := portal.elapsed
	var opening := lerpf(0.3, 1.0, smoothstep(0.0, 0.12, age))
	var closing := 1.0 - smoothstep(0.72, PORTAL_DURATION, age)
	var radius := maxf(1.0, roundf(portal.radius * opening * lerpf(0.45, 1.0, closing)))
	_portal_layer.draw_set_transform(portal.origin, 0.0, Vector2(1.0, 0.40))
	_portal_layer.draw_circle(Vector2.ZERO, radius + 4, Color("#5f3388", 0.22 * closing))
	_portal_layer.draw_circle(Vector2.ZERO, radius, Color("#150b20", 0.95 * closing))
	_portal_layer.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color("#a368d1", 0.78 * closing), 2.0)
	var turn := age * 6.0
	_portal_layer.draw_arc(Vector2.ZERO, radius - 2, turn, turn + 1.75, 8, Color("#e6a3ff", closing), 2.0)
	_portal_layer.draw_set_transform(Vector2.ZERO)
	for index in range(4):
		var angle := index * 2.4 + turn
		var orbit := Vector2(cos(angle), 0.35 * sin(angle)) * (radius + 5.0)
		var point := (portal.origin + orbit + Vector2.UP * age * (12 + index * 4)).round()
		_portal_layer.draw_rect(Rect2(point, Vector2(2, 2)), Color("#c17ce6", closing * 0.72))


func _draw_cue(cue: Cue) -> void:
	var from := cue.origin
	if not cue.caption.is_empty():
		if not enabled(&"healing" if cue.kind == &"heal" else &"numbers"):
			return
		var fade := clampf(cue.remaining / 0.3, 0.0, 1.0)
		var text_color := Color("#94ffab") if cue.kind == &"heal" else (
			Color("#91d7ff") if cue.kind == &"absorb" else Color("#ffd5bd"))
		var point := from + Vector2(-10, -12 - (0.65 - cue.remaining) * 32.0)
		draw_string(ThemeDB.fallback_font, point, cue.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(text_color, fade))
		return
	var fraction := clampf(cue.remaining / cue.lifetime, 0.0, 1.0)
	var basic := cue.skill.cooldown <= 0.0
	var ink := Color(cue.skill.color, fraction * (0.44 if basic else 0.85))
	if cue.kind == &"area":
		if enabled(&"basic_areas" if basic else &"areas"):
			_draw_area(cue, Color("#f8e6af"), 1.0, true)
		if enabled(&"vfx"):
			_draw_area(cue, ink, lerpf(0.67, 1.0, 1.0 - fraction), false)
		return
	if not enabled(&"vfx"):
		return
	match cue.kind:
		&"slash", &"slash_second":
			var bearing := from.angle_to_point(cue.end)
			var center := from + Vector2.UP * (16.0 if cue.kind == &"slash" else 22.0)
			draw_arc(center, clampf(from.distance_to(cue.end), 12.0, 48.0), bearing - 0.88,
				bearing + 0.88, 12, ink, 1.0 + (1.0 if basic else 3.0) * fraction)
		&"shield_absorb", &"shield_break":
			for index in 6:
				var angle := index * TAU / 6.0
				if cue.kind == &"shield_absorb":
					draw_arc(from, 18, angle, angle + 0.6, 6, ink, 2.0)
				else:
					var shard := from + Vector2.from_angle(angle) * lerpf(28, 16, fraction)
					draw_line(shard, shard + Vector2.from_angle(angle + 0.8) * 5.0, ink, 2.0)
		&"summon_expire":
			draw_arc(from, cue.radius * fraction, 0, TAU, 20, ink, 1.5)
		&"phoenix":
			draw_arc(from, cue.radius * lerpf(0.6, 1.35, 1.0 - fraction), 0, TAU, 32, ink, 2.0, true)
			for index in 4:
				_cross(from + Vector2.from_angle(index * TAU / 4) * cue.radius, 3.0 * fraction, ink)
		&"heal":
			draw_line(from, cue.end, Color(ink, ink.a * 0.5), 2.0)
			draw_arc(cue.end, 11.0 + 8.0 * (1.0 - fraction), 0, TAU, 20, ink, 1.0)
			for index in 3:
				_cross(cue.end + Vector2.from_angle(index * TAU / 3) * 11.0, 3.0, ink)
		_:
			draw_arc(from, lerpf(12, 2, fraction), 0, TAU, 16, ink, 1.5)
			for index in 5:
				var spark := from + Vector2.from_angle(index * TAU / 5) * lerpf(15, 3, fraction)
				draw_rect(Rect2(spark, Vector2(2, 2)), ink)


func _draw_area(cue: Cue, ink: Color, scale_factor: float, exact: bool) -> void:
	var origin := cue.origin if exact else cue.visual_origin
	var end := cue.end if exact else cue.visual_end
	var radius := cue.radius * scale_factor
	var bearing := origin.angle_to_point(end)
	match cue.skill.action:
		HeroSkill.Action.LINE:
			var side := Vector2.from_angle(bearing).orthogonal() * cue.skill.width * 0.5
			var edge := origin.lerp(end, scale_factor)
			var polygon := PackedVector2Array([origin + side, edge + side, edge - side, origin - side])
			if exact:
				polygon.append(origin + side)
				draw_polyline(polygon, ink, 1.0)
			else:
				draw_colored_polygon(PackedVector2Array([origin + side, edge, origin - side]), Color(ink, ink.a * 0.45))
				draw_line(origin, edge, ink, 2.0)
		HeroSkill.Action.CONE:
			var half := deg_to_rad(cue.skill.angle * 0.5)
			var points := PackedVector2Array([origin])
			for index in range(21):
				points.append(origin + Vector2.from_angle(bearing + lerpf(-half, half, index / 20.0)) * radius)
			points.append(origin)
			draw_polyline(points, ink, 1.0 if exact else 3.0)
			if not exact:
				draw_colored_polygon(points, Color(ink, ink.a * 0.15))
		_:
			draw_arc(origin, radius, 0, TAU, 48, ink, 1.0 if exact else 2.0)
			if not exact:
				draw_circle(origin, radius, Color(ink, ink.a * 0.12))
				if cue.skill.action in [HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT, HeroSkill.Action.SUMMON]:
					draw_arc(origin, radius * 0.72, 0, TAU, 32, ink, 1.0)
				for index in 8:
					var particle := origin + Vector2.from_angle(index * TAU / 8 + radius * 0.02) * radius * 0.84
					draw_rect(Rect2(particle, Vector2(2, 2)), ink)


func _draw_progression(hero: CombatHero) -> void:
	var origin := hero.global_position
	if hero.run_level == HeroProgression.MAX_LEVEL:
		draw_set_transform(origin, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 15.0, Color("#ebd59c"), false, 1.5)
		draw_set_transform(Vector2.ZERO)
	var awakening := hero.awakening_flash > 0.0
	var fraction := hero.awakening_flash if awakening else hero.level_flash / 0.6
	if fraction > 0.0:
		var color := Color("#fff5db") if awakening else Color("#f7bd5d")
		draw_arc(origin + Vector2.UP * (1.0 - fraction) * 16.0, lerpf(28.0, 9.0, fraction),
			0.0, TAU, 24, Color(color, fraction), 2.0)


func _draw_unit(unit: CombatUnit) -> void:
	if not unit.is_targetable():
		return
	var hero := unit as CombatHero
	var enemy := unit as CombatBoss
	var origin := unit.global_position
	var point := unit.hit_point.global_position
	var font := ThemeDB.fallback_font
	if enabled(&"hitboxes"):
		draw_arc(origin, unit._body_radius(), 0, TAU, 24, Color("#79daeb"), 1.0)
	if enabled(&"reach"):
		var reach := hero.effective_reach() if hero else enemy._stats.attack_reach
		draw_arc(origin, reach, 0, TAU, 48, Color("#ffd57ca0"), 1.0)
	if enabled(&"detection"):
		var detection := hero.loadout.hero_class.detection_radius if hero else enemy.detection_radius
		if detection > 0.0:
			draw_arc(origin, detection, 0, TAU, 64, Color("#c9a3f780"), 1.0)
	if enabled(&"targets"):
		var target: Node2D
		if hero and is_instance_valid(hero._target):
			target = hero._target
		elif enemy and is_instance_valid(combat.arena.tower):
			target = enemy.get_target(combat.arena.tower)
		if is_instance_valid(target):
			draw_dashed_line(origin, target.global_position, Color("#e7ac78"), 1.0, 5.0)
	if hero:
		if combat.hero_progression != null and enabled(&"vfx") and combat.running:
			_draw_progression(hero)
		var top := origin.y + hero.get_sprite_rect().position.y
		var profile := hero.loadout.hero_class.animation
		if profile and profile.main_frame_size() > hero.get_sprite_rect().size.y:
			var idle_offset := profile.frame_offset(HeroAnimation.Pose.IDLE, 0, false)
			top = origin.y + idle_offset.y - profile.main_frame_size() * 0.5
		var hp := clampf(unit.health.current / unit.health.maximum, 0.0, 1.0)
		var hp_color := Color("#83d89c") if hp > 0.5 else (Color("#f0ca61") if hp > 0.25 else Color("#ea726f"))
		if not combat.lab_mode or enabled(&"hp"):
			_bar(Vector2(origin.x - 15, top - 9), 3, hp, hp_color)
		if hero.skill and (not combat.lab_mode or enabled(&"charge")):
			var charge := hero.skill_charge()
			_bar(Vector2(origin.x - 15, top - 5), 2, charge,
				Color("#fff0aa") if charge >= 1.0 else Color("#dfad43"))
		if hero.skill and enabled(&"skill_reach"):
			var skill := hero.skill
			var radius := skill.radius if skill.action in [HeroSkill.Action.HEAL, HeroSkill.Action.ANTHEM,
				HeroSkill.Action.JUDGMENT] else hero.skill_reach()
			if skill.action != HeroSkill.Action.SUMMON:
				draw_arc(origin, radius, 0, TAU, 48, Color("#b1ceffaf"), 1.0)
	if enemy and unit.health.current < unit.health.maximum and (not combat.lab_mode or enabled(&"hp")):
		var top := origin.y + enemy.get_sprite_rect().position.y
		var fraction := maxf(unit.health.current / unit.health.maximum, 1.0 / ENEMY_HP_WIDTH)
		_bar(Vector2(origin.x - ENEMY_HP_WIDTH * 0.5, top - 4), ENEMY_HP_HEIGHT,
			fraction, ENEMY_HP_COLOR, ENEMY_HP_WIDTH)
	if hero and hero.life_maximum > 0.0 and enabled(&"vfx"):
		draw_line(point + Vector2(-13, -14), point + Vector2(-13 + 26 * hero.life_remaining / hero.life_maximum, -14),
			Color("#d7abff"), 2.0)
	if enabled(&"cooldowns"):
		var remaining := hero._cooldown if hero else enemy._cooldown
		if hero and hero.skill and hero.skill.cooldown > 0.0:
			remaining = hero.special_remaining
		draw_string(font, point + Vector2(-11, -6), "%.1f" % remaining, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	if unit == selected:
		draw_arc(origin, unit._body_radius() + 5, 0, TAU, 24, Color("#f1ca82"), 2.0)
	if enabled(&"vfx"):
		if unit.health.shield > 0.0:
			draw_arc(point, 18, -PI, 0, 18, Color("#ffde778e"), 2.0)
		if unit.statuses.has(&"blessing"):
			draw_arc(point, 14, PI, TAU, 18, Color("#eec777b0"), 1.0)
		if unit.statuses.has(&"anthem"):
			draw_string(font, point + Vector2(-5, -17), "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#8df4ee"))
	if enabled(&"statuses"):
		var names := PackedStringArray(unit.statuses.keys())
		draw_string(font, point + Vector2(-15, -25), " · ".join(names), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#cef1a5"))


func _bar(point: Vector2, height: float, fraction: float, ink: Color, width: float = 30.0) -> void:
	draw_rect(Rect2(point, Vector2(width, height)), Color("#25252a"))
	if fraction > 0.0:
		draw_rect(Rect2(point, Vector2(width * fraction, height)), ink)


func _cross(point: Vector2, width: float, ink: Color) -> void:
	draw_line(point - Vector2(width, 0), point + Vector2(width, 0), ink, 1.5)
	draw_line(point - Vector2(0, width), point + Vector2(0, width), ink, 1.5)
