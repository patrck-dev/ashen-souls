class_name ArenaCombat
extends Node

signal enemy_defeated(spawn_id: int)
signal hero_defeated(spawn_id: int)
signal unit_added(unit: CombatUnit)
signal defeated
signal run_finished(result: RunResult)

enum Drop { READY, INACTIVE, UNAVAILABLE, COOLDOWN, BOUNDS, OCCUPIED }

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const HERO_SCENE: PackedScene = preload("res://scenes/hero.tscn")
const SPAWN_ATTEMPTS: int = 12
const REPOSITION_INTERVAL: float = 5.0

@export var enemy_configs: Array[EnemyConfig]
@export var level_two_stats: EnemyStats
@export var boss_config: EnemyConfig
@export var starting_team: Array[HeroLoadout]
@export_range(120.0, 2000.0) var max_distance_from_tower: float = 700.0
@export_range(0.0, 5.0, 0.01) var combat_movement_recovery: float = 0.5
@export_range(0.0, 5.0, 0.01) var hit_duration := 0.5
@export_range(0.0, 5.0, 0.01) var stagger_protection_duration := 1.0
@export_range(0.0, 0.25, 0.01) var stagger_protection_damage_reduction := 0.0
@export_range(0.1, 30.0) var spawn_interval: float = 1.8
@export_range(0.1, 30.0) var level_two_interval: float = 1.2
@export var spawn_seed: int = 704

@onready var arena: AshenArena = get_parent() as AshenArena
@onready var progress: RunProgress = $"../Progress"
@onready var crystals: CrystalCollection = $"../CrystalCollection"
@onready var enemies_layer: Node2D = $"../Enemies"
@onready var heroes_layer: Node2D = $"../Heroes"
@onready var projectiles_layer: Node2D = $"../Projectiles"
@onready var death_effects: DeathEffects = $"../DeathEffects"

var skills := HeroSkills.new()
var visuals: SkillVisuals
var lab_mode: bool
var lab_survival: bool
var spawn_enabled := true
var enemy_ai := true
var hero_ai := true
var basic_enabled := true
var skill_enabled := true
var skill_cdr_by_class: Dictionary[StringName, float] = {}
var tower_attack := true
var _next_hero_id := 1

var running: bool
var elapsed_seconds: float
var reposition_remaining: float
var reposition_interval: float = REPOSITION_INTERVAL
var _enemies: Array[CombatEnemy] = []
var _heroes: Array[CombatHero] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawn_delay: float
var _next_spawn_id: int = 1
var _hero_deaths: int


func start() -> void:
	_rng.seed = spawn_seed
	_spawn_delay = spawn_interval
	arena.tower.destroyed.connect(_on_tower_destroyed, CONNECT_ONE_SHOT)
	progress.finished.connect(_on_run_finished, CONNECT_ONE_SHOT)
	crystals.start(spawn_seed, arena.tower.crystal_collect_point)
	crystals.absorbed.connect(progress.collect_crystal)
	visuals = SkillVisuals.new()
	death_effects.manual_hero_clock = lab_mode
	visuals.combat = self
	arena.add_child(visuals)
	skills.effect.connect(visuals.add_effect)
	skills.aimed_area.connect(visuals.add_aimed_area)
	_spawn_initial_team()
	running = true


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not running or progress.boss_defeated:
		return
	elapsed_seconds += delta
	crystals.advance(delta)
	reposition_remaining = maxf(0.0, reposition_remaining - delta)
	visuals.advance(delta)
	death_effects.advance_heroes(delta)
	var tower: CombatTower = arena.tower
	var footprint: Rect2 = tower.get_footprint()
	for hero: CombatHero in _heroes.duplicate():
		if not hero.is_targetable():
			continue
		if hero.life_maximum > 0.0:
			hero.life_remaining -= delta
			if hero.life_remaining <= 0.000001:
				skills.effect.emit(&"summon_expire", HeroSkill.for_class(&"necromancer"),
					hero.global_position, hero.global_position, 18.0)
				remove_hero(hero)
				continue
		hero.advance_hit_and_animation(delta)
		skills.advance_unit(hero, delta)
	for enemy: CombatEnemy in _enemies.duplicate():
		skills.advance_unit(enemy, delta)
		if enemy.regeneration > 0.0:
			enemy.health.heal(enemy.regeneration * delta)
		if enemy_ai and enemy.health.is_alive():
			enemy.advance(delta, tower, footprint, _heroes)
		if not running or progress.boss_defeated:
			return
	skills.advance_pools(_enemies, delta)
	if not running or progress.boss_defeated:
		return

	for child: Node in projectiles_layer.get_children():
		var projectile: CombatProjectile = child as CombatProjectile
		projectile.advance(delta)
		if not running or progress.boss_defeated:
			return

	for hero: CombatHero in _heroes.duplicate():
		if hero.is_targetable():
			if hero_ai:
				hero.advance(delta, _enemies, tower.global_position, footprint,
					arena.world_bounds, max_distance_from_tower)
			else:
				hero.advance_movement_recovery(delta)
				if hero.hit_remaining > 0.0 or hero.twin_hits > 0 or hero.skill_apply_remaining > 0.0:
					hero.advance_action_clock(delta)
				hero.animation_player.advance_locomotion(0.0, hero.loadout.move_speed, hero.hit_remaining > 0.0)
		if not running or progress.boss_defeated:
			return

	var target: CombatEnemy = tower.aim_shot(delta, _enemies) if tower_attack else null
	if target != null:
		_fire_projectile(tower, tower.arrow_origin.global_position, target,
			tower.arrow_speed, tower.attack_damage)

	if spawn_enabled:
		_advance_spawns(delta)


