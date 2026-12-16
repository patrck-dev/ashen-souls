extends "res://scripts/session/ashen_game.gd"

const LEGACY := "user://ashen-souls-progress-v2.json"
const SENTINEL := "legacy save sentinel"


func _initialize() -> void:
	_check_activation.call_deferred()


func _check_activation() -> void:
	var data := ProjectSettings.globalize_path("user://").simplify_path()
	var expected := OS.get_environment("ASHEN_ACTIVATION_TEST_ROOT").replace("\\", "/").simplify_path()
	if not _expect(expected.is_absolute_path() and data.begins_with(expected.trim_suffix("/") + "/"),
			"Use a dedicated disposable test environment."):
		return
	var reopen := "--reopen" in OS.get_cmdline_user_args()
	var interface_only := "--ui-r05" in OS.get_cmdline_user_args()
	if not reopen:
		var sentinel := FileAccess.open(LEGACY, FileAccess.WRITE)
		sentinel.store_string(SENTINEL)
		sentinel.close()
	await preload("res://tests/sanctuary_test_entry.gd").play(self)
	for step in 4:
		await process_frame
	if not _expect(is_instance_valid(_home) and _home.visible and current_scene.name == &"Sanctuary"
			and TranslationServer.get_locale() == "en" and _profile._path == SoulContractProfile.GAME_PATH,
			"The default scene opens the English Sanctuary on the dedicated profile."):
		return
	if reopen:
		if _expect(_profile.cycle == 3 and _profile.ashes == 30 and _profile.hero_souls == 35
				and _profile.relic_collection().size() == 1 and FileAccess.get_file_as_string(LEGACY) == SENTINEL,
				"The next process loads both rewards and leaves the legacy sentinel unchanged."):
			print("GODOT_ACTIVATION_REOPEN_OK")
			quit()
		return
	if not _expect(_profile.shop.coins == 5 and _profile.ashes == 0 and _profile.shop.offer_count() == 2
			and _profile.relic_collection().is_empty(), "A new player receives no fixture grants."):
		return
	if interface_only:
		if DisplayServer.get_name() != "headless":
			root.mode = Window.MODE_WINDOWED
			root.borderless = true
		root.size = Vector2i(1280, 720)
	else:
		for page in ["P092_TREE", "P06_HEROES", "P112_RELIC_TAB", "P12_BESTIARY"]:
			_home.actions[StringName(page)].pressed.emit()
			var view := _interface_layer.get_child(-1)
			if not _expect(view.has_signal(&"closed") and not _home.visible, "Open " + page):
				return
			view.emit_signal(&"closed")
			await process_frame
		var before_lab := _profile.snapshot()
		_open_lab()
		var lab := _flow_host.get_child(-1) as HeroLab
		if not _expect(lab != null and lab.session_context() == ArenaCombat.Context.HERO_LAB
				and not lab.combat.allows_profile_progress(), "Hero Lab has its independent combat context."):
			return
		lab.closed.emit()
		if not _expect(_profile.snapshot() == before_lab and _home.visible, "Lab grants no profile progress."):
			return
	for depth in [2, 4]:
		if not _expect(_profile.buy(0) and _profile.prepare(704), "Purchase and persist a regular contract."):
			return
		_prepare_team()
		if not _expect(_journey.depth_index == 0 and not _arena.combat.running,
				"Every normal preparation begins at Depth I with explicit confirmation."):
			return
		_battle()
		var combat := _arena.combat
		combat.set_physics_process(false)
		combat.enemy_ai = false
		combat.hero_ai = false
		combat.tower_attack = false
		if not _expect(combat.session_context() == ArenaCombat.Context.RUN and combat.journey.depth_index == 0
				and not combat.lightweight_respawn and not combat.diagnostic_ashes
				and _arena.tower.health.diagnostic_hp_floor == 0.0,
				"Production uses normal journey rules without benchmark overrides."):
			return
		# Test-only checkpoints keep the run short.
		_journey.depth_index = depth
		_journey.horde_seconds = 239.9
		TranslationServer.set_locale("pt_BR" if interface_only and depth == 2 else "en")
		combat.advance(0.1)
		_refresh()
		if interface_only and not _expect(_encounter.get_node("%Notice").visible and _journey.active(),
				"Arrival notice uses the running boss phase without adding a pause."):
			return
		if interface_only:
			await _capture("boss-arrival-%d" % depth)
		combat.advance(_journey.boss_arrival_seconds)
		if not _expect(combat._bosses.size() == 1, "The configured boss appears."):
			return
		_refresh()
		if not _expect(_boss_hp.is_visible_in_tree() and _boss_hp.value == combat._bosses[0].health.current,
				"The global HP bar tracks the actual encounter after the arrival warning."):
			return
		var hero := combat.living_heroes()[0]
		combat._bosses[0].health.take_damage(10000.0)
		combat.advance(0.0)
		if not _expect(hero.run_xp == 10.0, "Runtime boss death grants collective XP."):
			return
		var choices := combat.soul_choices
		if depth == 2:
			_refresh()
			if not _expect(_encounter.reward.visible and _encounter.claim_button.has_focus()
					and _encounter.summary.visible, "Eligible Greater chest exposes the actual relic and one action."):
				return
			if interface_only:
				await create_timer(0.28).timeout
				await _capture("greater-chest")
			var prior := _profile.snapshot()
			_encounter.claim_button.pressed.emit()
			_encounter.claim_button.pressed.emit()
			if not _expect(not choices.confirmed_relic.is_empty() and not _encounter.reward.visible
					and not choices.claim_boss_chest(combat) and choices.total_hero_souls == 10
					and choices.offer.size() == 3 and _profile.snapshot() == prior,
					"One chest claim stages the relic, queues the cards and avoids early persistence."):
				return
			if interface_only:
				var card := choices.offer[0]
				if not _expect(choices.select(combat, card, choices.offer_id), "Pending offer resolves through the existing service."):
					return
				combat.advance(0.0)
				if not _expect(_journey.state == CombatJourney.State.TRANSITION, "Transition follows the pending cards."):
					return
				_profile._writer = func(_path: String, _document: Dictionary, _validate: Callable) -> void: pass
			_arena.tower.health.take_damage(10000.0)
			_refresh()
			var tower := _arena.tower
			var sprite := tower.get_node(^"Sprite2D") as Sprite2D
			var animation := tower.get_node(^"AnimationPlayer") as AnimationPlayer
			if not _expect(not combat.running and tower.visible and tower.collision_layer == 0
					and not animation.is_playing() and sprite.texture != null
					and sprite.texture == tower.destroyed_texture
					and sprite.get_rect().size == sprite.texture.get_size(),
					"The tower becomes visible ruins as combat stops."):
				return
			if not _expect(not _results.visible
					and is_equal_approx(tower.destruction_display.time_left, 1.0),
					"Defeat waits one second before presenting results."):
				return
			await _arena.tower.destruction_display.timeout
		_refresh()
		if interface_only and depth == 2:
			if not _expect(_results.visible and not _results.confirmed and not _results.discoveries.visible
					and _profile.ashes == 0 and _profile.relic_collection().is_empty(),
					"Failed save shows pending rewards while the profile keeps its previous state."):
				return
			await _capture("defeat-pending")
			_profile._writer = Callable()
			_results.action.pressed.emit()
			if not _expect(_results.confirmed and _results.visible, "Retry confirms results before leaving the screen."):
				return
		var cycle := _profile.cycle
		if not _expect(_settled and not _screen.visible and _results.visible and _results.confirmed
				and _journey.ending == (CombatJourney.Ending.DEFEAT if depth == 2 else CombatJourney.Ending.VICTORY),
				"Terminal result is saved and return is available."):
			return
		_refresh()
		if not _expect(_profile.cycle == cycle, "Refreshing results does not duplicate terminal credit."):
			return
		if not _expect(not choices.offer_if_ready(combat) and choices.queued_count() == 0
				and choices.offer.is_empty() and not choices.claim_boss_chest(combat),
				"No card or chest after the terminal result."):
			return
		if interface_only:
			root.size = Vector2i(1600, 900) if depth == 4 else Vector2i(1280, 720)
			await _capture("victory" if depth == 4 else "defeat")
		_results.action.pressed.emit()
		await process_frame
		if not _expect(_home.visible and not is_instance_valid(_arena), "Return to Sanctuary."):
			return
	if not _expect(_profile.cycle == 3 and _profile.ashes == 30 and _profile.hero_souls == 35
			and _profile.relic_collection().size() == 1, "Defeat and victory resources are credited exactly once."):
		return
	if interface_only:
		var loaded := SoulContractProfile.new()
		if _expect(loaded.open_game() and loaded.snapshot() == _profile.snapshot(), "Terminal credits survive reopening."):
			print("GODOT_CINEMATIC_ENCOUNTERS_OK")
			quit()
		return
	# Recovery exercises only the independent temporary profile.
	var profile_path := SoulContractProfile.GAME_PATH
	var bytes := FileAccess.get_file_as_bytes(profile_path)
	var file := FileAccess.open(profile_path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var recovered := SoulContractProfile.new()
	if not _expect(recovered.open_game() and recovered.notice == "SAVE_BACKUP_RESTORED"
			and recovered.cycle == 2, "Corrupt primary opens the previous valid backup."):
		return
	file = FileAccess.open(profile_path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	if _expect(FileAccess.get_file_as_string(LEGACY) == SENTINEL
			and not DirAccess.dir_exists_absolute(SoulContractProfile.DIRECTORY),
			"New flow leaves legacy and fixture paths untouched."):
		print("GODOT_ACTIVATION_OK")
		quit()


func _capture(name: String) -> void:
	var directory := OS.get_environment("ASHEN_BATTLE_PREVIEW_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	for step in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(name + ".png"))


func _expect(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		quit(1)
	return ok
