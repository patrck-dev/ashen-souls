extends SceneTree

const SESSION := preload("res://scenes/session.tscn")
const CATALOG := preload("res://data/enemies/species_catalog.tres")

enum Fault { NONE, BEFORE_WRITE, AFTER_WRITE }

var _fault := Fault.NONE
var _writes: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_migration(2) or not _check_migration(3) or not await _check_terminal() \
		or not _check_abandon_and_crash() or not _check_recovery():
		quit(1)
		return
	print("GODOT_TERMINAL_SAVE_OK")
	quit()


func _fixture_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _new_session(fixture_id: String) -> GameSession:
	var game: GameSession = SESSION.instantiate()
	assert(game.enable_transaction_test_profile(fixture_id, _write_fixture))
	return game


func _read(game: GameSession) -> Dictionary:
	return ProgressSave.read(game.save_path, ProgressSave.TEST_VERSION)


func _write_fixture(path: String, snapshot: Dictionary, validate: Callable) -> Error:
	_writes += 1
	if _fault == Fault.BEFORE_WRITE:
		return ERR_CANT_CREATE
	var error := ProgressSave.store(path, snapshot, true, validate)
	return ERR_FILE_CANT_WRITE if error == OK and _fault == Fault.AFTER_WRITE else error


func _legacy(version: int) -> Dictionary:
	var snapshot := {"version": version, "shop_layout": 1, "mastery": 19,
		"coins": 2, "acquired": [], "bought": [0], "drawn": ["knight"],
		"opened": [0], "seed": 704, "run_id": 9, "best_level": 2}
	if version == 3:
		var ids: Array[String] = []
		for upgrade: MasteryUpgrade in GameSession.MASTERY_CATALOG.upgrades:
			ids.append(String(upgrade.id))
		snapshot.acquired = ids
		snapshot.coins = 14
		snapshot.bought = [1, 0]
		snapshot.drawn = ["knight", "mage"]
		snapshot.opened = [0, 1]
		snapshot.rarities = [0, 0]
		snapshot.draw_state = "875124"
		snapshot.collection = {"knight/0": 4, "mage/0": 1}
		snapshot.unread = ["mage/0"]
		snapshot.run_discoveries = ["mage/0"]
	return snapshot


func _check_migration(version: int) -> bool:
	var id := _fixture_id()
	var game := _new_session(id)
	var legacy := _legacy(version)
	assert(ProgressSave.store(game.save_path, legacy) == OK)
	root.add_child(game)
	assert(game.mastery_crystals == 19 and game.prepared_pack_count() == legacy.drawn.size())
	assert(game.migrate_test_profile())
	var migrated := _read(game)
	var expected := legacy.duplicate(true)
	expected.version = 4
	expected.species_totals = {}
	expected.terminal_receipt = {}
	assert(migrated == JSON.parse_string(JSON.stringify(expected)))
	assert(ProgressSave.read(game.save_path).is_empty())
	var bytes := FileAccess.get_file_as_string(game.save_path)
	assert(game.migrate_test_profile() and FileAccess.get_file_as_string(game.save_path) == bytes)
	assert(ProgressSave.read(game.save_path + ".pre-v4").version == version)
	game.free()
	game = _new_session(id)
	root.add_child(game)
	assert(game.mastery_crystals == 19 and game.revealed_pack(0).hero_class.id == &"knight")
	if version == 3:
		assert(game.mastery.acquired().size() == legacy.acquired.size() and game.shop.purchased_slots() == [1, 0])
		assert(game.revealed_pack(1).hero_class.id == &"mage" and game.collection.counts["knight/0"] == 4)
		var full := migrated.duplicate(true)
		for species in CATALOG.lightweight_pool + CATALOG.planned_bosses:
			full.species_totals[String(species.id)] = 2147483647
		full.terminal_receipt = {"cycle": 8, "attempt": _fixture_id(), "outcome": int(RunProgress.Outcome.VICTORY)}
		assert(game._restore_snapshot(full, false))
		var size := JSON.stringify(full, "\t").to_utf8_buffer().size()
		assert(size < ProgressSave.MAX_FILE_BYTES)
		print("TERMINAL_FIXTURE_BYTES=", size)
		for bad in [-1, 2147483648, "1", 1.25]:
			var invalid := full.duplicate(true)
			invalid.species_totals["bone_spider"] = bad
			assert(not game._restore_snapshot(invalid, false))
		full.species_totals["provisional_skeleton_boss"] = 1
		assert(not game._restore_snapshot(full, false))
	game.free()
	return true