func pick_hero(point: Vector2) -> CombatHero:
	var selected: CombatHero = null
	if not running or progress.boss_defeated:
		return selected
	for hero: CombatHero in _heroes:
		if hero.get_sprite_rect().has_point(point - hero.global_position):
			if selected == null or hero.global_position.y >= selected.global_position.y:
				selected = hero
	return selected


func check_drop(hero: CombatHero, destination: Vector2) -> Drop:
	if not running or progress.boss_defeated:
		return Drop.INACTIVE
	if not is_instance_valid(hero) or not _heroes.has(hero) or not hero.health.is_alive():
		return Drop.UNAVAILABLE
	if reposition_remaining > 0.000001:
		return Drop.COOLDOWN

	var candidate: Rect2 = hero.get_sprite_rect()
	candidate.position += destination
	if not arena.combat_bounds.encloses(candidate) or (
		destination.distance_squared_to(arena.tower.global_position) > max_distance_from_tower ** 2
	):
		return Drop.BOUNDS
	var footprint := arena.tower.get_footprint()
	var nearest := destination.clamp(footprint.position, footprint.end)
	if destination.distance_squared_to(nearest) < hero._body_radius() ** 2 or not _is_spawn_clear(candidate):
		return Drop.OCCUPIED
	for ally: CombatHero in _heroes:
		var occupied: Rect2 = ally.get_sprite_rect()
		occupied.position += ally.global_position
		if ally != hero and candidate.intersects(occupied):
			return Drop.OCCUPIED
	return Drop.READY


func try_reposition(hero: CombatHero, destination: Vector2) -> Drop:
	var result: Drop = check_drop(hero, destination)
	if result == Drop.READY:
		hero.relocate(destination)
		reposition_remaining = reposition_interval
	return result


func _fire_projectile(source: Node2D, origin: Vector2, target: CombatEnemy,
		speed: float, damage: float, magic: bool = false, impact: Callable = Callable()) -> CombatProjectile:
	var projectile: CombatProjectile = CombatProjectile.new()
	projectile.source = source
	projectile.launch_origin = origin
	projectile.impact = impact
	projectile.effects_visible = visuals.enabled(&"vfx")
	projectile.target = target
	projectile.speed = speed
	projectile.damage = damage
	projectile.magic = magic
	projectile.position = projectiles_layer.to_local(origin)
	projectiles_layer.add_child(projectile)
	var destination: Vector2 = target.hit_point.global_position
	projectile.destination = destination
	if not origin.is_equal_approx(destination):
		projectile.look_at(destination)
	return projectile


