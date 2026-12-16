class_name SkillVisuals
extends Node2D

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const BASIC_GEOMETRY_COLOR := Color("#95e7ff")
const SKILL_GEOMETRY_COLOR := Color("#ffd989")
const ENEMY_HP_COLOR := Color("#ed534e")
const ENEMY_HP_WIDTH := 18.0
const ENEMY_HP_HEIGHT := 2
const PORTAL_DURATION := CombatBoss.SPAWN_WAIT + 0.12
const PORTAL_REVEAL := 0.22
const DEFENSE_RADIUS_COLOR := Color("#8fe0ba")
const CHASE_RADIUS_COLOR := Color("#ffb36b")
const F6_REFRESH_USEC := 83334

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
	var diagnostic_only := false
	var geometry: HeroActionArea
	var impact_marker := false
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

var card_effects := SoulCardVisuals.new()
var action_visuals := HeroActionVisuals.new()
var combat: ArenaCombat
var flags: Dictionary[StringName, bool] = {&"vfx": true, &"sprites": true}
var selected: CombatHero:
	set(value):
		selected = value
		queue_redraw()
var _cues: Array[Cue] = []
var _spawn_portals: Array[SpawnPortal] = []
var _portal_layer: Node2D
var _f6_static: Node2D
var _f6_dynamic: Node2D
var _f6_refresh_at := 0
var _f6_axes_cache := Vector4.ZERO
var _f6_tower_cache := Vector3.ZERO
var show_combat_geometry := false:
	set(value):
		show_combat_geometry = value
		if is_node_ready():
			_set_f6_visible(value)


func _ready() -> void:
	card_effects.enabled = SoulChoices.ACTIVE_EFFECTS.show_geometry
	add_child(card_effects)
	z_index = 8
	_portal_layer = Node2D.new()
	_portal_layer.z_as_relative = false
	# Mesmo Z do terreno, desenhado depois dele e antes das unidades.
	_portal_layer.z_index = -1
	_portal_layer.draw.connect(_draw_spawn_portals)
	add_child(_portal_layer)
	_f6_static = Node2D.new()
	_f6_static.show_behind_parent = true
	_f6_static.draw.connect(_draw_movement_limits)
	add_child(_f6_static)
	_f6_dynamic = Node2D.new()
	_f6_dynamic.draw.connect(_draw_f6_dynamic)
	add_child(_f6_dynamic)
	_set_f6_visible(show_combat_geometry)
	combat.arena.framing_changed.connect(_redraw_portals)


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not combat.running or event is not InputEventKey:
		return
	if not event.pressed or event.echo or (event.keycode != KEY_F6 and event.physical_keycode != KEY_F6):
		return
	show_combat_geometry = not show_combat_geometry
	get_viewport().set_input_as_handled()


func _set_f6_visible(value: bool) -> void:
	_f6_static.visible = value
	_f6_dynamic.visible = value
	set_process(value)
	if value:
		_f6_refresh_at = 0
		_process(0.0)
	else:
		for index in range(_cues.size() - 1, -1, -1):
			if _cues[index].diagnostic_only:
				_cues.remove_at(index)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if now < _f6_refresh_at or not is_instance_valid(combat):
		return
	_f6_refresh_at = now + F6_REFRESH_USEC
	var tower := combat.arena.tower
	if is_instance_valid(tower):
		_f6_static.position = to_local(tower.global_position)
		var defense := combat.hero_defense_axes
		var chase := combat.hero_pursuit_axes
		var axes := Vector4(defense.x, defense.y, chase.x, chase.y)
		var tower_geometry := Vector3(combat.tower_protection_radius, GroundArea.settings.axis_scale.y,
			0.0 if enabled(&"reach") else tower.attack_radius)
		if axes != _f6_axes_cache or tower_geometry != _f6_tower_cache:
			_f6_axes_cache = axes
			_f6_tower_cache = tower_geometry
			_f6_static.queue_redraw()
	_f6_dynamic.queue_redraw()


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
	for portal: SpawnPortal in _spawn_portals:
		portal.reveal(1.0)
	_spawn_portals.clear()
	_portal_layer.queue_redraw()


