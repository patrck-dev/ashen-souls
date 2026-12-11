extends SceneTree

const ARENA := preload("res://scenes/arena.tscn")
const KNIGHT := preload("res://data/heroes/knight.tres")
const MAGE := preload("res://data/heroes/mage.tres")
const STEP := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	if not await _lifecycle() or not await _frozen_frames() or not await _teardown():
		return
	for amount in [100, 300, 500]:
		for crystals in [false, true]:
			for effects in [false, true]:
				if not await _burst(amount, effects, crystals):
					return
	if Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) != orphans:
		_fail("A contagem de nós órfãos mudou após os efeitos e a troca de cena.")
		return
	print("GODOT_DEATH_EFFECTS_OK")
	quit()


func _arena() -> AshenArena:
	var arena: AshenArena = ARENA.instantiate()
	var combat: ArenaCombat = arena.get_node("Combat")
	combat.starting_team = []
	combat.spawn_enabled = false
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	root.add_child(arena)
	combat.set_physics_process(false)
	return arena


func _hero(combat: ArenaCombat, config: HeroConfig, position: Vector2) -> CombatHero:
	var loadout := HeroLoadout.new()
	loadout.hero_class = config
	return combat.add_hero(loadout, position)


func _lifecycle() -> bool:
	var arena := _arena()
	var combat := arena.combat
	var effects := combat.death_effects
	var hero := _hero(combat, KNIGHT, Vector2(205, 245))
	var survivor := _hero(combat, MAGE, Vector2(290, 260))
	var enemy := combat.add_enemy(combat.enemy_configs[2], Vector2(385, 245))
	hero.sprite.flip_h = true
	hero.sprite.scale = Vector2(1.6, 1.6)
	enemy.sprite.flip_h = true
	enemy.sprite.scale = Vector2(1.35, 1.35)
	var shadow := Polygon2D.new()
	shadow.name = &"Shadow"
	shadow.polygon = PackedVector2Array([Vector2(-18, 0), Vector2(0, -4),
		Vector2(18, 0), Vector2(0, 4)])
	shadow.color = Color(0.05, 0.04, 0.055, 0.7)
	shadow.show_behind_parent = true
	enemy.add_child(shadow)
	var hero_transform := hero.sprite.global_transform
	var enemy_transform := enemy.sprite.global_transform
	var enemy_tint := enemy.sprite.self_modulate
	var hero_events: Array[int] = []
	var enemy_events: Array[int] = []
	combat.hero_defeated.connect(func(id: int) -> void: hero_events.append(id))
	combat.enemy_defeated.connect(func(id: int) -> void: enemy_events.append(id))
	combat.visuals.selected = hero
	hero.twin_target = enemy
	hero.twin_hits = 2
	var projectile := combat._fire_projectile(hero, hero.global_position, enemy, 1.0, 1.0)
	if not await _capture("01-vivos"):
		return false
	hero.health.take_damage(hero.health.maximum)
	if not hero.is_queued_for_deletion() or hero.visible or hero.is_targetable() \
			or hero.collision_layer != 0 or hero.collision_mask != 0 or hero.twin_hits != 0 \
			or combat.visuals.selected != null or combat.pick_hero(hero.global_position) != null \
			or combat.check_drop(hero, hero.global_position) != ArenaCombat.Drop.UNAVAILABLE:
		return _fail("O herói precisa sair do combate, da seleção e do reposicionamento no mesmo quadro.")
	hero.health.heal(10.0)
	hero._on_depleted()
	if hero.health.current != 0.0 or hero.health.take_damage(1.0) or hero_events != [hero.spawn_id]:
		return _fail("Dano, cura ou reentrada na morte atingiram o herói.")
	projectile.advance(STEP)
	if projectile.is_queued_for_deletion():
		return _fail("O projétil lançado precisa continuar com o alvo vivo após a morte do atirador.")
	enemy.health.take_damage(enemy.health.maximum)
	enemy._on_depleted()
	if enemy.is_targetable() or enemy.visible or enemy.collision_layer != 0 \
			or enemy_events != [enemy.spawn_id] or combat.progress.enemy_kills != 1 \
			or combat.crystals.get_child_count() < 1 or combat._enemies.has(enemy):
		return _fail("O inimigo precisa sair da simulação e derrubar cristais uma vez no mesmo quadro.")
	projectile.advance(STEP)
	if not projectile.is_queued_for_deletion():
		return _fail("O projétil dirigido precisa perder o alvo no mesmo quadro da morte.")
	if effects.get_child_count() != 2 or survivor.sprite.material != null:
		return _fail("Esperadas duas representações independentes dos sobreviventes.")
	var hero_image: Sprite2D = effects.get_child(0)
	var enemy_image: Sprite2D = effects.get_child(1)
	var faint := KNIGHT.animation.frame_texture(HeroAnimation.Pose.FAINT, 0)
	if not hero_image.global_transform.is_equal_approx(hero_transform) or not hero_image.flip_h \
			or not enemy_image.global_transform.is_equal_approx(enemy_transform) or not enemy_image.flip_h \
			or hero_image.material == null or enemy_image.material != null \
			or hero_image.texture != faint \
			or (hero_image.get_child(0) as CPUParticles2D).amount != 26:
		return _fail("Transformação, orientação ou recursos do efeito divergiram.")
	await _frames(10)
	if not is_instance_valid(enemy_image) or enemy_image.self_modulate.r >= enemy_tint.r \
			or enemy_image.self_modulate.a >= enemy_tint.a \
			or (enemy_image.get_node("Shadow") as Node2D).modulate.a >= 1.0:
		return _fail("O fade deve escurecer e reduzir a opacidade do inimigo e da sombra.")
	if not await _capture("02-inicio"):
		return false
	await _frames(12)
	if is_instance_valid(enemy_image) or not is_instance_valid(hero_image):
		return _fail("Só o efeito do herói deve restar após 0,30 s.")
	await _frames(17)
	if not await _capture("03-dissolucao"):
		return false
	await _frames(48)
	if effects.get_child_count() != 0:
		return _fail("O efeito do herói precisa terminar após 0,10 s de faint e 1,30 s de dissolução.")
	if not await _capture("04-limpo"):
		return false
	arena.free()
	return true


