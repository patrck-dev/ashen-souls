extends SceneTree

const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")

const SESSION := preload("res://scenes/session.tscn")
const Pose := HeroAnimation.Pose
const STEP := 1.0 / 60.0
const ORIGIN := Vector2(455, 440)
const BASIC_FRAMES := {
	&"alchemist": 3, &"archer": 2, &"assassin": 3, &"barbarian": 3, &"bard": 2,
	&"cleric": 2, &"druid": 3, &"firemage": 2, &"guardian": 3, &"knight": 4,
	&"lancer": 4, &"mage": 4, &"necromancer": 1, &"paladin": 3,
}

var game: GameSession
var lab: HeroLab
var failed := false
var capture_dir := ""


func _spawn_enemy(combat: ArenaCombat, point: Vector2) -> LightweightEnemy:
	var stats := combat.lightweight_enemies.profile.duplicate() as EnemyStats
	stats.max_hp = 999
	return combat.lightweight_enemies.spawn_diagnostic(point, stats, combat._next_spawn_id)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--capture-dir" and DisplayServer.get_name() != "headless":
		capture_dir = args[1]
	game = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	var snapshot := game._snapshot()
	game.open_hero_lab()
	lab = game.hero_lab
	for config: HeroConfig in lab.classes:
		_check_frames(config)
		await process_frame
	_check_locomotion()
	_check_patrol_animation()
	await _check_lancer_thrust()
	await _check_skill_application()
	await _check_hit()
	_check_twin_strike()
	for id: StringName in [&"guardian", &"knight", &"paladin"]:
		_compare(id)
		await process_frame
	await _show_catalog()
	await _load(false)
	await _load(true)
	lab.closed.emit()
	await process_frame
	_check(game._snapshot() == snapshot, "Hero Lab preserva perfil e economia")
	if not failed:
		print("GODOT_HERO_ANIMATIONS_OK")
	quit(int(failed))


func _reset(reduction := false) -> ArenaCombat:
	lab.set_paused(true)
	lab._set_stagger_reduction(reduction)
	lab.reset()
	var combat := lab.combat
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.spawn_enabled = false
	combat.tower_attack = false
	return combat


func _hero(config: HeroConfig, rarity: int = 0, point: Vector2 = ORIGIN) -> CombatHero:
	var setup := HeroLoadout.new()
	setup.hero_class = config
	setup.rarity = rarity
	return lab.combat.add_hero(setup, point)


func _check_frames(config: HeroConfig) -> void:
	var combat := _reset()
	var enemy := _spawn_enemy(combat, ORIGIN + Vector2(28, 0))
	enemy._hp = 999.0
	var profile := config.animation
	profile.prepare()
	var cell := profile.main_frame_size()
	var attack_cell := cell * 2.0
	_check(cell in [64.0, 80.0] and profile.sheet.get_size() == Vector2(cell * 4, cell * 3)
		and profile.attack_sheet.get_size() == Vector2.ONE * attack_cell * 2.0,
		"%s · tamanho dos spritesheets" % config.id)
	var portrait := config.texture as AtlasTexture
	_check(portrait.region == Rect2(0, 0, 64, 64), "%s · retrato recorta o primeiro idle" % config.id)
	_check(profile.frame_texture(Pose.HIT, 0).region == Rect2(0, cell * 2, cell, cell)
		and profile.frame_texture(Pose.FAINT, 0).region == Rect2(cell, cell * 2, cell, cell),
		"%s · recortes de hit e faint" % config.id)
	for rarity: int in range(3):
		enemy.global_position = ORIGIN + Vector2(28, 0)
		var hero := _hero(config, rarity)
		var visual := hero.animation_player
		var bounds := hero.get_sprite_rect()
		var label := "%s · raridade %d" % [config.id, rarity]
		_check(visual.pose == Pose.IDLE and visual.texture.get_size() == Vector2.ONE * cell, label + " idle")
		_check(visual.texture == profile.frame_texture(Pose.IDLE, 0), label + " atlas compartilhado")
		visual.tick(0.25, false)
		_check(visual.frame_index == 1, label + " idle a 4 FPS")
		visual.advance_locomotion(hero.loadout.move_speed * 0.125, hero.loadout.move_speed, false)
		_check(visual.pose == Pose.RUN and visual.frame_index == 1, label + " run a 8 FPS")
		_check(combat.skills.basic_attack(hero, combat, enemy), label + " básico válido")
		var basic := visual.texture as AtlasTexture
		var basic_index := int(BASIC_FRAMES[config.id]) - 1
		_check(visual.pose == Pose.BASIC and basic.region == Rect2(basic_index % 2 * attack_cell,
				(basic_index >> 1) * attack_cell, attack_cell, attack_cell)
			and visual.scale == Vector2.ONE and hero.get_sprite_rect() == bounds, label + " frame básico e área de drop")
		visual.tick(0.15, false)
		_check(visual.pose == Pose.IDLE, label + " duração do básico")
		_check(combat.skills.cast(hero, combat, true), label + " skill válida")
		for index: int in range(4):
			_check(visual.pose == Pose.SKILL and visual.frame_index == index
				and visual.texture == profile.frame_texture(Pose.SKILL, index), label + " sequência da skill")
			visual.tick(0.125, false)
		_check(visual.pose == Pose.IDLE, label + " fim da skill")
		combat.remove_hero(hero)


