class_name ArenaCombat
extends Node

signal enemy_defeated(spawn_id: int)
signal enemy_died(spawn_id: int, species_id: StringName, kind: EnemySpecies.Kind, context: Context)
signal hero_defeated(spawn_id: int)
signal unit_added(unit: CombatUnit)
signal defeated
signal run_finished(result: RunResult)

enum Drop { READY, INACTIVE, UNAVAILABLE, COOLDOWN, BOUNDS, OCCUPIED }
enum Context { INACTIVE, RUN, HERO_LAB, DIAGNOSTIC }

const HERO_SCENE: PackedScene = preload("res://scenes/hero.tscn")
const LightweightGroup := preload("res://scripts/combat/lightweight_enemy_group.gd")
const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const SPAWN_ATTEMPTS: int = 12
const REPOSITION_INTERVAL: float = 5.0

@export var level_two_stats: EnemyStats
@export var boss_config: EnemyConfig
@export var boss_scene: PackedScene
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
var journey: CombatJourney
var soul_choices: SoulChoices
const WorldEvents := preload("res://scripts/combat/world_event_director.gd")
var enable_world_events := false
var world_events: WorldEvents
var _lab_event_enemies: Dictionary[int, bool] = {}
var run_passives: SoulChoices
var _pending_sanctuary_heals := 0
var capture_isolated_bestiary := false
signal phoenix_saved(hero: CombatHero)
var hero_progression: HeroProgression
var lab_mode: bool
var lab_survival: bool
var _session_context := Context.INACTIVE
var spawn_enabled := true
var enemy_ai := true
var hero_ai := true
var basic_enabled := true
var skill_enabled := true
var skill_cdr_by_class: Dictionary[StringName, float] = {}
var tower_attack := true
var lightweight_enemies: LightweightGroup
var lightweight_respawn: bool
var lightweight_waves := true
var _enemy_targets: Array[CombatTarget] = []
var _lightweight_allies: Dictionary[CombatHero, LightweightEnemyTarget] = {}
var _next_hero_id := 1

var running: bool
var elapsed_seconds: float
var reposition_remaining: float
var reposition_interval: float = REPOSITION_INTERVAL
var _bosses: Array[CombatBoss] = []
var _heroes: Array[CombatHero] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawn_delay: float
var _next_spawn_id: int = 1
var _hero_deaths: int


func session_context() -> Context:
	return _session_context if running and is_inside_tree() else Context.INACTIVE


func allows_profile_progress() -> bool:
	return session_context() == Context.RUN


func start(context: Context = Context.DIAGNOSTIC) -> void:
	assert(journey == null or context == Context.DIAGNOSTIC)
	assert(soul_choices == null or journey != null)
	_session_context = context
	if lightweight_enemies == null:
		_setup_wave_enemies()
	_rng.seed = spawn_seed
	if journey != null and journey.use_lesser_bosses:
		journey.seed_boss_selection(spawn_seed)
	_spawn_delay = spawn_interval
	arena.tower.destroyed.connect(_on_tower_destroyed, CONNECT_ONE_SHOT)
	progress.finished.connect(_on_run_finished, CONNECT_ONE_SHOT)
	crystals.start(spawn_seed, arena.tower.crystal_collect_point, soul_choices != null)
	if soul_choices != null:
		crystals.absorbed.connect(soul_choices.absorb)
		apply_run_passives(soul_choices)
	elif lightweight_waves and journey == null:
		crystals.absorbed.connect(progress.collect_crystal)
	visuals = SkillVisuals.new()
	death_effects.manual_hero_clock = lab_mode
	visuals.combat = self
	arena.add_child(visuals)
	skills.effect.connect(visuals.add_effect)
	skills.aimed_area.connect(visuals.add_aimed_area)
	if run_passives != null:
		reposition_interval = run_passives.relics.reposition_interval(reposition_interval)
	_spawn_initial_team()
	lightweight_enemies.replenish()
	running = true
	if (enable_world_events and journey != null and soul_choices != null) or context == Context.HERO_LAB:
		world_events = WorldEvents.new()
		world_events.configure(self, spawn_seed)
		arena.add_child(world_events)
		world_events.attach_hud()
		if context == Context.HERO_LAB:
			lightweight_enemies.ranged_attack.connect(_fire_lab_event_projectile)