func _spawn_initial_team() -> void:
	var points: PackedVector2Array = arena.get_hero_spawn_points()
	var placement_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	placement_rng.seed = spawn_seed
	for setup: HeroLoadout in starting_team:
		if points.is_empty() and not lab_survival:
			return
		if setup == null or setup.hero_class == null or setup.max_hp <= 0:
			continue
		if points.is_empty():
			var offset := _heroes.size() - arena.get_hero_spawn_points().size()
			add_hero(setup, arena.tower.global_position + Vector2(-140 + (offset % 10) * 30,
				105 + floori(offset / 10.0) * 25))
		else:
			var point_index: int = placement_rng.randi_range(0, points.size() - 1)
			var start_position: Vector2 = points[point_index]
			points.remove_at(point_index)
			add_hero(setup, start_position)


func add_hero(setup: HeroLoadout, position: Vector2, owner_id: int = 0) -> CombatHero:
	var hero: CombatHero = HERO_SCENE.instantiate()
	hero.configure(setup, _next_hero_id)
	_next_hero_id += 1
	hero.skill = setup.effective_skill if setup.effective_skill else HeroSkill.for_class(setup.hero_class.id)
	hero.basic = setup.effective_basic if setup.effective_basic else HeroSkill.basic_for_class(setup.hero_class.id)
	hero.skill_cdr = clampf(setup.mastery_cdr + skill_cdr_by_class.get(setup.hero_class.id, 0.0), 0.0, 0.25)
	hero.special_remaining = hero.skill_cooldown()
	hero.skill_arena = self
	hero.summoner_id = owner_id
	hero.position = heroes_layer.to_local(position)
	hero.died.connect(_on_hero_died, CONNECT_ONE_SHOT)
	heroes_layer.add_child(hero)
	_heroes.append(hero)
	hero.health.resolved.connect(_on_hero_health_resolved.bind(hero))
	unit_added.emit(hero)
	return hero


func _on_hero_health_resolved(kind: StringName, _amount: float, _source: int, hero: CombatHero) -> void:
	if kind == &"absorb":
		if hero.health.shield <= 0.0:
			hero.statuses.erase(&"shield")
		skills.effect.emit(&"shield_absorb" if hero.health.shield > 0.0 else &"shield_break",
			HeroSkill.for_class(&"paladin"), hero.hit_point.global_position, hero.hit_point.global_position, 0.0)


func add_enemy(config: EnemyConfig, position: Vector2, stats: EnemyStats = null) -> CombatEnemy:
	var enemy: CombatEnemy = ENEMY_SCENE.instantiate()
	enemy.configure(config, _next_spawn_id, stats)
	return _register_enemy(enemy, config, position)


func _register_enemy(enemy: CombatEnemy, config: EnemyConfig, position: Vector2) -> CombatEnemy:
	enemy.boss = config == boss_config
	enemy.spawn_level = progress.level
	enemy.position = enemies_layer.to_local(position)
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	enemies_layer.add_child(enemy)
	_enemies.append(enemy)
	_next_spawn_id += 1
	unit_added.emit(enemy)
	return enemy


func remove_hero(hero: CombatHero) -> void:
	hero.sprite.hide()
	hero.health.current = 0.0
	hero._on_depleted()


func clear_enemies() -> void:
	for enemy: CombatEnemy in _enemies.duplicate():
		enemy.health.current = 0.0
		_enemies.erase(enemy)
		enemy._on_depleted()


func _advance_spawns(delta: float) -> void:
	if progress.level == 3:
		if progress.boss_spawn_id == 0:
			var boss: CombatEnemy = _spawn_enemy(boss_config)
			if boss != null:
				progress.boss_spawn_id = boss.spawn_id
		return
	var interval: float = level_two_interval if progress.level == 2 else spawn_interval
	_spawn_delay = minf(_spawn_delay, interval) - delta
	if _spawn_delay > 0.000001:
		return
	_spawn_delay += interval
	if enemy_configs.is_empty():
		return

	var config: EnemyConfig = enemy_configs[_rng.randi_range(0, enemy_configs.size() - 1)]
	var stats: EnemyStats = level_two_stats if progress.level == 2 else null
	_spawn_enemy(config, stats)