func _launch(game: GameSession, reserve: bool = true) -> void:
	if reserve:
		assert(game.buy_offer(0))
	assert(game.start_preparation(704))
	for index in game.prepared_pack_count():
		if not game.revealed_pack(index):
			assert(game.open_pack(index))
	assert(game.launch_combat())
	game.arena.combat.set_physics_process(false)


func _kill_common(game: GameSession) -> void:
	var combat := game.arena.combat
	var center := game.arena.tower.global_position + Vector2(170, 0)
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], center)
	assert(enemy != null and enemy.take_damage(999) > 0.0)


func _boss(game: GameSession) -> void:
	var combat := game.arena.combat
	var boss := combat.add_boss(game.arena.tower.global_position + Vector2(250, 0))
	combat.progress.boss_spawn_id = boss.spawn_id
	assert(boss.health.take_damage(999))


func _check_terminal() -> bool:
	var id := _fixture_id()
	var game := _new_session(id)
	root.add_child(game)
	_launch(game)
	var path := game.save_path
	var before := FileAccess.get_file_as_string(path)
	_kill_common(game)
	_boss(game)
	_fault = Fault.BEFORE_WRITE
	await process_frame
	assert(game.result.outcome == RunProgress.Outcome.VICTORY and game.has_pending_terminal_save())
	assert(game.mastery_crystals == 0 and game.result.mastery_awarded == 0)
	assert(FileAccess.get_file_as_string(path) == before)
	var candidate := game._pending_terminal.duplicate(true)
	var writes_before := _writes
	game._on_run_finished(game.result, game.arena)
	game.return_to_menu()
	assert(game.has_pending_terminal_save() and _writes == writes_before + 1)
	assert(game._pending_terminal == candidate and not game.buy_offer(0))
	assert(FileAccess.get_file_as_string(path) == before)
	# Falha real na criação do temporário em diretório descartável.
	_fault = Fault.NONE
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	assert(DirAccess.make_dir_absolute(temporary) == OK)
	assert(not game.retry_terminal_save() and FileAccess.get_file_as_string(path) == before)
	assert(DirAccess.remove_absolute(temporary) == OK)
	# Falha na publicação do backup, preservando o principal e o backup anterior.
	assert(DirAccess.rename_absolute(path + ".bak", path + ".bak.saved") == OK)
	assert(DirAccess.make_dir_absolute(path + ".bak") == OK)
	assert(not game.retry_terminal_save() and FileAccess.get_file_as_string(path) == before)
	assert(DirAccess.remove_absolute(path + ".bak") == OK)
	assert(DirAccess.rename_absolute(path + ".bak.saved", path + ".bak") == OK)
	assert(game.retry_terminal_save() and not game.retry_terminal_save())
	var win := _read(game)
	assert(win == JSON.parse_string(JSON.stringify(candidate)))
	assert(win.mastery == game.result.mastery_points and game.result.crystals == 2)
	assert(win.species_totals.size() == 1 and win.species_totals.get("bone_spider") == 1 and win.run_id == 2)
	var amount := game.mastery_crystals
	game._on_run_finished(game.result, game.arena)
	assert(game.mastery_crystals == amount and _read(game) == win)
	game.return_to_menu()
	assert(game.run_id == 2 and game.shop.coins == game.shop.max_coins)
	_launch(game)
	_kill_common(game)
	_boss(game)
	_fault = Fault.AFTER_WRITE
	game.arena.tower.health.take_damage(999)
	await game.arena.tower.destruction_display.timeout
	await process_frame
	_fault = Fault.NONE
	var defeat := _read(game)
	assert(game.result.outcome == RunProgress.Outcome.DEFEAT and not game.has_pending_terminal_save())
	assert(defeat.mastery == win.mastery + game.result.mastery_points)
	assert(defeat.species_totals.size() == 1 and defeat.species_totals.get("bone_spider") == 2 and defeat.run_id == 3)
	assert(defeat.terminal_receipt.attempt != win.terminal_receipt.attempt)
	assert(defeat.terminal_receipt.outcome == int(RunProgress.Outcome.DEFEAT))
	game.free()
	game = _new_session(id)
	root.add_child(game)
	assert(game.run_id == 3 and game.mastery_crystals == defeat.mastery)
	assert(not game.retry_terminal_save() and _read(game) == defeat)
	game.open_hero_lab()
	game.hero_lab.combat.arena.tower.health.take_damage(999)
	game._close_hero_lab()
	assert(_read(game) == defeat)
	_launch(game)
	_kill_common(game)
	game.arena.tower.health.take_damage(999)
	await game.arena.tower.destruction_display.timeout
	var ordinary := _read(game)
	assert(ordinary.species_totals.size() == 1 and ordinary.species_totals.get("bone_spider") == 3 and ordinary.mastery > defeat.mastery)
	game.return_to_menu()
	_launch(game)
	var before_diagnostic := _read(game)
	game.arena.combat._session_context = ArenaCombat.Context.DIAGNOSTIC
	_kill_common(game)
	game.arena.tower.health.take_damage(999)
	await game.arena.tower.destruction_display.timeout
	assert(game.result.context == ArenaCombat.Context.DIAGNOSTIC and not game.has_pending_terminal_save())
	assert(_read(game) == before_diagnostic and game.mastery_crystals == before_diagnostic.mastery)
	game.free()
	return true