func add_effect(kind: StringName, skill: HeroSkill, origin: Vector2, end: Vector2, radius: float) -> Cue:
	var diagnostic_only := not enabled(&"vfx") and not _shows_action_geometry(skill)
	if diagnostic_only and not show_combat_geometry:
		return null
	var cue := Cue.new()
	cue.diagnostic_only = diagnostic_only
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


func add_action_area(skill: HeroSkill, geometry: HeroActionArea) -> void:
	var diagnostic_only := not (_shows_action_geometry(skill) or (enabled(&"vfx") and geometry.is_ellipse()))
	if diagnostic_only and not show_combat_geometry:
		return
	var cue := Cue.new()
	cue.diagnostic_only = diagnostic_only
	cue.skill = skill
	cue.geometry = geometry
	_append(cue)


func add_action_impact(skill: HeroSkill, point: Vector2) -> void:
	var diagnostic_only := not _shows_action_geometry(skill)
	if diagnostic_only and not show_combat_geometry:
		return
	var cue := Cue.new()
	cue.diagnostic_only = diagnostic_only
	cue.skill = skill
	cue.impact_marker = true
	cue.origin = point
	_append(cue)


func _shows_action_geometry(skill: HeroSkill) -> bool:
	return enabled(&"basic_areas" if skill.cooldown <= 0.0 else &"areas")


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
	action_visuals.show_effects = enabled(&"vfx")
	action_visuals.advance(0.0)
	_portal_layer.queue_redraw()
	queue_redraw()


func _redraw_portals() -> void:
	if not _spawn_portals.is_empty():
		_portal_layer.queue_redraw()


func advance(delta: float) -> void:
	card_effects.advance(delta)
	action_visuals.show_effects = enabled(&"vfx")
	action_visuals.advance(delta)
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
			if area.card_effect != null or area.pulse_callback.is_valid():
				continue
			if area.geometry != null:
				if area.has_started():
					_draw_action_area(area.geometry, area.skill)
				continue
			if area.skill.action == HeroSkill.Action.FLASK:
				_draw_acid_pool(area.center, area.radius, area.skill.color, area.elapsed)
			else:
				_draw_thorn_bed(area.center, area.radius, area.skill.color)
	for cue: Cue in _cues:
		if not cue.diagnostic_only:
			_draw_cue(cue)
	for hero: CombatHero in combat._heroes:
		_draw_unit(hero)
	for enemy: CombatBoss in combat._bosses:
		if enemy.special != null and combat.running:
			enemy.special.draw_on(self)
		_draw_unit(enemy)
	if combat.lab_mode and enabled(&"hp"):
		for unit: CombatTarget in combat.enemy_targets():
			var enemy := unit as LightweightEnemy
			if is_instance_valid(enemy) and enemy.is_targetable():
				_draw_enemy_hp(enemy, enemy.current_hp(), enemy.stats.max_hp)
	if is_instance_valid(combat.arena.tower):
		var tower := combat.arena.tower
		if enabled(&"hitboxes"):
			draw_rect(tower.get_footprint(), Color("#81dcef"), false, 1.0)
		if enabled(&"reach"):
			GroundArea.draw_ring(self, tower.global_position, tower.attack_radius, Color("#ffd57ca0"), 1.0)
	if enabled(&"effect_origins"):
		action_visuals.draw_origins(self)
	if enabled(&"trajectories"):
		_draw_projectiles(self, false)


func _draw_projectiles(canvas: Node2D, hero_only: bool) -> void:
	for projectile: CombatProjectile in combat.projectiles_layer.get_children():
		if projectile._active and (not hero_only or projectile.source_is_hero):
			var origin := projectile.launch_origin
			var end := projectile.destination
			var ink := Color("#f6c785")
			canvas.draw_circle(origin, 3.0, ink, false, 1.0)
			if projectile.fixed and projectile.arc_height > 0.0:
				var path := PackedVector2Array()
				var height := minf(projectile.arc_height, origin.distance_to(end) * 0.4)
				for index in range(21):
					var progress := index / 20.0
					path.append(origin.lerp(end, progress) + Vector2.UP * sin(progress * PI) * height)
				canvas.draw_polyline(path, ink, 1.0, true)
			else:
				canvas.draw_dashed_line(origin, end, ink, 1.0, 5.0)