func _spawn_enemy(config: EnemyConfig, stats: EnemyStats = null) -> CombatEnemy:
	var enemy: CombatEnemy = ENEMY_SCENE.instantiate()
	enemy.configure(config, _next_spawn_id, stats)
	var sprite_rect: Rect2 = enemy.get_sprite_rect()
	var zones := arena.get_enemy_spawn_zones(sprite_rect)
	if not zones.is_empty():
		for attempt: int in range(SPAWN_ATTEMPTS):
			var side := _rng.randi_range(0, zones.size() - 1)
			var zone: Rect2 = zones[side]
			if not zone.has_area():
				continue
			var anchor: Vector2 = Vector2(
				_rng.randf_range(zone.position.x, zone.end.x),
				_rng.randf_range(zone.position.y, zone.end.y)
			)
			var candidate: Rect2 = Rect2(anchor + sprite_rect.position, sprite_rect.size)
			if _is_spawn_clear(candidate, true):
				var normal := arena.SPAWN_DIRECTIONS[side]
				var footprint := arena.tower.get_footprint()
				var destination := anchor.clamp(footprint.position, footprint.end)
				var boundary := arena.combat_bounds.get_support(normal)
				var fraction := (boundary - anchor).dot(normal) / (destination - anchor).dot(normal)
				var entry := anchor.lerp(destination, fraction)
				enemy.plan_approach(anchor, entry)
				_register_enemy(enemy, config, anchor)
				visuals.add_spawn_portal(enemy)
				return enemy
	enemy.free()
	return null


func _is_spawn_clear(candidate: Rect2, include_approaching: bool = false) -> bool:
	for enemy: CombatEnemy in _enemies:
		if not include_approaching and not enemy.is_targetable():
			continue
		var other: Rect2 = enemy.get_sprite_rect()
		other.position += enemy.global_position
		if candidate.intersects(other):
			return false
	return true


func _on_enemy_died(enemy: CombatEnemy) -> void:
	if not _enemies.has(enemy):
		return
	_enemies.erase(enemy)
	if running and not enemy.boss:
		death_effects.play_enemy(enemy.sprite, enemy.get_node_or_null(^"Shadow") as Node2D)
	visuals.queue_redraw()
	if (not lab_mode or lab_survival) and progress.record_kill(enemy.spawn_id):
		crystals.drop_at(enemy.global_position, enemy.spawn_level, enemy.spawn_id)
		if progress.boss_defeated:
			_resolve_victory.call_deferred()
		enemy_defeated.emit(enemy.spawn_id)


func _resolve_victory() -> void:
	progress.resolve(is_instance_valid(arena.tower) and arena.tower.health.is_alive())


func _on_hero_died(hero: CombatHero) -> void:
	_heroes.erase(hero)
	if running:
		var animation := hero.loadout.hero_class.animation
		death_effects.play_hero(hero.sprite, hero.get_node_or_null(^"Shadow") as Node2D,
			animation.faint_hold if animation else 0.0)
	if visuals.selected == hero:
		visuals.selected = null
	visuals.queue_redraw()
	if hero.summoner_id == 0:
		_hero_deaths += 1
		for ally: CombatHero in _heroes.duplicate():
			if ally.summoner_id == hero.spawn_id:
				remove_hero(ally)
	hero_defeated.emit(hero.spawn_id)


func _on_tower_destroyed() -> void:
	progress.resolve(false)


func _on_run_finished(outcome: RunProgress.Outcome) -> void:
	running = false
	set_physics_process(false)
	death_effects.clear()
	visuals.clear_spawn_portals()
	arena.tower.health.damage_enabled = false
	for hero: CombatHero in _heroes:
		hero.health.damage_enabled = false
	for enemy: CombatEnemy in _enemies:
		enemy.health.damage_enabled = false
	for child: Node in projectiles_layer.get_children():
		var projectile: CombatProjectile = child as CombatProjectile
		projectile.cancel()
	crystals.settle()
	var result: RunResult = RunResult.new()
	result.outcome = outcome
	result.elapsed_seconds = elapsed_seconds
	result.enemy_kills = progress.enemy_kills
	result.crystals = progress.collected_crystals
	result.mastery_points = progress.mastery_points
	result.level = progress.level
	result.hero_deaths = _hero_deaths
	for hero: CombatHero in _heroes:
		if hero.summoner_id == 0:
			result.hero_survivors += 1
	result.boss_defeated = progress.boss_defeated
	result.tower_hp = int(arena.tower.health.current)
	run_finished.emit(result)
	if outcome == RunProgress.Outcome.DEFEAT:
		defeated.emit()
