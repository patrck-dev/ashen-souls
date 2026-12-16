class_name PersistentDamageAreas
extends RefCounted

const EPSILON := 0.000001

class Area:
	var geometry: HeroActionArea
	var starts_at := 0.0
	var initial_damage := -1.0
	var pulses_left := -1
	var center: Vector2
	var radius_squared: float
	var radius: float:
		set(value):
			radius = value
			radius_squared = value * value
	var duration: float
	var pulse_damage: float
	var card_effect: SoulCardEffect
	var pulse_callback: Callable
	var move_callback: Callable
	var tracked_target: CombatTarget
	var retarget_remaining := 0.0
	var boss_scale := 1.0
	var interval: float
	var next_pulse: float
	var elapsed: float
	var limit: int
	var source: int
	var skill: HeroSkill

	func has_started() -> bool:
		return elapsed + PersistentDamageAreas.EPSILON >= starts_at

var active: Array[Area] = []


func add(center: Vector2, skill: HeroSkill, power: float, source: int) -> Area:
	return _add_area(center, skill, power, source)


func add_hero_damage(geometry: HeroActionArea, skill: HeroSkill, power: float, source: int, boss_scale: float) -> Area:
	var area := _add_area(geometry.origin, skill, power, source)
	if area != null:
		area.geometry = geometry
		area.radius = geometry.radius
		area.boss_scale = boss_scale
		area.pulse_damage *= skill.pulse_secondary_scale
		if skill.pulse_attack_scale > 0.0:
			area.pulse_damage = power * skill.damage * skill.pulse_attack_scale
		area.pulses_left = skill.hits if skill.hits > 1 else -1
	return area


func add_timed(duration: float, interval: float, callback: Callable) -> void:
	var skill := HeroSkill.new()
	skill.duration = duration
	skill.tick_interval = interval
	var timed := _add_area(Vector2.ZERO, skill, 0.0, 0)
	if timed != null:
		timed.pulse_callback = callback


func after(delay: float, callback: Callable) -> void:
	if delay <= EPSILON:
		callback.call()
	else:
		add_timed(delay, delay, callback)


func _add_area(center: Vector2, skill: HeroSkill, power: float, source: int) -> Area:
	if skill.duration <= 0.0 or skill.tick_interval <= EPSILON:
		return null
	var area := Area.new()
	area.center = center
	area.radius = skill.radius
	area.duration = skill.duration
	area.pulse_damage = power * skill.secondary
	area.interval = skill.tick_interval
	area.next_pulse = area.interval
	area.limit = skill.limit + skill.pulse_limit_bonus if skill.limit > 0 else 0
	area.source = source
	area.skill = skill
	active.append(area)
	return area


func cancel_source(source: int) -> void:
	for index in range(active.size() - 1, -1, -1):
		if active[index].geometry != null and active[index].source == source:
			active.remove_at(index)


func advance(delta: float, pulse: Callable) -> void:
	for area: Area in active.duplicate():
		if not active.has(area):
			continue
		var previous := area.elapsed
		area.elapsed += delta
		var motion_time := previous

		var through := minf(area.elapsed, area.duration) + EPSILON
		while area.next_pulse <= through and active.has(area):
			if area.move_callback.is_valid():
				area.move_callback.call(area, maxf(0.0, area.next_pulse - motion_time))
				motion_time = area.next_pulse
			if area.initial_damage >= 0.0:
				var initial := area.initial_damage
				area.initial_damage = -1.0
				pulse.call(area, initial, false)
			elif area.pulses_left != 0:
				if area.pulses_left > 0:
					area.pulses_left -= 1
				pulse.call(area, area.pulse_damage, true)
			else:
				break
			area.next_pulse += area.interval
		if active.has(area) and area.move_callback.is_valid():
			area.move_callback.call(area, maxf(0.0, minf(area.elapsed, area.duration) - motion_time))
		if area.elapsed + EPSILON >= area.duration:
			active.erase(area)