func configure_population(points: PackedVector2Array, population: int, common_collisions: bool) -> void:
	lightweight_waves = false
	_setup_enemies(points, population, common_collisions)


func _setup_enemies(points: PackedVector2Array, population: int, common_collisions: bool) -> void:
	lightweight_enemies = LightweightGroup.new()
	enemies_layer.add_child(lightweight_enemies)
	lightweight_enemies.crystals = crystals
	lightweight_enemies.death_effects = death_effects
	lightweight_enemies.common_collisions = common_collisions
	lightweight_enemies.prepare_population(points, population)
	lightweight_enemies.enemy_added.connect(_register_common)
	lightweight_enemies.enemy_removed.connect(_unregister_common)
	lightweight_enemies.enemy_defeated.connect(_on_lightweight_enemy_died)
	if journey != null:
		lightweight_enemies.ranged_attack.connect(_fire_journey_enemy_projectile)
	var tower := arena.tower
	var target := LightweightEnemyTarget.new(tower.global_position, 0.0, ceili(tower.health.maximum), false)
	target.receiver = tower.health
	lightweight_enemies.set_tower(tower.get_footprint(), target)


func _setup_wave_enemies() -> void:
	_setup_enemies(PackedVector2Array(), 0, true)
	lightweight_enemies.congestion_aware = true
	# O drop da run é autorizado pelo mesmo registro de baixas que contabiliza o boss.
	lightweight_enemies.crystals = null


func enemy_targets() -> Array[CombatTarget]:
	return _enemy_targets


func add_event_target(target: CombatTarget) -> void:
	target.spawn_id = _next_spawn_id
	_next_spawn_id += 1
	_enemy_targets.append(target)


func remove_event_target(target: CombatTarget) -> void:
	_enemy_targets.erase(target)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not running or progress.boss_defeated:
		return
	if journey != null:
		if not journey.active():
			return
		if journey.state == CombatJourney.State.BOSS and journey.boss_fallen:
			_apply_sanctuary_heals()
			_advance_journey(0.0)
			return
		if soul_choices != null and soul_choices.offer_if_ready(self):
			return
	elapsed_seconds += delta
	crystals.advance(delta)
	reposition_remaining = maxf(0.0, reposition_remaining - delta)
	visuals.advance(delta)
	death_effects.advance_heroes(delta)
	var tower: CombatTower = arena.tower
	if run_passives != null:
		run_passives.advance_regeneration(tower.health, delta)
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

	death_effects.advance_enemies(delta)
	for hero: CombatHero in _lightweight_allies:
		_lightweight_allies[hero].position = hero.global_position
	lightweight_enemies.advance(delta, enemy_ai)
	if not running or progress.boss_defeated:
		return
	if not _bosses.is_empty():
		for boss: CombatBoss in _bosses.duplicate():
			skills.advance_boss_grasp(boss, delta)
			if enemy_ai and boss.health.is_alive():
				boss.advance(delta, tower, footprint, _heroes)
			if not running or progress.boss_defeated:
				return

	if not skills.persistent_areas.active.is_empty():
		skills.advance_damage_areas(enemy_targets(), delta, _heroes)

	for child: Node in projectiles_layer.get_children():
		var projectile: CombatProjectile = child as CombatProjectile
		projectile.advance(delta)
		if not running or progress.boss_defeated:
			return

	for hero: CombatHero in _heroes.duplicate():
		if hero.is_targetable():
			if hero_ai:
				hero.advance(delta, enemy_targets(), tower.global_position, footprint,
					arena.world_bounds, max_distance_from_tower)
			else:
				hero.advance_movement_recovery(delta)
				if hero.hit_remaining > 0.0 or hero.twin_hits > 0 or hero.skill_apply_remaining > 0.0:
					hero.advance_action_clock(delta)
				hero.animation_player.advance_locomotion(0.0, hero.movement_speed(), hero.hit_remaining > 0.0)
		if not running or progress.boss_defeated:
			return

	var target: CombatTarget = null
	if tower_attack:
		var candidates := enemy_targets()
		if world_events != null and is_instance_valid(world_events.objective_target()):
			candidates = candidates.duplicate()
			candidates.erase(world_events.objective_target())
		target = tower.aim_shot(delta, candidates)
	if target != null:
		_fire_projectile(tower, tower.arrow_origin.global_position, target,
			tower.arrow_speed, tower.effective_attack_damage())

	if world_events != null:
		world_events.advance(delta)
		if journey == null and run_passives != null:
			run_passives.advance_pending_recruits(self, delta)
	_apply_sanctuary_heals()
	if journey != null:
		_advance_journey(delta)
		if world_events != null:
			world_events.schedule_natural()
		if soul_choices != null:
			soul_choices.advance_pending_recruits(self, delta)
			soul_choices.offer_if_ready(self)
	elif spawn_enabled:
		_advance_spawns(delta)
	elif lightweight_respawn:
		lightweight_enemies.replenish()