func _frozen_frames() -> bool:
	var arena := _arena()
	var combat := arena.combat
	var effects := combat.death_effects
	effects.hero_particle_count = 0
	var hero := _hero(combat, KNIGHT, Vector2(245, 235))
	var enemy := combat.add_enemy(combat.enemy_configs[0], Vector2(395, 235))
	var framed := Sprite2D.new()
	framed.texture = KNIGHT.animation.sheet
	framed.region_enabled = true
	framed.region_rect = Rect2(3, 5, 46, 32)
	framed.hframes = 2
	framed.frame = 1
	framed.flip_v = true
	framed.position = hero.global_position
	arena.add_child(framed)
	var frame_rect := framed.get_rect()
	var atlas := AtlasTexture.new()
	atlas.atlas = enemy.sprite.texture
	atlas.region = Rect2(8, 5, 32, 40)
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = SpriteFrames.new()
	actor.sprite_frames.add_frame(&"default", hero.sprite.texture)
	actor.sprite_frames.add_frame(&"default", atlas)
	actor.frame = 1
	actor.offset = Vector2(3, -14)
	actor.flip_h = true
	actor.position = Vector2(350, 245)
	arena.add_child(actor)
	effects.play_hero(actor)
	effects.play_enemy(actor)
	actor.frame = 0
	actor.queue_free()
	effects.play_hero(framed)
	var animated_hero: Sprite2D = effects.get_child(0)
	var animated_enemy: Sprite2D = effects.get_child(1)
	var framed_hero: Sprite2D = effects.get_child(2)
	if animated_hero.texture != atlas or animated_enemy.texture != atlas \
			or animated_hero.get_rect().size != atlas.region.size or not animated_enemy.flip_h \
			or animated_hero.offset != Vector2(3, -14) or framed_hero.frame != 1 \
			or framed_hero.get_rect() != frame_rect or not framed_hero.flip_v \
			or animated_hero.material == framed_hero.material or animated_hero.get_child_count() != 0:
		return _fail("Falha ao congelar frame animado, atlas ou região com spritesheet e flip.")
	var boss := combat.add_enemy(combat.boss_config, Vector2(470, 235))
	boss.health.take_damage(boss.health.maximum)
	if effects.get_child_count() != 3 or combat.progress.enemy_kills != 1:
		return _fail("O chefe precisa manter o comportamento visual anterior e registrar a baixa.")
	arena.queue_free()
	await _frames(2)
	return not is_instance_valid(animated_hero) or _fail("O efeito sobreviveu à troca de arena.")


