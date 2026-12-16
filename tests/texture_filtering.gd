extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160), Vector2i(2560, 1080), Vector2i(3440, 1440),
	Vector2i(1537, 861)]
const STEP := 1.0 / 60.0
const SWATCH_REGION := Rect2i(3, 3, 12, 8)

var _graphical := DisplayServer.get_name() != "headless"
var _captures := OS.get_environment("ASHEN_FILTER_CAPTURES")


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = false
	root.size = SIZES[0]
	await process_frame
	if not _check(root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR,
			"O viewport raiz deve usar Linear."):
		return
	for lab in [false, true]:
		if not await _matrix(lab):
			return
	if _graphical and "--measure-load" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		for lab in [false, true]:
			if not await _measure(lab):
				return
	print("GODOT_TEXTURE_FILTERING_OK")
	quit()


func _matrix(lab: bool) -> bool:
	var game := _new_game()
	var combat := _start(game, lab)
	var arena := combat.arena
	var hero := combat._heroes[0]
	var enemy := combat.lightweight_enemies.spawn_diagnostic(Vector2(420, 260), null, combat._next_spawn_id)
	hero.animation_player.play_timed_action(false, 24.0, 0.0, false, false)
	enemy.visual_sprite().rotation = deg_to_rad(3.0)
	combat.crystals.drop_at(Vector2(420, 334), 1, 1)
	combat.death_effects.manual_hero_clock = true
	combat.death_effects.play_hero(hero.sprite)
	combat.death_effects.advance_heroes(STEP * 18)
	var death: Sprite2D = combat.death_effects.get_child(0)
	death.position += Vector2(-58, 93)
	var swatch := _swatch_texture()
	var sample := Sprite2D.new()
	sample.centered = false
	sample.position = Vector2(354.25, 330.25)
	sample.z_index = 90
	sample.texture = swatch
	arena.get_node("Heroes").add_child(sample)
	var ui := CanvasLayer.new()
	arena.add_child(ui)
	var ui_sample := TextureRect.new()
	ui_sample.texture = swatch
	ui_sample.position = Vector2(632, 580)
	ui_sample.size = Vector2(15, 10)
	ui.add_child(ui_sample)
	if not _verify_inheritance(game) or not _verify_atlases(game):
		return false
	for resolution in SIZES:
		root.size = resolution
		await process_frame
		await process_frame
		if _graphical and not await _rendered(lab, resolution, sample, ui_sample):
			return false
	game.free()
	await process_frame
	return true


func _verify_inheritance(game: GameSession) -> bool:
	for item: CanvasItem in game.find_children("*", "CanvasItem", true, false):
		if not _check(item.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE,
				"Override de filtragem em %s." % item.get_path()):
			return false
	return true


func _verify_atlases(game: GameSession) -> bool:
	for hero in game.pack_pool.classes:
		var portrait := hero.texture as AtlasTexture
		if not _check(portrait != null and portrait.filter_clip, "Recorte do retrato %s." % hero.id):
			return false
		var animation := hero.animation
		animation.prepare()
		for pose in [HeroAnimation.Pose.IDLE, HeroAnimation.Pose.RUN, HeroAnimation.Pose.HIT,
				HeroAnimation.Pose.FAINT, HeroAnimation.Pose.BASIC, HeroAnimation.Pose.SKILL]:
			if not _check(animation.frame_texture(pose, 0).filter_clip, "Recorte da animação %s." % hero.id):
				return false
	for upgrade in game.mastery.catalog.upgrades:
		if upgrade.icon is AtlasTexture and not _check(upgrade.icon.filter_clip, "Recorte do ícone %s." % upgrade.id):
			return false
	return true


func _new_game() -> GameSession:
	var game: GameSession = SESSION.instantiate()
	game.save_path = ""
	root.add_child(game)
	return game