func pick_hero(point: Vector2) -> CombatHero:
	if journey != null and not journey.active():
		return null
	var selected: CombatHero = null
	if not running or progress.boss_defeated:
		return selected
	for hero: CombatHero in _heroes:
		if hero.get_sprite_rect().has_point(point - hero.global_position):
			if selected == null or hero.global_position.y >= selected.global_position.y:
				selected = hero
	return selected


func check_drop(hero: CombatHero, destination: Vector2) -> Drop:
	if not running or progress.boss_defeated or (journey != null and not journey.active()):
		return Drop.INACTIVE
	if not is_instance_valid(hero) or not _heroes.has(hero) or not hero.health.is_alive():
		return Drop.UNAVAILABLE
	if reposition_remaining > 0.000001:
		return Drop.COOLDOWN

	return _check_hero_position(hero, destination)


func _check_hero_position(hero: CombatHero, destination: Vector2) -> Drop:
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


func living_heroes() -> Array[CombatHero]:
	var living: Array[CombatHero] = []
	for hero in _heroes:
		if hero.summoner_id == 0 and hero.is_targetable():
			living.append(hero)
	return living


func enable_hero_progression(known: Array[StringName] = []) -> void:
	if hero_progression != null:
		return
	hero_progression = HeroProgression.new(known)
	enemy_died.connect(_award_collective_xp)
	for hero in living_heroes():
		hero_progression.track(hero)


func apply_run_passives(passives: SoulChoices) -> void:
	run_passives = passives
	arena.tower.apply_run_passives(passives)
	for hero in living_heroes():
		hero.apply_run_passives(passives)


func _award_collective_xp(_id: int, _species: StringName, kind: EnemySpecies.Kind, context: Context) -> void:
	if context in [Context.DIAGNOSTIC, Context.HERO_LAB]:
		hero_progression.award(living_heroes(), kind, _collective_xp_multiplier())


func grant_event_xp(base_xp: float) -> void:
	if hero_progression != null and session_context() in [Context.DIAGNOSTIC, Context.HERO_LAB]:
		hero_progression.award_base(living_heroes(), base_xp * _collective_xp_multiplier())


func _collective_xp_multiplier() -> float:
	return 1.0 + run_passives.amount(SoulChoices.Card.SOUL_GROWTH) if run_passives != null else 1.0


func find_recruit_position(setup: HeroLoadout) -> Vector2:
	var probe: CombatHero = HERO_SCENE.instantiate()
	probe.loadout = setup
	var points := arena.get_hero_spawn_points()
	var bounds := arena.combat_bounds
	# Procura também fora dos marcadores iniciais; a geometria continua sendo a do combate.
	for y in range(32, int(bounds.size.y), 48):
		for x in range(32, int(bounds.size.x), 48):
			points.append(bounds.position + Vector2(x, y))
	var found := Vector2.INF
	for point in points:
		if _check_hero_position(probe, point) == Drop.READY:
			found = point
			break
	probe.free()
	return found


