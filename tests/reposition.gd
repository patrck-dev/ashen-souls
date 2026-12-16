extends SceneTree

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const POINTER_OFFSET: Vector2 = Vector2(0, -25)


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var arena: AshenArena = ARENA.instantiate()
	root.add_child(arena)
	var combat := arena.combat
	combat.set_physics_process(false)
	combat.spawn_enabled = false
	combat.enemy_ai = false
	combat.tower_attack = false
	if "--tower-patrol" in OS.get_cmdline_user_args():
		_check_tower_patrol(combat)
		return
	if "--patrol-only" in OS.get_cmdline_user_args():
		var tower_position := arena.tower.global_position
		var patrol_hero := combat.living_heroes()[0]
		patrol_hero.relocate(tower_position + Vector2(500, 90))
		var patrol_enemy_stats := EnemyStats.new()
		patrol_enemy_stats.max_hp = 200
		if await _check_movement(combat, patrol_hero, tower_position, patrol_enemy_stats, true):
			print("GODOT_PATROL_OK")
			quit()
		return
	combat.enable_hero_progression()
	var hero := combat.living_heroes()[0]
	var ally := combat.living_heroes()[1]
	var tower := arena.tower.global_position
	var origin := hero.global_position
	var preview := arena.get_node(^"HeroDrag/Preview") as Sprite2D
	var layer := hero.collision_layer
	var mask := hero.collision_mask
	hero._cooldown = 0.6
	hero.special_remaining = 2.0
	hero.movement_recovery_remaining = 0.5
	ally._cooldown = 0.6
	var hp := hero.health.current
	var enemy_target := combat._lightweight_allies[hero]
	var dummy_stats := EnemyStats.new()
	dummy_stats.max_hp = 200
	var dummy := combat.lightweight_enemies.spawn_diagnostic(origin + Vector2(24, 0),
		dummy_stats, combat._next_spawn_id)
	if not combat.skills.basic_attack(hero, combat, dummy, true) or hero.action_execution == null:
		_fail("Preparar golpe ainda não emitido antes do arraste.")
		return
	hero._cooldown = 0.6
	combat.basic_enabled = false

	_press(origin)
	_motion(tower)
	if not preview.visible or not hero.is_held() or hero.visible or hero.is_targetable() or enemy_target.active:
		_fail("Arraste suspende e oculta o herói real.")
		return
	if hero.collision_layer != 0 or hero.collision_mask != 0 or not combat.living_heroes().has(hero):
		_fail("Herói segurado fica no elenco sem colisão.")
		return
	hero.health.take_damage(2.0)
	combat.grant_event_xp(2.0)
	combat.advance(0.2)
	if hero.health.current != hp or hero.run_xp != 2.0 or not is_equal_approx(ally._cooldown, 0.4) \
			or hero.action_execution != null or dummy.current_hp() != 200.0 \
			or hero._cooldown != 0.6 or hero.special_remaining != 2.0 or hero.movement_recovery_remaining != 0.5:
		_fail("Clocks e HP congelados no drag, XP coletiva e combate de terceiros continuam.")
		return
	_release(tower)
	var footprint := arena.tower.get_footprint()
	if preview.visible or hero.is_held() or not hero.visible or not hero.is_targetable() or not enemy_target.active \
			or hero.collision_layer != layer or hero.collision_mask != mask or combat.reposition_remaining != 5.0 \
			or footprint.grow(hero._body_radius()).has_point(hero.global_position) \
			or hero.global_position.distance_to(tower) > 25.0 or hero.movement_recovery_remaining != 0.5:
		_fail("Drop no centro da torre restaura a mesma instância, com saída imediata e cooldown normal.")
		return
	hero.health.take_damage(1.0)
	if hero.health.current != hp - 1.0:
		_fail("Vulnerabilidade volta no drop.")
		return
	_press(hero.global_position)
	if preview.visible or hero.is_held():
		_fail("Cooldown global impede iniciar outro drag.")
		return
	combat.reposition_remaining = 0.0
	var before_cancel := hero.global_position
	_drag(hero, arena.combat_bounds.end + Vector2(40, 40))
	if hero.global_position != before_cancel or hero.is_held() or combat.reposition_remaining != 0.0:
		_fail("Drop fora da arena cancela sem custo.")
		return
	_press(hero.global_position)
	paused = true
	if hero.is_held() or preview.visible or not enemy_target.active:
		_fail("Pausa cancela o arraste e restaura a participação.")
		return
	paused = false

	var group := combat.lightweight_enemies
	var dense := tower + Vector2(500, 90)
	ally.relocate(dense)
	var stats := EnemyStats.new()
	stats.max_hp = 200
	for y in range(-3, 4):
		for x in range(-3, 4):
			group.spawn_diagnostic(dense + Vector2(x, y) * 16.0, stats, combat._next_spawn_id)
	var original_count := group.count()
	combat.reposition_remaining = 0.0
	_drag(hero, dense)
	if hero.is_held() or not hero.is_targetable() or group.count() != original_count \
			or original_count < 30 or hero.global_position.distance_to(dense) > 21.01 or hero.collision_layer != layer:
		_fail("Drop sobre aliado e horda densa é local e preserva colisões.")
		return
	combat.clear_enemies()
	combat.basic_enabled = true
	for other: CombatHero in combat.living_heroes():
		if other != hero:
			other.relocate(tower + Vector2(-130, 120))
	if not await _check_movement(combat, hero, tower, stats):
		return

	combat.reposition_remaining = 0.0
	_press(hero.global_position)
	if not hero.is_held():
		_fail("Preparar arraste antes do encerramento.")
		return
	arena.tower.health.take_damage(arena.tower.health.current)
	await process_frame
	if hero.is_held() or preview.visible or enemy_target.active or hero.health.damage_enabled:
		_fail("Encerramento limpa o arraste sem devolver o herói aos alvos. hold=%s preview=%s alvo=%s dano=%s" %
			[hero.is_held(), preview.visible, enemy_target.active, hero.health.damage_enabled])
		return
	arena.free()
	if not await _check_hero_lab():
		return
	print("GODOT_REPOSITION_OK")
	quit()