func _check_locomotion() -> void:
	var combat := _reset()
	var hero := _hero(game.pack_pool.find_class(&"knight"))
	var enemy := _spawn_enemy(combat, ORIGIN + Vector2(-100, 0))
	combat.hero_ai = true
	_tick(1)
	_check(hero.global_position.x < ORIGIN.x and hero.sprite.flip_h
		and hero.animation_player.pose == Pose.RUN, "corrida acompanha deslocamento horizontal")
	enemy.global_position = hero.global_position + Vector2(0, -100)
	var before := hero.global_position
	_tick(1)
	_check(hero.global_position.y < before.y and is_equal_approx(hero.global_position.x, before.x)
		and hero.sprite.flip_h and hero.animation_player.pose == Pose.RUN, "movimento vertical preserva o flip")
	combat.hero_ai = false
	_tick(1)
	_check(hero.sprite.flip_h and hero.animation_player.pose == Pose.IDLE,
		"repouso conserva o flip e volta ao idle")


func _check_patrol_animation() -> void:
	var combat := _reset()
	var start := combat.arena.tower.global_position + Vector2(-120, 90)
	var hero := _hero(game.pack_pool.find_class(&"knight"), 0, start)
	var destination := start + Vector2(8, 0)
	hero.state = CombatHero.State.PATROL
	hero._patrol_destination = destination
	hero._patrol_remaining = 4.0
	combat.hero_ai = true
	_tick(12)
	_check(hero.global_position.x > start.x and hero.global_position.x < destination.x
		and hero.animation_player.pose == Pose.RUN and hero.animation_player.frame_index == 0,
		"patrulha lenta avança a animação pelo deslocamento")
	_tick(9)
	_check(hero.global_position.is_equal_approx(destination) and hero.animation_player.pose == Pose.IDLE,
		"trecho curto volta ao idle durante a espera da patrulha")