func try_reposition(hero: CombatHero, destination: Vector2) -> Drop:
	var result: Drop = check_drop(hero, destination)
	if result == Drop.READY:
		hero.relocate(destination)
		reposition_remaining = reposition_interval
	return result


func _fire_projectile(source: Node2D, origin: Vector2, target: CombatTarget,
		speed: float, damage: float, magic: bool = false, impact: Callable = Callable(),
		fixed_point := Vector2.INF) -> CombatProjectile:
	var projectile: CombatProjectile = CombatProjectile.new()
	projectile.source = source
	projectile.launch_origin = origin
	projectile.impact = impact
	projectile.effects_visible = visuals.enabled(&"vfx")
	projectile.target = target
	projectile.speed = speed
	projectile.damage = damage
	projectile.magic = magic
	projectile.fixed = fixed_point != Vector2.INF
	projectile.position = projectiles_layer.to_local(origin)
	projectiles_layer.add_child(projectile)
	var destination := fixed_point if projectile.fixed else target.impact_position()
	projectile.destination = destination
	if not origin.is_equal_approx(destination):
		projectile.look_at(destination)
	return projectile


func _spawn_initial_team() -> void:
	var points: PackedVector2Array = arena.get_hero_spawn_points()
	var placement_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	placement_rng.seed = spawn_seed
	for setup: HeroLoadout in starting_team:
		if points.is_empty() and not lab_survival and lightweight_waves:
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


func add_hero(setup: HeroLoadout, position: Vector2, owner_id: int = 0,
		require_clear := false) -> CombatHero:
	if setup == null or setup.resolved_profile() == null or setup.max_hp <= 0.0:
		push_warning("Spawn de herói rejeitado por ficha inválida.")
		return null
	var cdr: float = setup.mastery_cdr + skill_cdr_by_class.get(setup.hero_class.id, 0.0)
	if not is_finite(cdr):
		push_warning("Spawn de herói rejeitado por Skill CDR inválido.")
		return null
	var hero: CombatHero = HERO_SCENE.instantiate()
	hero.configure(setup, _next_hero_id)
	if require_clear and _check_hero_position(hero, position) != Drop.READY:
		hero.free()
		return null
	_next_hero_id += 1
	hero.set_skill_cdr(cdr)
	hero.skill_arena = self
	hero.summoner_id = owner_id
	hero.position = heroes_layer.to_local(position)
	hero.died.connect(_on_hero_died, CONNECT_ONE_SHOT)
	heroes_layer.add_child(hero)
	_heroes.append(hero)
	if run_passives != null and owner_id == 0:
		hero.apply_run_passives(run_passives)
		if hero.health.intercept_fatal_damage.is_valid():
			hero.health.fatal_damage_intercepted.connect(phoenix_saved.emit.bind(hero))
		arena.tower.update_recruited_presence(run_passives, true)
	if hero_progression != null and owner_id == 0:
		hero_progression.track(hero)
	var target := LightweightEnemyTarget.new(hero.global_position, hero._body_radius(), ceili(hero.health.maximum), false)
	target.receiver = hero.health
	_lightweight_allies[hero] = target
	lightweight_enemies.register_target(target)
	hero.health.resolved.connect(_on_hero_health_resolved.bind(hero))
	unit_added.emit(hero)
	return hero


func _on_hero_health_resolved(kind: StringName, _amount: float, _source: int, hero: CombatHero) -> void:
	if kind == &"absorb":
		if hero.health.shield <= 0.0:
			hero.remove_status(&"shield")
		skills.effect.emit(&"shield_absorb" if hero.health.shield > 0.0 else &"shield_break",
			HeroSkill.for_class(&"paladin"), hero.hit_point.global_position, hero.hit_point.global_position, 0.0)


func add_boss(position: Vector2, lesser: LesserBossSpec = null) -> CombatBoss:
	var boss: CombatBoss = boss_scene.instantiate()
	boss.configure(boss_config, _next_spawn_id, lesser)
	return _register_boss(boss, position)