func _teardown() -> bool:
	var arena := _arena()
	var combat := arena.combat
	var effects := combat.death_effects
	var hero := _hero(combat, MAGE, Vector2(225, 245))
	var enemy := combat.add_enemy(combat.enemy_configs[0], Vector2(330, 260))
	hero.health.take_damage(hero.health.maximum)
	enemy.health.take_damage(enemy.health.maximum)
	paused = true
	await _frames(24)
	paused = false
	if effects.get_child_count() != 2:
		return _fail("Pausar a run precisa congelar os efeitos.")
	var results: Array[RunResult] = []
	combat.run_finished.connect(func(result: RunResult) -> void: results.append(result))
	arena.tower.health.take_damage(arena.tower.health.maximum)
	if results.size() != 1 or results[0].enemy_kills != 1 or results[0].hero_deaths != 1 \
			or results[0].crystals < 1 or combat.running:
		return _fail("O resultado e o crédito precisam resolver imediatamente durante os efeitos.")
	await _frames(2)
	if effects.get_child_count() != 0 or combat.crystals.get_child_count() != 0:
		return _fail("O fim da run precisa limpar os efeitos e absorver os cristais.")
	arena.free()
	return true


func _burst(amount: int, show_effects: bool, drop_crystals: bool) -> bool:
	var arena := _arena()
	var combat := arena.combat
	var effects := combat.death_effects
	combat.lab_mode = not drop_crystals
	effects.visible = show_effects
	var before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index in amount:
		var point := Vector2(-250 + (index % 32) * 36, -130 + floorf(index / 32.0) * 40)
		combat.add_enemy(combat.enemy_configs[index % 3], point)
	await _frames(2)
	var start := Time.get_ticks_usec()
	for enemy: CombatEnemy in combat._enemies.duplicate():
		enemy.health.take_damage(enemy.health.maximum)
	var burst_ms := (Time.get_ticks_usec() - start) / 1000.0
	var drops := combat.crystals.get_child_count()
	if effects.get_child_count() != (amount if show_effects else 0) or not combat._enemies.is_empty() \
			or (not drop_crystals and (drops != 0 or combat.progress.enemy_kills != 0)) \
			or (drop_crystals and (combat.progress.enemy_kills != amount or drops != amount)):
		return _fail("Contagem de inimigos, efeitos ou cristais divergente no lote.")
	var frame_times: Array[float] = []
	var peak_nodes := 0
	for index in 24:
		var frame_start := Time.get_ticks_usec()
		combat.advance(STEP)
		await process_frame
		if index > 0:
			frame_times.append((Time.get_ticks_usec() - frame_start) / 1000.0)
			var active := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - before
			peak_nodes = maxi(peak_nodes, active)
	if effects.get_child_count() != 0 or combat.enemies_layer.get_child_count() != 0:
		return _fail("O lote deixou sprites temporários ou inimigos na arena.")
	var mean := float(frame_times.reduce(func(total: float, sample: float) -> float: return total + sample, 0.0)) / frame_times.size()
	print("DEATH_BURST n=%d fx=%d crystals=%d drops=%d burst_ms=%.3f avg_ms=%.3f peak_ms=%.3f fps=%.1f peak_nodes=+%d" %
		[amount, int(show_effects), int(drop_crystals), drops, burst_ms, mean, frame_times.max(),
		1000.0 / maxf(mean, 0.001), peak_nodes])
	arena.free()
	return true


func _frames(count: int) -> void:
	for index in count:
		await process_frame


func _capture(phase: String) -> bool:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--death-capture")
	if index == -1:
		return true
	await process_frame
	await RenderingServer.frame_post_draw
	var path := args[index + 1].path_join(phase + ".png")
	return root.get_texture().get_image().save_png(path) == OK or _fail("Captura falhou em " + path)


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