func _check_abandon_and_crash() -> bool:
	var id := _fixture_id()
	var game := _new_session(id)
	assert(ProgressSave.store(game.save_path, _legacy(3)) == OK)
	root.add_child(game)
	_launch(game, false)
	var before := _read(game)
	_kill_common(game)
	game.free()
	game = _new_session(id)
	root.add_child(game)
	assert(_read(game) == before and game.mastery_crystals == 19 and game.prepared_pack_count() == 2)
	_launch(game, false)
	_kill_common(game)
	paused = true
	game.abandon_run()
	paused = false
	var abandoned := _read(game)
	assert(abandoned.mastery == 19 and abandoned.species_totals.is_empty() and abandoned.bought.is_empty())
	assert(abandoned.run_id == before.run_id + 1 and abandoned.coins == game.shop.max_coins)
	game.free()
	return true


func _check_recovery() -> bool:
	var id := _fixture_id()
	var game := _new_session(id)
	var path := game.save_path
	assert(ProgressSave.store(path + ".bak", _legacy(3)) == OK)
	var bad := FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("{invalid")
	bad.close()
	root.add_child(game)
	assert(game.mastery_crystals == 19 and not game.save_notice.is_empty())
	assert(game.migrate_test_profile())
	assert(ProgressSave.read(path + ".bak").mastery == 19 and _read(game).version == 4)
	var valid := FileAccess.get_file_as_string(path)
	var invalid := _read(game)
	invalid.species_totals["provisional_skeleton_boss"] = 1
	assert(ProgressSave.store(path, invalid, true, game._restore_snapshot.bind(false)) == ERR_INVALID_DATA)
	assert(FileAccess.get_file_as_string(path) == valid and ProgressSave.read(path + ".bak").mastery == 19)
	game.free()
	var unknown := _legacy(3)
	unknown.version = 99
	assert(ProgressSave.store(path, unknown, false) == OK)
	game = _new_session(id)
	root.add_child(game)
	assert(game.mastery_crystals == 19 and game._save_suspended)
	assert(not game.migrate_test_profile() and not game._save())
	assert(ProgressSave.read_document(path).version == 99 and ProgressSave.read(path + ".bak").mastery == 19)
	game.free()
	var invalid_id := _fixture_id()
	game = _new_session(invalid_id)
	assert(ProgressSave.store(game.save_path, {"version": 3}) == OK)
	root.add_child(game)
	assert(game._save_suspended and not game.save_notice.is_empty() and not game.buy_offer(0))
	assert(_read(game).size() == 1 and _read(game).get("version") == 3)
	game.free()
	id = _fixture_id()
	game = _new_session(id)
	path = game.save_path
	assert(ProgressSave.store(path + ".bak", _legacy(3)) == OK)
	assert(DirAccess.make_dir_absolute(path) == OK)
	root.add_child(game)
	assert(game.mastery_crystals == 19 and not game.migrate_test_profile())
	assert(ProgressSave.read(path + ".bak").mastery == 19)
	assert(DirAccess.remove_absolute(path) == OK)
	assert(game.migrate_test_profile() and _read(game).mastery == 19)
	game.free()
	return true