func _draw_f6_dynamic() -> void:
	if not show_combat_geometry or not is_instance_valid(combat):
		return
	_draw_f6_reaches()
	for area: PersistentDamageAreas.Area in combat.skills.persistent_areas.active:
		if area.card_effect != null or area.pulse_callback.is_valid():
			continue
		if area.geometry != null:
			if area.has_started() and not _shows_action_geometry(area.skill):
				_draw_geometry(area.geometry, area.skill, _f6_dynamic)
		elif not enabled(&"vfx") and not enabled(&"areas"):
			GroundArea.draw_ring(_f6_dynamic, area.center, area.radius, Color(area.skill.color, 0.58), 1.0)
	for cue: Cue in _cues:
		if cue.skill == null or _shows_action_geometry(cue.skill):
			continue
		if cue.geometry != null:
			_draw_geometry(cue.geometry, cue.skill, _f6_dynamic)
		elif cue.impact_marker:
			var ink := BASIC_GEOMETRY_COLOR if cue.skill.cooldown <= 0.0 else SKILL_GEOMETRY_COLOR
			_cross(cue.origin, 5.0, ink, _f6_dynamic)
		elif cue.kind == &"area":
			_draw_area(cue, Color("#f8e6af"), 1.0, true, _f6_dynamic)
	card_effects.draw_areas(_f6_dynamic)
	if not enabled(&"trajectories"):
		_draw_projectiles(_f6_dynamic, true)


func _draw_f6_reaches() -> void:
	var basic_lines := PackedVector2Array()
	var skill_lines := PackedVector2Array()
	var show_basic := not enabled(&"reach")
	var show_skill := not enabled(&"skill_reach")
	for hero: CombatHero in combat._heroes:
		if not hero.is_targetable():
			continue
		if show_basic:
			_append_reach(basic_lines, hero.global_position, hero.effective_reach())
		if show_skill and hero.skill != null and hero.skill.action != HeroSkill.Action.SUMMON \
				and hero.skill.action not in HeroSkills.SUPPORT:
			_append_reach(skill_lines, hero.global_position, hero.skill_reach())
	if not basic_lines.is_empty():
		_f6_dynamic.draw_multiline(basic_lines, Color("#ffd57ca0"))
	if not skill_lines.is_empty():
		_f6_dynamic.draw_multiline(skill_lines, Color("#b1ceffaf"))


func _append_reach(lines: PackedVector2Array, center: Vector2, reach: float) -> void:
	var axes := GroundArea.settings.axis_scale * (reach + CombatHero.ATTACK_TOLERANCE)
	var previous := center + Vector2(axes.x, 0.0)
	for index in range(1, 65):
		var point := center + Vector2.from_angle(TAU * index / 64.0) * axes
		lines.append(previous)
		lines.append(point)
		previous = point


func _draw_movement_limits() -> void:
	if not show_combat_geometry:
		return
	var defense := Vector2(_f6_axes_cache.x, _f6_axes_cache.y)
	var chase := Vector2(_f6_axes_cache.z, _f6_axes_cache.w)
	var outline := PackedVector2Array()
	for index in 128:
		outline.append(Vector2.from_angle(TAU * index / 128.0) * defense)
	_f6_static.draw_colored_polygon(outline, Color(DEFENSE_RADIUS_COLOR, 0.055))
	outline.append(outline[0])
	_f6_static.draw_polyline(outline, DEFENSE_RADIUS_COLOR, 1.5, true)
	const DASH_COUNT := 72
	var angle_step := TAU / DASH_COUNT
	var dashes := PackedVector2Array()
	for index in DASH_COUNT:
		var angle := index * angle_step
		dashes.append(Vector2.from_angle(angle) * chase)
		var midpoint := Vector2.from_angle(angle + angle_step * 0.29) * chase
		dashes.append(midpoint)
		dashes.append(midpoint)
		dashes.append(Vector2.from_angle(angle + angle_step * 0.58) * chase)
	_f6_static.draw_multiline(dashes, CHASE_RADIUS_COLOR)
	var protection := _f6_tower_cache.x
	if protection > 0.0:
		var ink := Color("#87dfff")
		GroundArea.draw_ring(_f6_static, Vector2.ZERO, protection, ink, 1.5)
		var label_position := Vector2.DOWN * (protection * _f6_tower_cache.y + 15.0)
		_draw_radius_label(label_position, "Tower Protection Radius · %s u" % String.num(protection, 2), ink)
	if _f6_tower_cache.z > 0.0:
		GroundArea.draw_ring(_f6_static, Vector2.ZERO, _f6_tower_cache.z, Color("#ffd57ca0"), 1.0)
	_draw_radius_label(Vector2.from_angle(-2.1) * defense, _radius_label("Defense Radius", defense), DEFENSE_RADIUS_COLOR)
	_draw_radius_label(Vector2.from_angle(-1.04) * chase, _radius_label("Max Chase Radius", chase), CHASE_RADIUS_COLOR)