func _check_tower_patrol(combat: ArenaCombat) -> void:
	var tower := combat.arena.tower.global_position
	var group := combat.lightweight_enemies
	var heroes := combat.living_heroes()
	var farther := heroes[0]
	var defender := heroes[1]
	var busy := heroes[2]
	var stats := EnemyStats.new()
	stats.max_hp = 200
	farther.relocate(tower + Vector2(-270, -20))
	defender.relocate(tower + Vector2(-215, 0))
	busy.relocate(tower + Vector2(190, 65))
	var occupied_target := group.spawn_diagnostic(tower + Vector2(245, 65), stats, combat._next_spawn_id)
	busy._target = occupied_target
	busy.state = CombatHero.State.ATTACK
	var threat := group.spawn_diagnostic(tower + Vector2(106, 0), stats, combat._next_spawn_id)
	farther.state = CombatHero.State.PATROL
	defender.state = CombatHero.State.PATROL
	combat.skill_enabled = false
	combat.advance(1.0 / 60.0)
	if combat.tower_defender_for(threat) != null:
		_fail("A ameaça fora da proteção não recebe defensor prioritário.")
		return
	threat.global_position = tower + Vector2(85, 0)
	if defender.global_position.distance_to(threat.global_position) <= defender.loadout.hero_class.detection_radius:
		_fail("A ameaça de teste precisa estar fora da detecção individual.")
		return
	farther.state = CombatHero.State.RECOVERY
	defender.state = CombatHero.State.RECOVERY
	combat._assign_tower_defenders(tower)
	if combat.tower_defender_for(threat) != null or busy._target != occupied_target:
		_fail("Sem patrulheiro disponível, não desvia quem está em combate ou recuperação.")
		return
	farther.state = CombatHero.State.PATROL
	defender.state = CombatHero.State.PATROL
	combat.advance(1.0 / 60.0)
	if defender._target != threat or combat.tower_defender_for(threat) != defender \
			or farther._target == threat or busy._target != occupied_target:
		_fail("Só o recrutado disponível mais próximo recebe a ameaça prioritária.")
		return

	# Repete já em alcance, com outro patrulheiro também capaz de detectar a ameaça.
	defender.relocate(tower + Vector2(195, 0))
	farther.relocate(tower + Vector2(225, 0))
	defender.state = CombatHero.State.PATROL
	farther.state = CombatHero.State.PATROL
	var ranged_origin := defender.global_position
	for tick in 70:
		combat.advance(1.0 / 60.0)
	if defender.global_position != ranged_origin or threat.current_hp() >= stats.max_hp \
			or farther._target == threat or busy._target != occupied_target:
		_fail("Defensor ranged em alcance dispara do lugar sem convocar o outro patrulheiro.")
		return
	threat.global_position = tower + Vector2(120, 0)
	combat._assign_tower_defenders(tower)
	if combat.tower_defender_for(threat) != null or defender._target != threat:
		_fail("Sair da proteção libera a prioridade sem interromper o combate existente.")
		return
	threat.take_damage(999.0)
	combat.clear_enemies()
	for tick in 120:
		combat.advance(1.0 / 60.0)
	if defender.state != CombatHero.State.PATROL or defender.global_position == ranged_origin:
		_fail("Após a baixa, o defensor retoma a patrulha.")
		return

	var axes := combat.hero_patrol_axes
	var edge := tower + Vector2(combat.hero_defense_axes.x - 1.0, 0)
	defender.relocate(edge)
	var visited: Dictionary[Vector2, bool] = {}
	for tick in 480:
		combat.advance(1.0 / 60.0)
		var destination := defender._patrol_destination
		if GroundArea.ellipse_distance_squared(destination - tower, axes) >= 1.0 \
				or GroundArea.ellipse_distance_squared(defender.global_position - tower, combat.hero_defense_axes) > 1.0001 \
				or combat.arena.tower.get_footprint().grow(defender._body_radius()).has_point(destination):
			_fail("Patrulha deve escolher destinos internos e evitar a base física da torre.")
			return
		visited[destination] = true
	if visited.size() < 3 or defender.global_position.x >= tower.x + axes.x:
		_fail("Ao sair da borda, a patrulha deve variar destinos no interior.")
		return
	combat.visuals.show_combat_geometry = true
	combat.visuals.queue_redraw()
	await process_frame
	await process_frame
	print("GODOT_TOWER_PATROL_OK destinos=%d margem=%.0f protecao=%.0f" %
		[visited.size(), combat.patrol_margin, combat.tower_protection_radius])
	quit()