func _start(game: GameSession, lab: bool) -> ArenaCombat:
	if lab:
		game.open_hero_lab()
		game.hero_lab.demo()
		game.hero_lab.set_paused(true)
		return game.hero_lab.combat
	game.buy_offer(0)
	game.start_preparation(704)
	game.open_pack(0)
	game.launch_combat()
	game.arena.combat.set_physics_process(false)
	return game.arena.combat


func _swatch_texture() -> AtlasTexture:
	var pixels := Image.create_empty(18, 14, false, Image.FORMAT_RGBA8)
	pixels.fill(Color.RED)
	for x in range(SWATCH_REGION.position.x, SWATCH_REGION.end.x):
		pixels.fill_rect(Rect2i(x, SWATCH_REGION.position.y, 1, SWATCH_REGION.size.y),
			Color.BLUE if x % 2 else Color.GREEN)
	var frame := AtlasTexture.new()
	frame.atlas = ImageTexture.create_from_image(pixels)
	frame.region = Rect2(SWATCH_REGION)
	frame.filter_clip = true
	return frame


func _rendered(lab: bool, resolution: Vector2i, sample: Sprite2D, ui: TextureRect) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _check(image.get_size() == resolution, "A captura não corresponde à resolução."):
		return false
	for item: CanvasItem in [sample, ui]:
		var transform := root.get_final_transform() * item.get_global_transform_with_canvas()
		var size := ui.size if item == ui else Vector2(SWATCH_REGION.size)
		var bounds := transform * Rect2(Vector2.ZERO, size)
		var from := Vector2i((bounds.position - Vector2(0.5, 0.5)).ceil())
		var until := Vector2i((bounds.end - Vector2(0.5, 0.5)).ceil())
		var mixed := 0
		for x in range(from.x, until.x):
			for y in range(from.y, until.y):
				var pixel := image.get_pixel(x, y)
				if not _check(pixel.r < 0.01, "Vazamento entre regiões do atlas em %s (%d, %d) %s." %
						[resolution, x, y, pixel]):
					return false
				if pixel.g > 0.01 and pixel.b > 0.01:
					mixed += 1
		if not _check(mixed > 0, "A amostragem renderizada deve ser Linear em %s." % resolution):
			return false
	if not _captures.is_empty():
		var label := "lab" if lab else "run"
		var name := "%s-linear-%dx%d.png" % [label, resolution.x, resolution.y]
		if not _check(image.save_png(_captures.path_join(name)) == OK, name):
			return false
	return true


func _measure(lab: bool) -> bool:
	root.size = SIZES[2]
	await process_frame
	var game := _new_game()
	var combat := _start(game, lab)
	combat.spawn_enabled = false
	combat.arena.tower.health.damage_enabled = false
	for hero in combat._heroes:
		hero.health.damage_enabled = false
	var origin := combat.arena.tower.global_position
	for index in range(combat.lightweight_enemies.count(), 200):
		var point := origin + Vector2(44 * (index % 20) - 420, 23 * floori(index / 20.0) - 240)
		var stats := combat.lightweight_enemies.profile.duplicate() as EnemyStats
		stats.max_hp = 999
		combat.lightweight_enemies.spawn_diagnostic(point, stats, combat._next_spawn_id)
	var samples: Array[float] = []
	var last := 0
	for index in 140:
		await process_frame
		combat.advance(STEP)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if index >= 20:
			samples.append((now - last) / 1000.0)
		last = now
	var elapsed := 0.0
	for sample in samples:
		elapsed += sample
	var average := elapsed / samples.size()
	samples.sort()
	print("LINEAR PERF %s %s n=%d fps=%.1f avg=%.2fms p95=%.2fms" % [
		"lab" if lab else "run", root.size, combat.lightweight_enemies.count(),
		1000.0 / average, average, samples[floori(samples.size() * 0.95)]])
	var valid := _check(combat.lightweight_enemies.count() == 200, "Carga de 200 inimigos.")
	game.free()
	await process_frame
	return valid


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