func _radius_label(title: String, axes: Vector2) -> String:
	return "%s · %s × %s u" % [title, String.num(axes.x, 2), String.num(axes.y, 2)]


func _draw_radius_label(anchor: Vector2, label: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	const FONT_SIZE := 14
	var size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var origin := anchor - size * 0.5
	_f6_static.draw_rect(Rect2(origin, size).grow(4.0), Color("#14191de8"))
	_f6_static.draw_string(font, origin + Vector2(0.0, font.get_ascent(FONT_SIZE)), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _draw_acid_pool(center: Vector2, radius: float, color: Color, elapsed: float) -> void:
	var edge := Color(color, 0.58)
	if enabled(&"vfx"):
		GroundArea.draw_fill(self, center, radius, Color(edge, 0.12))
		for index in 9:
			var radial: Vector2 = Vector2.from_angle(index * 2.4) * GroundArea.settings.axis_scale
			var point := center + radial * (index + 1) * radius / 12.0
			var wave := sin(elapsed * 5.0 + index)
			draw_circle(point + Vector2.UP * wave * 4.0, 1.8 + wave, edge, false, 1.0)
	GroundArea.draw_ring(self, center, radius, edge, 1.0)


func _draw_thorn_bed(center: Vector2, radius: float, color: Color) -> void:
	var edge := Color(color, 0.58)
	if enabled(&"vfx"):
		GroundArea.draw_fill(self, center, radius, Color(color, 0.09))
		for index in 12:
			var radial: Vector2 = Vector2.from_angle(index * 2.4) * GroundArea.settings.axis_scale
			var point := center + radial * (index + 1) * radius / 15.0
			draw_line(point, point + Vector2(-3, -6), edge, 1.0)
			draw_line(point, point + Vector2(2, -10), edge, 1.0)
			draw_line(point, point + Vector2(5, -5), edge, 1.0)
	GroundArea.draw_ring(self, center, radius, edge, 1.0)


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


func _draw_geometry(area: HeroActionArea, skill: HeroSkill, canvas: Node2D) -> void:
	var ink := BASIC_GEOMETRY_COLOR if skill.cooldown <= 0.0 else SKILL_GEOMETRY_COLOR
	var line := area.outline()
	canvas.draw_polyline(line, Color(0.08, 0.09, 0.11, 0.8), 3.0, true)
	canvas.draw_polyline(line, ink, 1.3, true)


func _draw_action_area(area: HeroActionArea, skill: HeroSkill) -> void:
	if _shows_action_geometry(skill):
		_draw_geometry(area, skill, self)
	elif enabled(&"vfx") and area.is_ellipse():
		GroundArea.draw_ring(self, area.origin, area.radius, Color(skill.color, 0.34), 1.0)


func _draw_cue(cue: Cue) -> void:
	if cue.geometry != null:
		_draw_action_area(cue.geometry, cue.skill)
		return
	if cue.impact_marker:
		if _shows_action_geometry(cue.skill):
			var marker_ink := BASIC_GEOMETRY_COLOR if cue.skill.cooldown <= 0.0 else SKILL_GEOMETRY_COLOR
			_cross(cue.origin, 5.0, marker_ink)
		return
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
		if _shows_action_geometry(cue.skill):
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


func _draw_area(cue: Cue, ink: Color, scale_factor: float, exact: bool, canvas: Node2D = null) -> void:
	if canvas == null:
		canvas = self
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
				canvas.draw_polyline(polygon, ink, 1.0)
			else:
				canvas.draw_colored_polygon(PackedVector2Array([origin + side, edge, origin - side]), Color(ink, ink.a * 0.45))
				canvas.draw_line(origin, edge, ink, 2.0)
		HeroSkill.Action.CONE:
			var half := deg_to_rad(cue.skill.angle * 0.5)
			var points := PackedVector2Array([origin])
			for index in range(21):
				points.append(origin + Vector2.from_angle(bearing + lerpf(-half, half, index / 20.0)) * radius)
			points.append(origin)
			canvas.draw_polyline(points, ink, 1.0 if exact else 3.0)
			if not exact:
				canvas.draw_colored_polygon(points, Color(ink, ink.a * 0.15))
		_:
			GroundArea.draw_ring(canvas, origin, radius, ink, 1.0 if exact else 2.0)
			if not exact:
				GroundArea.draw_fill(canvas, origin, radius, Color(ink, ink.a * 0.12))
				if cue.skill.action in [HeroSkill.Action.ANTHEM, HeroSkill.Action.JUDGMENT, HeroSkill.Action.SUMMON]:
					GroundArea.draw_ring(canvas, origin, radius * 0.72, ink, 1.0)
				for index in 8:
					var radial: Vector2 = Vector2.from_angle(index * TAU / 8 + radius * 0.02) * GroundArea.settings.axis_scale
					var particle := origin + radial * radius * 0.84
					canvas.draw_rect(Rect2(particle, Vector2(2, 2)), ink)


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
	if hero and enabled(&"reach"):
		GroundArea.draw_ring(self, origin, hero.effective_reach() + CombatHero.ATTACK_TOLERANCE,
			Color("#ffd57ca0"), 1.0)
	elif enemy and enabled(&"reach"):
		draw_arc(origin, enemy._stats.attack_reach, 0, TAU, 48, Color("#ffd57ca0"), 1.0)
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
			if skill.action != HeroSkill.Action.SUMMON and skill.action not in HeroSkills.SUPPORT:
				GroundArea.draw_ring(self, origin, hero.skill_reach() + CombatHero.ATTACK_TOLERANCE,
					Color("#b1ceffaf"), 1.0)
	if enemy and (not combat.lab_mode or enabled(&"hp")):
		_draw_enemy_hp(enemy, unit.health.current, unit.health.maximum)
	if enemy and enemy.sprite.is_visible_in_tree():
		var rank := enemy.skull_rank()
		if rank > 0:
			var skulls := "☠".repeat(rank)
			var top := origin.y + enemy.visual_sprite_rect().position.y
			var width := font.get_string_size(skulls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var anchor := Vector2(origin.x - width * 0.5, top - 13.0)
			draw_string_outline(font, anchor, skulls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 2, Color("#20191b"))
			draw_string(font, anchor, skulls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f3d8bb"))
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


func _draw_enemy_hp(unit: CombatTarget, current: float, maximum: float) -> void:
	if current <= 0.0 or current >= maximum:
		return
	var origin := unit.global_position
	var boss := unit as CombatBoss
	var top := origin.y + (boss.visual_sprite_rect() if boss != null else unit.get_sprite_rect()).position.y
	var fraction := maxf(current / maximum, 1.0 / ENEMY_HP_WIDTH)
	_bar(Vector2(origin.x - ENEMY_HP_WIDTH * 0.5, top - 4), ENEMY_HP_HEIGHT,
		fraction, ENEMY_HP_COLOR, ENEMY_HP_WIDTH)


func _bar(point: Vector2, height: float, fraction: float, ink: Color, width: float = 30.0) -> void:
	draw_rect(Rect2(point, Vector2(width, height)), Color("#25252a"))
	if fraction > 0.0:
		draw_rect(Rect2(point, Vector2(width * fraction, height)), ink)


func _cross(point: Vector2, width: float, ink: Color, canvas: Node2D = null) -> void:
	if canvas == null:
		canvas = self
	canvas.draw_line(point - Vector2(width, 0), point + Vector2(width, 0), ink, 1.5)
	canvas.draw_line(point - Vector2(0, width), point + Vector2(0, width), ink, 1.5)