func _check_movement(combat: ArenaCombat, hero: CombatHero, tower: Vector2, stats: EnemyStats,
		patrol_only := false) -> bool:
	var group := combat.lightweight_enemies
	if not _check_patrol_after_return(combat, hero, tower):
		return false
	var defense := combat.hero_defense_axes
	var chase := combat.hero_pursuit_axes
	var direction := Vector2(1.0, 1.0).normalized()
	hero.relocate(tower + direction * defense * 0.82)
	var enemy := group.spawn_diagnostic(tower + direction * chase * 1.05, stats, combat._next_spawn_id)
	combat.advance(0.1)
	if hero._target != null or hero.state != CombatHero.State.PATROL:
		_fail("Alvo periférico não interrompe a patrulha.")
		return false
	enemy.global_position = tower + direction * chase * 0.99
	combat.advance(0.1)
	if hero._target != enemy or hero.state != CombatHero.State.CHASE \
			or GroundArea.ellipse_distance_squared(hero.global_position - tower, chase) > 1.0:
		_fail("Melee persegue somente alvos na zona de perseguição.")
		return false
	hero.global_position = tower + direction * chase * 0.99
	enemy.take_damage(999.0)
	await process_frame
	await process_frame
	if is_instance_valid(enemy) or is_instance_valid(hero._target):
		_fail("O alvo precisa estar liberado antes do próximo passo da IA.")
		return false
	if not _check_patrol_after_return(combat, hero, tower):
		return false
	if patrol_only:
		return true
	var ranged := combat.living_heroes()[1]
	ranged.relocate(tower + Vector2(-345, 0))
	var outlier := group.spawn_diagnostic(tower + Vector2(-470, 0), stats, combat._next_spawn_id)
	ranged.special_remaining = 0.0
	combat.advance(0.1)
	if ranged.special_remaining != 0.0 or ranged._target != null:
		_fail("Especial automática respeita o limite externo.")
		return false
	outlier.take_damage(999.0)
	var ranged_origin := ranged.global_position
	var target := group.spawn_diagnostic(tower + Vector2(-432, 0), stats, combat._next_spawn_id)
	for tick in 75:
		combat.advance(1.0 / 60.0)
	if ranged.global_position != ranged_origin or target.current_hp() >= stats.max_hp \
			or ranged.special_remaining <= 0.0:
		_fail("Ranged mantém posição e acerta após emissão e voo. posição=%s hp=%s recarga=%s" %
			[ranged.global_position, target.current_hp(), ranged.special_remaining])
		return false
	return true


