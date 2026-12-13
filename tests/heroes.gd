extends SceneTree

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const CATALOG := preload("res://data/enemies/species_catalog.tres")

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const EXPECTED_STATS: Array[Vector2i] = [Vector2i(5, 2), Vector2i(4, 3), Vector2i(4, 2)]
const CLASSES: Array[StringName] = [&"knight", &"mage", &"archer"]
const STEP: float = 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = ARENA.instantiate()
	root.add_child(arena)
	arena.combat.set_physics_process(false)
	if not _test_spawn(arena):
		return
	var knight: CombatHero = arena.combat.heroes_layer.get_child(0)
	if not await _test_knight(arena, knight):
		return
	if not _test_patrol_cadence(arena) or not _test_field(arena, knight) or not _test_ranged_and_death(arena):
		return
	if not _test_dense_field(arena, knight):
		return
	print("GODOT_HEROES_OK")
	quit()


func _test_spawn(arena: AshenArena) -> bool:
	var combat := arena.combat
	if combat.heroes_layer.get_child_count() != 3 or combat.lightweight_enemies.count() != 0:
		return _fail("A arena deve colocar as três classes antes do primeiro inimigo.")

	var occupied: Array[Rect2] = []
	for index in CLASSES.size():
		var hero: CombatHero = combat.heroes_layer.get_child(index)
		var stats := Vector2i(hero.health.current, hero.loadout.attack_damage)
		if hero.loadout.hero_class.id != CLASSES[index] or stats != EXPECTED_STATS[index]:
			return _fail("A classe %s não recebeu HP/ATK esperados." % CLASSES[index])
		var actual := hero.get_sprite_rect()
		actual.position += hero.global_position
		if not arena.get_hero_spawn_points().has(hero.global_position) \
			or not arena.get_visible_world_rect().encloses(actual):
			return _fail("O herói precisa iniciar no marcador visível e válido.")
		for other in occupied:
			if actual.intersects(other):
				return _fail("Heróis apareceram sobrepostos.")
		occupied.append(actual)
	return true


func _test_knight(arena: AshenArena, knight: CombatHero) -> bool:
	var start := Vector2(380, 300)
	knight.relocate(start)
	var first := _spawn_target(arena, 10, start + Vector2(140, 0), 4)
	var distant := _spawn_target(arena, 11, start + Vector2(430, 0))
	var targets: Array[LightweightEnemy] = [distant]
	_advance_hero(arena, knight, 0.0, targets)
	if knight.state != CombatHero.State.PATROL:
		return _fail("O Knight deve patrulhar quando o inimigo está fora da detecção.")
	targets.append(first)
	var nearer := _spawn_target(arena, 12, start + Vector2(180, 60))
	targets.push_front(nearer)
	for frame: int in range(30):
		_advance_hero(arena, knight, STEP, targets)
	if knight.state != CombatHero.State.CHASE or knight.global_position.x <= start.x:
		return _fail("A detecção deve interromper a patrulha e iniciar a perseguição.")
	nearer.global_position = knight.global_position + Vector2(0, 20)
	var first_position := first.global_position
	first.global_position = knight.global_position + Vector2(430, 0)
	_advance_hero(arena, knight, STEP, targets)
	if knight.state != CombatHero.State.CHASE or nearer.current_hp() != 2:
		return _fail("Um alvo ainda alcançável deve manter o foco além do raio de detecção.")
	first.global_position = first_position
	nearer.global_position = start + Vector2(-40, 65)
	for frame: int in range(140):
		_advance_hero(arena, knight, STEP, targets)
		if first.current_hp() == 2:
			break
	if first.current_hp() != 2 or nearer.current_hp() != 2 or knight.state != CombatHero.State.ATTACK:
		return _fail("O Knight deve manter o alvo original mesmo que outro fique mais próximo.")
	if knight.global_position.distance_to(first.global_position) > knight.loadout.attack_reach + 0.001:
		return _fail("O Knight deve alcançar a distância de ataque antes de aplicar dano.")

	nearer.take_damage(nearer.current_hp())
	_advance_hero(arena, knight, 1.49, targets)
	if first.current_hp() != 2:
		return _fail("O Knight deve aguardar a recarga de 1,5 s.")
	_advance_hero(arena, knight, 0.01, targets)
	if first.is_targetable() or knight.state != CombatHero.State.RECOVERY or knight._target != null:
		return _fail("A baixa corpo a corpo deve liberar o foco e iniciar a recuperação.")
	var after_first := knight.global_position
	for frame: int in range(300):
		_advance_hero(arena, knight, STEP, targets)
		if not distant.is_targetable():
			break
	if distant.is_targetable() or knight.global_position.x <= after_first.x:
		return _fail("A busca a partir da posição atual deve encadear o segundo combate.")

	# Elimina referências já liberadas, além de cadáveres ainda pendentes de remoção.
	await process_frame
	_advance_hero(arena, knight, arena.combat.combat_movement_recovery, targets)
	return knight.state == CombatHero.State.PATROL or _fail("Sem alvo, a patrulha deve recomeçar.")