func _check_lancer_thrust() -> void:
	var combat := _reset()
	var start := combat.arena.tower.global_position + Vector2(-115, 112)
	var lancer := _hero(game.pack_pool.find_class(&"lancer"), 0, start)
	var enemy := _spawn_enemy(combat, start + Vector2(27, -26))
	enemy._hp = 100.0
	_check(combat.skills.basic_attack(lancer, combat, enemy), "Lancer executa básico com alvo diagonal")
	var cue: SkillVisuals.Cue = combat.visuals._cues.back()
	_check(enemy.current_hp() < 100.0 and cue.end.y < cue.origin.y and cue.visual_end.x > cue.visual_origin.x
		and cue.visual_origin.is_equal_approx(start + Vector2(18, -28))
		and is_equal_approx(cue.visual_end.y, cue.visual_origin.y), "básico causa dano e exibe estocada para a direita")
	await _capture("09-lancer-basico")
	combat.visuals._cues.clear()
	enemy.global_position = start + Vector2(-32, 22)
	var hp := enemy.current_hp()
	_check(combat.skills.cast(lancer, combat, true), "Lancer executa skill com alvo diagonal")
	combat.advance(lancer.skill_apply_remaining)
	cue = combat.visuals._cues.back()
	_check(enemy.current_hp() < hp and cue.end.y > cue.origin.y and cue.visual_end.x < cue.visual_origin.x
		and cue.visual_origin.is_equal_approx(start + Vector2(-18, -28))
		and is_equal_approx(cue.visual_end.y, cue.visual_origin.y), "skill causa dano e exibe estocada para a esquerda")
	await _capture("10-lancer-skill")
	enemy.global_position = start + Vector2(0, -32)
	_check(combat.skills.basic_attack(lancer, combat, enemy, true), "Lancer executa básico com alvo vertical")
	cue = combat.visuals._cues.back()
	_check(lancer.sprite.flip_h and cue.visual_end.x < cue.visual_origin.x
		and is_equal_approx(cue.visual_end.y, cue.visual_origin.y), "alvo vertical preserva o lado da estocada")


func _check_skill_application() -> void:
	var release_frames := {
		&"archer": 4, &"knight": 4, &"guardian": 4, &"mage": 4, &"firemage": 4,
		&"barbarian": 3, &"bard": 3, &"paladin": 3, &"lancer": 3, &"druid": 3, &"alchemist": 2,
	}
	for id: StringName in release_frames:
		var combat := _reset()
		var start := combat.arena.tower.global_position + Vector2(-146, 112)
		var hero := _hero(game.pack_pool.find_class(id), 0, start)
		var projectile := id in [&"archer", &"mage", &"firemage", &"alchemist"]
		var enemy := _spawn_enemy(combat, start + Vector2(105 if projectile else 31, 8))
		enemy._hp = 100.0
		var visual := hero.animation_player
		var expected_frame := int(release_frames[id])
		var release_tick := ceili((expected_frame - 1) / 8.0 / STEP)
		_check(combat.skills.cast(hero, combat, true) and visual.pose == Pose.SKILL and visual.frame_index == 0
			and combat.visuals._cues.is_empty(), "%s começa no primeiro quadro" % id)
		_tick(release_tick - 1)
		_check(visual.frame_index == expected_frame - 2 and combat.projectiles_layer.get_child_count() == 0
			and combat.visuals._cues.is_empty() and enemy.current_hp() == 100.0
			and not combat.skills.basic_attack(hero, combat, enemy, true), "%s aguarda o quadro de aplicação" % id)
		_tick(1)
		var projectiles := combat.projectiles_layer.get_child_count()
		var cues := combat.visuals._cues.size()
		_check(visual.frame_index == expected_frame - 1
			and (projectiles == 1 if projectile else cues > 0)
			and is_equal_approx(hero.special_remaining, hero.skill_cooldown() - release_tick * STEP)
			and is_equal_approx(hero.movement_recovery_remaining, 0.5), "%s aplica no quadro %d" % [id, expected_frame])
		if id == &"bard":
			_check(hero.statuses.has(&"anthem"), "Bard concede ATK SPD ao aplicar")
		elif not projectile:
			_check(enemy.current_hp() < 100.0, "%s aplica dano no quadro indicado" % id)
		if id in [&"knight", &"guardian"]:
			var cue: SkillVisuals.Cue = combat.visuals._cues.back()
			var height := roundf(30.0 * visual.profile.main_frame_size() / 64.0) if id == &"knight" else 27.0
			_check(cue.origin.is_equal_approx(start) and cue.visual_origin.is_equal_approx(start + Vector2(0, -height)),
				"%s exibe a skill na altura do tronco" % id)
		await _capture("11-%s-quadro-%d" % [id, expected_frame])
		_tick(2)
		_check(combat.projectiles_layer.get_child_count() == projectiles and combat.visuals._cues.size() == cues,
			"%s aplica a skill uma única vez" % id)

	var combat := _reset()
	var mage := _hero(game.pack_pool.find_class(&"mage"))
	_spawn_enemy(combat, ORIGIN + Vector2(90, 0))
	_check(combat.skills.cast(mage, combat, true), "Mage inicia disparo que será cancelado")
	_tick(10)
	mage.health.take_damage(mage.health.maximum)
	_tick(15)
	_check(combat.projectiles_layer.get_child_count() == 0, "morte do herói cancela disparo antes da emissão")
	var other := _hero(game.pack_pool.find_class(&"firemage"))
	_check(combat.skills.cast(other, combat, true), "Firemage inicia disparo com alvo válido")
	combat.clear_enemies()
	_tick(23)
	_check(combat.projectiles_layer.get_child_count() == 0, "alvo inválido cancela disparo pendente")