func _register_boss(boss: CombatBoss, position: Vector2) -> CombatBoss:
	boss.spawn_level = boss.special.spec.level if boss.special != null else progress.level
	boss.special_bounds = arena.combat_bounds
	boss.special_combat = self
	boss.position = enemies_layer.to_local(position)
	boss.died.connect(_on_boss_died, CONNECT_ONE_SHOT)
	enemies_layer.add_child(boss)
	_bosses.append(boss)
	_enemy_targets.append(boss)
	_next_spawn_id += 1
	unit_added.emit(boss)
	return boss


func _register_common(enemy: LightweightEnemy) -> void:
	_enemy_targets.append(enemy)
	_next_spawn_id = enemy.spawn_id + 1


func _unregister_common(enemy: LightweightEnemy) -> void:
	_lab_event_enemies.erase(enemy.spawn_id)
	if not _enemy_targets.is_empty() and _enemy_targets.back() == enemy:
		_enemy_targets.pop_back()
	else:
		_enemy_targets.erase(enemy)


func remove_hero(hero: CombatHero) -> void:
	hero.sprite.hide()
	hero.health.current = 0.0
	hero._on_depleted()


func clear_enemies() -> void:
	if world_events != null:
		world_events.cancel()
	lightweight_enemies.clear_enemies()
	visuals.clear_spawn_portals()
	for boss: CombatBoss in _bosses.duplicate():
		_bosses.erase(boss)
		_enemy_targets.erase(boss)
		boss.health.current = 0.0
		boss._on_depleted()


func _advance_spawns(delta: float) -> void:
	if progress.level == 3:
		if progress.boss_spawn_id == 0:
			var boss: CombatBoss = _spawn_boss()
			if boss != null:
				progress.boss_spawn_id = boss.spawn_id
		return
	var interval: float = level_two_interval if progress.level == 2 else spawn_interval
	_spawn_delay = minf(_spawn_delay, interval) - delta
	if _spawn_delay > 0.000001:
		return
	_spawn_delay += interval
	_spawn_lightweight_enemy()


func _advance_journey(delta: float) -> void:
	var was_reward := journey.state == CombatJourney.State.REWARD
	journey.advance(delta, _emit_journey_group, _spawn_journey_boss)
	if not was_reward and journey.state == CombatJourney.State.REWARD and soul_choices != null:
		soul_choices.stage_relic_reward(journey, _session_context)
	if journey.state == CombatJourney.State.ENDED:
		running = false
		set_physics_process(false)
		if soul_choices != null:
			_settle_ashes()


func _settle_ashes() -> void:
	soul_choices.finish(journey, crystals)


func _emit_journey_group(config: JourneyDepth, horde_elapsed: float) -> void:
	config.emit_group(horde_elapsed, lightweight_enemies.count(), _rng, _spawn_journey_common)


func _spawn_journey_common(species: EnemySpecies, sides: PackedInt32Array) -> bool:
	if species.runtime != EnemySpecies.Runtime.LIGHTWEIGHT_E11 or species.catalog_stats == null or sides.is_empty():
		return false
	var route := _spawn_route(LightweightEnemy.SPAWN_SPRITE_RECT, sides)
	if route.is_empty():
		return false
	var enemy := lightweight_enemies.spawn_approaching(species, route[0], route[1],
		species.catalog_level, species.catalog_stats, _next_spawn_id)
	if enemy == null:
		return false
	visuals.add_spawn_portal(enemy.visual_sprite())
	return true


func _fire_journey_enemy_projectile(enemy: LightweightEnemy, target: LightweightEnemyTarget) -> void:
	if not is_instance_valid(target.receiver):
		return
	var defender := target.receiver.get_parent()
	var hit := _resolve_journey_projectile.bind(target, enemy.stats.attack_damage, -enemy.spawn_id)
	var speed := journey.ranged_projectile_speed if journey != null else 180.0
	if defender is CombatTower:
		var footprint := (defender as CombatTower).get_footprint()
		var point := enemy.global_position.clamp(footprint.position, footprint.end)
		_fire_projectile(enemy, enemy.impact_position(), null, speed,
			enemy.stats.attack_damage, false, hit, point)
	elif defender is CombatTarget:
		_fire_projectile(enemy, enemy.impact_position(), defender as CombatTarget, speed,
			enemy.stats.attack_damage, false, hit)