func _test_patrol_cadence(arena: AshenArena) -> bool:
	var tower := arena.tower.global_position
	var first: CombatHero = arena.combat.heroes_layer.get_child(0)
	var second: CombatHero = arena.combat.heroes_layer.get_child(1)
	first.relocate(tower + Vector2(-150, 0))
	second.relocate(tower + Vector2(0, 145))
	_advance_hero(arena, first, 0.0, [])
	_advance_hero(arena, second, 0.0, [])
	var interval := first._patrol_remaining
	if interval == second._patrol_remaining:
		return _fail("Dois heróis iniciados juntos devem receber intervalos distintos.")
	_advance_hero(arena, first, interval, [])
	if is_equal_approx(first._patrol_remaining, interval):
		return _fail("Um novo trecho deve sortear outro intervalo no mesmo herói.")
	return true


func _test_field(arena: AshenArena, knight: CombatHero) -> bool:
	var combat := arena.combat
	var tower := arena.tower.global_position
	var start := tower + Vector2(510, 0)
	knight.relocate(start)
	var pressure := _spawn_target(arena, 13, tower + Vector2(-70, 0))
	arena.tower.health.current = 1
	var threats: Array[LightweightEnemy] = [pressure]
	for frame: int in range(360):
		_advance_hero(arena, knight, STEP, threats)
	if knight.state != CombatHero.State.PATROL or not knight._patrol_returning \
		or knight.global_position.distance_to(tower) >= 400.0:
		return _fail("A patrulha distante deve trazer o herói de volta sem esperar um alvo.")
	arena.tower.health.current = arena.tower.health.maximum
	pressure.take_damage(pressure.current_hp())
	threats.clear()
	var crossed_limit := false
	for frame in 600:
		_advance_hero(arena, knight, STEP, threats)
		if knight.global_position.distance_to(tower) < CombatHero.PATROL_RADIUS:
			crossed_limit = true
			if not knight._patrol_returning:
				break
	var return_radius := CombatHero.PATROL_RADIUS * CombatHero.PATROL_RETURN_FRACTION
	if not crossed_limit or knight._patrol_returning or knight.global_position.distance_to(tower) > return_radius + 0.5:
		return _fail("O retorno deve prosseguir até a distância média antes de retomar a patrulha.")
	for frame in 60 * 20:
		_advance_hero(arena, knight, STEP, threats)
		if knight.global_position.distance_to(tower) > CombatHero.PATROL_RADIUS + 0.01:
			return _fail("O próximo trecho de patrulha deve permanecer dentro do raio.")

	combat.max_distance_from_tower = 240.0
	var destination := tower + Vector2(210, 0)
	if combat.try_reposition(knight, tower + Vector2(270, 0)) != ArenaCombat.Drop.BOUNDS:
		return _fail("O limite compartilhado deve valer para o comando manual.")
	var pursued := _spawn_target(arena, 14, destination + Vector2(60, 0), 4)
	threats = [pursued]
	knight.relocate(tower + Vector2(175, 0))
	_advance_hero(arena, knight, STEP, threats)
	if knight.state != CombatHero.State.CHASE or combat.try_reposition(knight, destination) != ArenaCombat.Drop.READY \
		or knight.global_position != destination or knight.state != CombatHero.State.REPOSITION:
		return _fail("O reposicionamento manual deve prevalecer sobre a perseguição.")
	for frame: int in range(90):
		_advance_hero(arena, knight, STEP, threats)
		if knight.global_position.distance_to(tower) > 240.001:
			return _fail("A perseguição deve respeitar o limite global.")
	if pursued.current_hp() != 2:
		return _fail("O herói deve atacar um inimigo além do limite se alcançá-lo de dentro.")
	pursued.global_position = tower + Vector2(320, 0)
	var available := _spawn_target(arena, 15, knight.global_position + Vector2(0, 25))
	threats.append(available)
	_advance_hero(arena, knight, knight.loadout.attack_interval, threats)
	if available.is_targetable() or not pursued.is_targetable():
		return _fail("Um alvo inalcançável deve liberar o foco para um inimigo válido.")
	pursued.take_damage(pursued.current_hp())
	combat.max_distance_from_tower = 700.0
	return true


func _spawn_target(arena: AshenArena, id: int, point: Vector2, hp: int = 2) -> LightweightEnemy:
	var enemy: LightweightEnemy = preload("res://scenes/lightweight_enemy.tscn").instantiate()
	var stats := EnemyStats.new()
	stats.max_hp = hp
	enemy.configure(CATALOG.lightweight_pool[0], id, stats, 1)
	enemy.position = point
	arena.add_child(enemy)
	return enemy