func _check_hit() -> void:
	var combat := _reset(true)
	var hero := _hero(game.pack_pool.find_class(&"knight"))
	var visual := hero.animation_player
	var enemy := _spawn_enemy(combat, ORIGIN + Vector2(27, 0))
	hero.health.shield = 1.0
	hero.health.take_damage(1.0)
	_check(hero.hit_remaining == 0.0, "escudo absorve dano integral sem disparar hit")
	hero.movement_recovery_remaining = 0.15
	hero.special_remaining = 1.0
	hero._cooldown = 1.0
	var hp := hero.health.current
	var base_tint := Color(0.9, 0.85, 1.0)
	visual.self_modulate = base_tint
	var flash_tint := base_tint * HeroAnimationPlayer.HIT_FLASH_TINT
	hero.health.take_damage(0.5)
	_check(visual.pose == Pose.HIT and hero.hit_remaining == 0.5 and hero.health.current == hp - 0.5
		and visual.self_modulate == flash_tint,
		"hit imediato, sem redução no primeiro dano")
	combat.hero_ai = true
	_tick(5)
	_check(visual.self_modulate == base_tint, "intervalo entre as duas piscadas")
	_tick(4)
	_check(visual.self_modulate == flash_tint, "segunda piscada durante o mesmo hit")
	_tick(3)
	hero.health.take_damage(0.5)
	_check(is_equal_approx(hero.hit_remaining, 0.3) and hero.health.current == hp - 1.0
		and hero.global_position == ORIGIN and hero.movement_recovery_remaining == 0.0,
		"hit não renova, sem invencibilidade, recuperação avança em paralelo")
	_check(is_equal_approx(hero._cooldown, 0.8) and is_equal_approx(hero.special_remaining, 0.8)
		and not combat.skills.basic_attack(hero, combat, enemy, true)
		and not combat.skills.cast(hero, combat, true), "hit bloqueia ações e preserva recargas")
	_tick(2)
	_check(visual.pose == Pose.HIT and visual.self_modulate == base_tint, "hit segue com a cor original depois das piscadas")
	_tick(16)
	_check(hero.hit_remaining == 0.0 and is_equal_approx(hero.stagger_protection_remaining, 1.0)
		and visual.pose != Pose.HIT, "proteção começa em 0,50 s")
	hero.health.shield = 1.0
	hero.health.take_damage(2.0)
	_check(is_equal_approx(hero.health.current, hp - 1.75) and hero.health.shield == 0.0
		and is_equal_approx(hero.stagger_protection_remaining, 1.0)
		and visual.self_modulate == base_tint, "proteção reduz dano residual sem iniciar outra piscada")
	_check(combat.skills.basic_attack(hero, combat, enemy, true), "ataque permitido durante proteção")
	lab._set_stagger_reduction(false)
	hero.health.take_damage(0.25)
	_check(is_equal_approx(hero.health.current, hp - 2.0), "opção de 0% aplicada durante proteção")
	combat.hero_ai = false
	_tick(60)
	_check(hero.hit_remaining == 0.0 and hero.stagger_protection_remaining == 0.0,
		"fim da proteção sem enfileirar hit")
	hero.health.take_damage(0.25)
	_check(hero.hit_remaining == 0.5, "novo hit por novo dano em 1,50 s")
	hero.health.take_damage(20.0)
	var image := combat.death_effects.get_child(-1) as Sprite2D
	var material := image.material as ShaderMaterial
	_check(hero.is_queued_for_deletion() and not hero.is_targetable() and hero.hit_remaining == 0.0
		and image.texture == visual.profile.frame_texture(Pose.FAINT, 0) and image.self_modulate == base_tint,
		"dano fatal em hit restaura a cor no snapshot de faint")
	_tick(5)
	var desaturation: Variant = material.get_shader_parameter(&"desaturation")
	_check(desaturation == null or is_zero_approx(desaturation), "faint intacto no primeiro 0,10 s")
	_tick(10)
	_check(material.get_shader_parameter(&"desaturation") > 0.0 and image.texture == visual.texture,
		"dissolução sobre o mesmo faint")
	_tick(70)
	await process_frame
	_check(not is_instance_valid(image), "remoção após o efeito")
	var protected_hero := _hero(game.pack_pool.find_class(&"knight"))
	lab._set_stagger_reduction(true)
	protected_hero.health.take_damage(0.5)
	_tick(30)
	_check(protected_hero.health.residual_damage_reduction == 0.25, "redução armada após hit")
	protected_hero.health.take_damage(100.0)
	_check(not protected_hero.is_targetable() and protected_hero.stagger_protection_remaining == 0.0,
		"dano residual fatal encerra a proteção")