func _check_patrol_after_return(combat: ArenaCombat, hero: CombatHero, tower: Vector2) -> bool:
	for tick in 180:
		combat.advance(1.0 / 60.0)
		if hero.state == CombatHero.State.PATROL:
			break
	var patrol_start := hero.global_position
	var defense := combat.hero_defense_axes
	var return_axes := defense - Vector2.ONE * combat.hero_return_margin
	if hero.state != CombatHero.State.PATROL \
			or absf(GroundArea.ellipse_distance_squared(patrol_start - tower, return_axes) - 1.0) > 0.005:
		_fail("Herói volta à margem interna da elipse antes de patrulhar.")
		return false
	for tick in 120:
		combat.advance(1.0 / 60.0)
		if hero.state != CombatHero.State.PATROL \
				or GroundArea.ellipse_distance_squared(hero.global_position - tower, defense) > 1.0001 \
				or GroundArea.ellipse_distance_squared(hero._patrol_destination - tower, defense) > 1.0001:
			_fail("Destinos e passos da patrulha devem ficar dentro da elipse de defesa.")
			return false
	if hero.global_position.distance_squared_to(patrol_start) < 1.0:
		_fail("Herói sem alvo deve se mover em patrulha.")
		return false
	return true


func _check_hero_lab() -> bool:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	lab.set_paused(false)
	var setup := HeroLoadout.new()
	setup.hero_class = lab.classes[0]
	var hero := lab.combat.add_hero(setup, lab.arena.tower.global_position + Vector2(0, 120))
	var drag := lab.arena.get_node(^"HeroDrag")
	if not lab.combat.begin_reposition(hero):
		_fail("Hero Lab usa o mesmo início de reposicionamento.")
		return false
	drag._hero = hero
	drag.preview.show()
	lab.set_paused(true)
	if hero.is_held() or drag.preview.visible:
		_fail("Pausar no Lab restaura o herói.")
		return false
	lab.combat.visuals.show_combat_geometry = true
	lab.combat.visuals.queue_redraw()
	await process_frame
	await process_frame
	lab.free()
	return true

func _drag(hero: CombatHero, destination: Vector2) -> void:
	_press(hero.global_position)
	_motion(destination)
	_release(destination)


func _press(anchor: Vector2) -> void:
	_button(anchor, true)


func _release(anchor: Vector2) -> void:
	_button(anchor, false)


func _button(anchor: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_canvas_transform() * (anchor + POINTER_OFFSET)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _motion(anchor: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * (anchor + POINTER_OFFSET)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