func _test_dense_field(arena: AshenArena, knight: CombatHero) -> bool:
	var targets: Array[LightweightEnemy] = []
	for index: int in range(512):
		var point := Vector2(-280 + (index % 32) * 12, -150 + (index / 32.0) * 15)
		targets.append(_spawn_target(arena, index + 100, point))
	knight.relocate(Vector2(800, 300))
	var started := Time.get_ticks_usec()
	for frame: int in range(120):
		_advance_hero(arena, knight, STEP, targets)
	var per_tick_us := (Time.get_ticks_usec() - started) / 120.0
	if knight.state != CombatHero.State.PATROL:
		return _fail("Inimigos distantes não devem interromper a patrulha, mesmo em grande número.")
	var close_enemy := _spawn_target(arena, 700, knight.global_position + Vector2(0, 25))
	targets.append(close_enemy)
	_advance_hero(arena, knight, 0.0, targets)
	if close_enemy.is_targetable():
		return _fail("Com 513 candidatos, a patrulha deve ceder ao alvo próximo no primeiro tick.")
	print("IA · 512 inimigos fora de alcance · %.1f µs/tick para um herói sem alvo" % per_tick_us)
	return true


func _advance_hero(arena: AshenArena, hero: CombatHero, delta: float,
		targets: Array[LightweightEnemy]) -> void:
	hero.advance(delta, targets, arena.tower.global_position, arena.tower.get_footprint(),
		arena.world_bounds, arena.combat.max_distance_from_tower)

func _test_ranged_and_death(arena: AshenArena) -> bool:
	var combat: ArenaCombat = arena.combat
	var knight: CombatHero = combat.heroes_layer.get_child(0)
	var mage: CombatHero = combat.heroes_layer.get_child(1)
	var archer: CombatHero = combat.heroes_layer.get_child(2)
	combat.advance(combat.spawn_interval)
	if combat.lightweight_enemies.count() != 1:
		return _fail("O teste precisa de um inimigo instanciado pelo controlador.")
	knight.global_position = Vector2(320, 400)
	mage.global_position = Vector2(265, 260)
	archer.global_position = Vector2(385, 260)
	var enemy := combat.lightweight_enemies.live_targets()[0]
	enemy.advance_approach(enemy.approach_duration, -1.0)
	enemy.global_position = Vector2(325, 550)
	combat.advance(0.0)
	if mage.state != CombatHero.State.CHASE or archer.state != CombatHero.State.CHASE \
		or _projectile_from(combat, mage) != null or _projectile_from(combat, archer) != null:
		return _fail("Mage e Archer devem perseguir antes de chegar ao alcance de disparo.")
	enemy.global_position = Vector2(320, 260)
	combat.advance(0.0)
	var magic: CombatProjectile = _projectile_from(combat, mage)
	var arrow: CombatProjectile = _projectile_from(combat, archer)
	if magic == null or arrow == null or not magic.magic or arrow.magic \
		or magic.damage != 3 or arrow.damage != 2 or enemy.current_hp() != enemy.stats.max_hp:
		return _fail("Mage e Archer devem lançar seus projéteis com o dano efetivo no impacto.")
	combat.advance(0.01)
	if _projectile_from(combat, mage) != magic or _projectile_from(combat, archer) != arrow:
		return _fail("Heróis à distância devem respeitar a cadência da sua classe.")

	var deaths: Array[int] = []
	combat.hero_defeated.connect(func(id: int) -> void: deaths.append(id))
	var tower_hp := arena.tower.health.current
	# Aguarde o slot de busca do E11 com o Mage como alvo mais próximo.
	enemy.pursuit_target = null
	var away_from_tower := (mage.global_position - arena.tower.global_position).normalized()
	enemy.global_position = mage.global_position + away_from_tower * 60.0
	var search_ticks := maxi(1, roundi(combat.lightweight_enemies.profile.target_search_interval / STEP))
	for tick in search_ticks:
		combat.lightweight_enemies.advance(STEP)
		if enemy.pursuit_target != null:
			break
	if enemy.pursuit_target != combat._lightweight_allies[mage]:
		return _fail("O inimigo deve adquirir o Mage, herói mais próximo no seu slot de busca.")
	mage.health.take_damage(mage.health.maximum - 1)
	enemy.global_position = enemy.pursuit_target.position
	for tick in ceili(enemy.stats.attack_interval / STEP) + 1:
		combat.lightweight_enemies.advance(STEP)
		if not mage.health.is_alive():
			break
	var duplicate: bool = mage.health.take_damage(1)
	if mage.state != CombatHero.State.DEATH or mage.visible or mage.collision_layer != 0 \
		or mage.collision_mask != 0 or not mage.is_queued_for_deletion() or duplicate \
		or deaths != [mage.spawn_id] or magic.is_queued_for_deletion() \
		or arena.tower.health.current != tower_hp:
		return _fail("O inimigo deve priorizar o herói no alcance e o projétil lançado deve sobreviver à morte do Mage.")

	enemy.take_damage(maxf(0.0, enemy.current_hp() - arrow.damage - magic.damage))
	arrow.advance(2.0)
	magic.advance(2.0)
	if enemy.is_targetable() or not arrow.is_queued_for_deletion() or not magic.is_queued_for_deletion():
		return _fail("A flecha do Archer precisa aplicar dano e desaparecer no impacto.")
	return true


func _projectile_from(combat: ArenaCombat, source: CombatUnit) -> CombatProjectile:
	for child: Node in combat.projectiles_layer.get_children():
		var projectile: CombatProjectile = child as CombatProjectile
		if projectile.source == source and not projectile.is_queued_for_deletion():
			return projectile
	return null


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