func _check_twin_strike() -> void:
	var combat := _reset()
	var config := game.pack_pool.find_class(&"assassin").duplicate() as HeroConfig
	config.animation = config.animation.duplicate() as HeroAnimation
	config.animation.skill_apply_frame = 3
	var hero := _hero(config)
	var enemy := _spawn_enemy(combat, ORIGIN + Vector2(25, 0))
	enemy._hp = 50.0
	var interval := hero.skill.interval
	_check(combat.skills.cast(hero, combat, true), "aceite de skill com segundo golpe no quadro 3")
	var hp_after_first := enemy.current_hp()
	_check(hp_after_first < 50.0 and hero.twin_hits == 1 and hero.animation_player.frame_index == 0,
		"primeiro golpe mantém a aplicação imediata")
	combat.advance(interval * 0.5)
	_check(enemy.current_hp() == hp_after_first and hero.animation_player.frame_index == 1,
		"quadros 1 e 2 antecedem a aplicação do segundo golpe")
	combat.advance(interval * 0.5)
	_check(enemy.current_hp() < hp_after_first and hero.twin_hits == 0 and hero.animation_player.frame_index == 2,
		"quadro 3 acompanha o segundo golpe sem alterar seu intervalo")
	hero = _hero(config)
	_check(combat.skills.cast(hero, combat, true), "novo Twin Strike para teste de hit")
	var hp_before_hit := enemy.current_hp()
	hero.health.take_damage(0.1)
	combat.advance(interval)
	_check(enemy.current_hp() < hp_before_hit and hero.hit_remaining > 0.0 and hero.twin_hits == 0,
		"Twin Strike conclui uma única vez durante hit")
	var other := _hero(config)
	_check(combat.skills.cast(other, combat, true), "nova execução independente")
	other.health.take_damage(100.0)
	var hp_after_death := enemy.current_hp()
	_tick(30)
	_check(enemy.current_hp() == hp_after_death, "dano fatal cancela aplicação ainda pendente")


func _compare(id: StringName) -> void:
	for reduction: bool in [false, true]:
		var combat := _reset(reduction)
		var hero := _hero(game.pack_pool.find_class(id))
		hero.health.maximum = 28.0
		hero.health.current = 28.0
		lab._spawn_group(ORIGIN, 6, 4, 24, 0, false)
		for index: int in range(combat.lightweight_enemies.count()):
			var enemy := combat.lightweight_enemies.live_targets()[index]
			enemy._hp = 80.0
			enemy.next_attack_at = index * 0.20
		combat.enemy_ai = true
		combat.hero_ai = true
		_tick(1200)
		var row: Dictionary = lab.metrics.report().units[hero.spawn_id]
		print("STAGGER %s %d%% sobrevivencia=%.2f dps=%.2f hit=%.2f dano=%.2f" % [
			id, 25 if reduction else 0, row.survival_seconds, row.total_dps, row.hit_seconds, row.received])
		_check(row.received > 0.0 and row.hit_seconds > 0.0, "cerco %s gera reações" % id)