func _fire_lab_event_projectile(enemy: LightweightEnemy, target: LightweightEnemyTarget) -> void:
	if _lab_event_enemies.has(enemy.spawn_id):
		_fire_journey_enemy_projectile(enemy, target)


func _resolve_journey_projectile(_unit: CombatTarget, _point: Vector2,
		target: LightweightEnemyTarget, damage: float, source_id: int) -> void:
	lightweight_enemies.resolve_projectile_hit(target, damage, source_id)


func _spawn_journey_boss() -> int:
	var lesser := LesserBossSpec.make(journey.lesser_index, boss_config) if journey.lesser_index >= 0 else null
	if journey.greater_index >= 0:
		lesser = GreaterBossSpec.make(journey.greater_index, boss_config)
	elif journey.supreme_index >= 0:
		lesser = SupremeBossSpec.make(journey.supreme_index, boss_config)
	var boss := _spawn_boss(lesser)
	return boss.spawn_id if boss != null else 0


func plan_boss_reinforcements(boss: CombatBoss, inner: float, outer: float, limit: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for radius in [inner, (inner + outer) * 0.5, outer]:
		for index in 12:
			var point := boss.global_position + Vector2.from_angle(index * TAU / 12.0) * float(radius)
			if _reinforcement_position_is_clear(point) and not _near_reinforcement_marker(points, point):
				points.append(point)
				if points.size() == limit:
					return points
	return points


func _near_reinforcement_marker(points: PackedVector2Array, point: Vector2) -> bool:
	for other in points:
		if other.distance_squared_to(point) < 196.0:
			return true
	return false


func _reinforcement_position_is_clear(point: Vector2) -> bool:
	var field := arena.combat_bounds.grow(-7.0)
	if not field.has_area() or not field.has_point(point) or not lightweight_enemies.is_spawn_clear(point):
		return false
	for enemy in lightweight_enemies.live_targets():
		if enemy.global_position.distance_squared_to(point) < 196.0:
			return false
	return true


func reinforcement_position_clear(point: Vector2, hero_clearance: float) -> bool:
	if not _reinforcement_position_is_clear(point):
		return false
	for hero in _heroes:
		if hero.is_targetable() and point.distance_squared_to(hero.global_position) < hero_clearance ** 2:
			return false
	return true


func spawn_boss_reinforcements(points: PackedVector2Array, ids: Array[StringName], hero_clearance := 0.0) -> int:
	var count := 0
	for index in mini(points.size(), ids.size()):
		for species in LesserBossSpec.CATALOG.lightweight_pool:
			if species.id == ids[index]:
				count += int(spawn_reinforcement(points[index], species, hero_clearance) != null)
				break
	return count


func spawn_reinforcement(point: Vector2, species: EnemySpecies, hero_clearance: float) -> LightweightEnemy:
	var cap := journey.current_depth().common_capacity if journey != null else JourneyDepth.new().common_capacity
	if not running or lightweight_enemies.count() >= cap or not reinforcement_position_clear(point, hero_clearance):
		return null
	var enemy := lightweight_enemies.spawn(species, lightweight_enemies.to_local(point),
		species.catalog_level, species.catalog_stats, _next_spawn_id)
	if enemy != null and session_context() == Context.HERO_LAB and hero_clearance > 0.0:
		_lab_event_enemies[enemy.spawn_id] = true
	return enemy


func _spawn_lightweight_enemy() -> void:
	var sheets := lightweight_enemies.sheet_count()
	if sheets == 0:
		return
	var sheet := _rng.randi_range(0, sheets - 1)
	var route := _spawn_route(LightweightEnemy.SPAWN_SPRITE_RECT)
	if route.is_empty():
		return
	var level := progress.level
	var stats := level_two_stats if level == 2 else null
	var enemy := lightweight_enemies.spawn_wave(sheet, route[0], route[1], level, stats, _next_spawn_id)
	if enemy == null:
		return
	visuals.add_spawn_portal(enemy.visual_sprite())


func _spawn_boss(lesser: LesserBossSpec = null) -> CombatBoss:
	var enemy: CombatBoss = boss_scene.instantiate()
	enemy.configure(boss_config, _next_spawn_id, lesser)
	var route := _spawn_route(enemy.get_sprite_rect())
	if not route.is_empty():
		enemy.plan_approach(route[0], route[1])
		_register_boss(enemy, route[0])
		visuals.add_spawn_portal(enemy.sprite)
		return enemy
	enemy.free()
	return null


func _spawn_route(sprite_rect: Rect2, sides := PackedInt32Array()) -> PackedVector2Array:
	var zones := arena.get_enemy_spawn_zones(sprite_rect)
	if not zones.is_empty():
		for attempt: int in range(SPAWN_ATTEMPTS):
			var side := _rng.randi_range(0, zones.size() - 1) if sides.is_empty() \
				else sides[_rng.randi_range(0, sides.size() - 1)]
			if side < 0 or side >= zones.size():
				continue
			var zone: Rect2 = zones[side]
			if not zone.has_area():
				continue
			var anchor: Vector2 = Vector2(
				_rng.randf_range(zone.position.x, zone.end.x),
				_rng.randf_range(zone.position.y, zone.end.y)
			)
			var normal := arena.SPAWN_DIRECTIONS[side]
			var footprint := arena.tower.get_footprint()
			var destination := anchor.clamp(footprint.position, footprint.end)
			var boundary := arena.combat_bounds.get_support(normal)
			var fraction := (boundary - anchor).dot(normal) / (destination - anchor).dot(normal)
			var entry := anchor.lerp(destination, fraction)
			var origin := arena.extend_spawn_route(anchor, entry, normal)
			var candidate := Rect2(origin + sprite_rect.position, sprite_rect.size)
			if _is_spawn_clear(candidate, true):
				return PackedVector2Array([origin, entry])
	return PackedVector2Array()


func _is_spawn_clear(candidate: Rect2, include_approaching: bool = false) -> bool:
	for enemy: CombatTarget in _enemy_targets:
		if not include_approaching and not enemy.is_targetable():
			continue
		var occupied := enemy.get_sprite_rect()
		occupied.position += enemy.global_position
		if candidate.intersects(occupied):
			return false
	return true


func _on_boss_died(boss: CombatBoss) -> void:
	if not _bosses.has(boss):
		return
	_bosses.erase(boss)
	_enemy_targets.erase(boss)
	if journey != null and boss.spawn_id == journey.boss_id:
		journey.boss_fallen = true
	_record_enemy_defeat(boss, boss.species, boss.spawn_level,
		journey == null and (not lab_mode or lab_survival))
	if running and run_passives != null and run_passives.relics.amount(&"sanctuary_stone", "heal_max_hp_fraction") > 0.0:
		_pending_sanctuary_heals += 1
	if running and soul_choices != null and journey.has_boss_chest() and boss.spawn_id == journey.boss_id:
		soul_choices.stage_boss_chest(boss.spawn_id, journey.depth_index)


func _apply_sanctuary_heals() -> void:
	if _pending_sanctuary_heals == 0:
		return
	var health: CombatHealth = arena.tower.health
	var fraction := run_passives.relics.amount(&"sanctuary_stone", "heal_max_hp_fraction")
	var count := _pending_sanctuary_heals
	_pending_sanctuary_heals = 0
	if running:
		health.heal(count * fraction * health.maximum)


func _on_lightweight_enemy_died(enemy: LightweightEnemy) -> void:
	_record_enemy_defeat(enemy, enemy.species, enemy.spawn_level,
		journey == null and lightweight_waves and (not lab_mode or lab_survival))


func _record_enemy_defeat(enemy: CombatTarget, species: EnemySpecies, level: int, counts_for_run: bool) -> void:
	var context := session_context()
	if context == Context.INACTIVE:
		return
	var isolated_run := capture_isolated_bestiary and context == Context.DIAGNOSTIC and journey != null
	var eligible_species := species.id if (context == Context.RUN or isolated_run) and species.bestiary_eligible else &""
	if not progress.record_kill(enemy.spawn_id, eligible_species, counts_for_run):
		return
	if soul_choices != null and species.kind == EnemySpecies.Kind.COMMON:
		crystals.drop_at(enemy.global_position, level, enemy.spawn_id)
	if counts_for_run:
		crystals.drop_at(enemy.global_position, level, enemy.spawn_id)
		if progress.boss_defeated:
			_resolve_victory.call_deferred()
		enemy_defeated.emit(enemy.spawn_id)
	enemy_died.emit(enemy.spawn_id, species.id, species.kind, context)


func _resolve_victory() -> void:
	progress.resolve(is_instance_valid(arena.tower) and arena.tower.health.is_alive())


func _on_hero_died(hero: CombatHero) -> void:
	if _lightweight_allies.has(hero):
		lightweight_enemies.unregister_target(_lightweight_allies[hero])
		_lightweight_allies.erase(hero)
	_heroes.erase(hero)
	if running:
		var animation := hero.loadout.hero_class.animation
		death_effects.play_hero(hero.sprite, hero.get_node_or_null(^"Shadow") as Node2D,
			animation.faint_hold if animation else 0.0)
	if visuals.selected == hero:
		visuals.selected = null
	if hero.summoner_id == 0:
		_hero_deaths += 1
		if run_passives != null and run_passives.relics.amount(&"last_bastion", "frequency") > 0.0:
			arena.tower.update_recruited_presence(run_passives, not living_heroes().is_empty())
		for ally: CombatHero in _heroes.duplicate():
			if ally.summoner_id == hero.spawn_id:
				remove_hero(ally)
	hero_defeated.emit(hero.spawn_id)


func _on_tower_destroyed() -> void:
	if journey != null:
		journey.defeat()
	progress.resolve(false)


func _on_run_finished(outcome: RunProgress.Outcome) -> void:
	running = false
	_pending_sanctuary_heals = 0
	if world_events != null:
		world_events.cancel()
	if run_passives != null and soul_choices == null:
		run_passives.reset_passives()
	if not skills.persistent_areas.active.is_empty():
		skills.persistent_areas.active.clear()
		visuals.queue_redraw()
	lightweight_enemies.running = false
	set_physics_process(false)
	death_effects.clear()
	visuals.clear_spawn_portals()
	arena.tower.health.damage_enabled = false
	for hero: CombatHero in _heroes:
		hero.health.damage_enabled = false
	for enemy: CombatBoss in _bosses:
		enemy.health.damage_enabled = false
		if enemy.special != null:
			enemy.special.cancel()
	for child: Node in projectiles_layer.get_children():
		var projectile: CombatProjectile = child as CombatProjectile
		projectile.cancel()
	if soul_choices != null:
		_settle_ashes()
	else:
		crystals.settle()
	var result: RunResult = RunResult.new()
	result.outcome = outcome
	result.context = _session_context
	result.elapsed_seconds = elapsed_seconds
	result.enemy_kills = progress.enemy_kills
	result.species_kills = progress.species_kill_snapshot()
	result.crystals = progress.collected_crystals
	result.mastery_points = progress.mastery_points
	result.level = progress.level
	result.hero_deaths = _hero_deaths
	for hero: CombatHero in _heroes:
		if hero.summoner_id == 0:
			result.hero_survivors += 1
	result.boss_defeated = progress.boss_defeated
	result.tower_hp = int(arena.tower.health.current)
	if hero_progression != null:
		result.awakenings = hero_progression.awakenings.duplicate()
	run_finished.emit(result)
	if outcome == RunProgress.Outcome.DEFEAT:
		defeated.emit()
