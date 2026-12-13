class_name PersistentDamageAreas
extends RefCounted

const EPSILON := 0.000001

class Area:
	var center: Vector2
	var radius: float
	var duration: float
	var pulse_damage: float
	var heal_fraction: float
	var boss_scale := 1.0
	var interval: float
	var next_pulse: float
	var elapsed: float
	var limit: int
	var source: int
	var skill: HeroSkill

var active: Array[Area] = []


func add(center: Vector2, skill: HeroSkill, power: float, source: int) -> void:
	_add_area(center, skill, power, source, 0.0)


func add_hero_damage(center: Vector2, skill: HeroSkill, power: float, source: int, boss_scale: float) -> void:
	var area := _add_area(center, skill, power, source, 0.0)
	if area != null:
		area.boss_scale = boss_scale


func add_healing(center: Vector2, skill: HeroSkill, heal_fraction: float) -> void:
	_add_area(center, skill, 0.0, 0, heal_fraction)


func _add_area(center: Vector2, skill: HeroSkill, power: float, source: int, heal_fraction: float) -> Area:
	if skill.duration <= 0.0 or skill.tick_interval <= EPSILON:
		return null
	var area := Area.new()
	area.center = center
	area.radius = skill.radius
	area.duration = skill.duration
	area.pulse_damage = power * skill.secondary
	area.heal_fraction = heal_fraction
	area.interval = skill.tick_interval
	area.next_pulse = area.interval
	area.limit = skill.limit + skill.pulse_limit_bonus if skill.limit > 0 else 0
	area.source = source
	area.skill = skill
	active.append(area)
	return area


func advance(delta: float, pulse: Callable) -> void:
	var kept := 0
	for area: Area in active:
		area.elapsed += delta
		var through := minf(area.elapsed, area.duration) + EPSILON
		# Inclui o pulso da borda final e recupera os intervalos cobertos por um passo longo.
		while area.next_pulse <= through:
			area.next_pulse += area.interval
			pulse.call(area)
		if area.elapsed + EPSILON < area.duration:
			active[kept] = area
			kept += 1
	active.resize(kept)