func _show_catalog() -> void:
	if capture_dir.is_empty():
		return
	var combat := _reset()
	var ui := lab._tabs.get_parent().get_parent().get_parent() as Control
	ui.hide()
	lab._flags[&"hp"] = false
	lab._flags[&"charge"] = false
	var lineup: Array[CombatHero] = []
	for index: int in range(lab.classes.size()):
		var point := lab.arena.combat_bounds.get_center() + Vector2(
			-318 + (index % 7) * 106, 80 + floori(index / 7.0) * 114)
		var hero := _hero(lab.classes[index], 0, point)
		hero.sprite.flip_h = index % 2 == 1
		lineup.append(hero)
	_tick(1)
	await _capture("01-idle")
	for hero: CombatHero in lineup:
		hero.animation_player.advance_locomotion(hero.loadout.move_speed * 0.125, hero.loadout.move_speed, false)
	await _capture("02-run")
	for hero: CombatHero in lineup:
		hero.animation_player.play_action(false)
	await _capture("03-basic")
	for hero: CombatHero in lineup:
		hero.animation_player.play_action(true, hero.animation_player.profile.skill_apply_delay())
	for index: int in range(4):
		await _capture("04-skill-%d" % (index + 1))
		for hero: CombatHero in lineup:
			hero.animation_player.tick(0.125, false)
	for hero: CombatHero in lineup:
		hero.health.take_damage(0.1)
	await _capture("05-hit-piscada-1")
	_tick(5)
	await _capture("05-hit-intervalo")
	_tick(4)
	await _capture("05-hit-piscada-2")
	for hero: CombatHero in lineup:
		hero.health.take_damage(100.0)
	await _capture("06-faint")
	_tick(36)
	await _capture("07-dissolve")
	ui.show()
	_check(combat._heroes.is_empty(), "efeito não deixa unidades vivas")


func _load(animated: bool) -> void:
	var combat := _reset()
	await process_frame
	var profiles: Array[HeroConfig] = []
	for config: HeroConfig in lab.classes:
		if animated:
			profiles.append(config)
		else:
			var static_config := config.duplicate() as HeroConfig
			static_config.animation = null
			profiles.append(static_config)
	var baseline_memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	for index: int in range(100):
		var point := Vector2(110 + (index % 20) * 34, 120 + floori(index / 20.0) * 38)
		_hero(profiles[index % 14], index % 3, point)
	for index: int in range(100):
		var enemy := _spawn_enemy(combat, Vector2(
			150 + (index % 20) * 40, 460 + floori(index / 20.0) * 36))
		enemy.stats.attack_damage = 0
	combat.enemy_ai = true
	combat.hero_ai = true
	var start := Time.get_ticks_usec()
	_tick(240)
	var tick_ms := (Time.get_ticks_usec() - start) / 240000.0
	var frame_ms := 0.0
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		start = Time.get_ticks_usec()
		for index: int in range(60):
			await process_frame
			combat.advance(STEP)
			await RenderingServer.frame_post_draw
		frame_ms = (Time.get_ticks_usec() - start) / 60000.0
	var memory_delta := (Performance.get_monitor(Performance.MEMORY_STATIC) - baseline_memory) / 1048576.0
	print("ANIMATION_LOAD %s | 100 herois + 100 inimigos | %.2f ms/tick | %.2f ms/quadro | %.2f MiB" %
		["animado" if animated else "estatico", tick_ms, frame_ms, memory_delta])
	if animated:
		await _capture("08-carga")


func _tick(frames: int) -> void:
	for index: int in range(frames):
		lab.combat.advance(STEP)


func _capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(capture_dir.path_join(name + ".png")) == OK, "captura " + name)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
