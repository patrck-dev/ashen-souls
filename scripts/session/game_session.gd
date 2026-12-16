class_name GameSession
extends Node

signal changed

enum Phase { MENU, PREPARATION, COMBAT, RESULTS }

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const MASTERY_CATALOG: MasteryCatalog = preload("res://data/mastery/tree.tres")
const ENEMY_CATALOG: EnemySpeciesCatalog = preload("res://data/enemies/species_catalog.tres")

@export var pack_pool: PackPool
@export var save_path: String = "user://ashen-souls-progress-v2.json"

var phase: Phase = Phase.MENU
var seed_value: int
var mastery_crystals: int
var mastery := MasteryProgress.new(MASTERY_CATALOG)
var save_notice: String
var shop := ShopStock.new()
var opened_count: int
var arena: AshenArena
var hero_lab: HeroLab
var result: RunResult
var best_level: int
var run_id: int = 1
var opening_index: int = -1
var collection := HeroCollection.new()

var _run_discoveries: Array[String] = []

var _pack_contents: Array[HeroLoadout] = []
var _revealed: Array[HeroLoadout] = []
var _seed_source: RandomNumberGenerator = RandomNumberGenerator.new()
var _save_suspended: bool
var _legacy_save: String
var _draw_state: String
var _test_profile_path: String
var _test_writer: Callable
var _eligible_species: Dictionary[String, bool] = {}
var _species_totals: Dictionary = {}
var _terminal_receipt: Dictionary = {}
var _attempt_id: String
var _pending_terminal: Dictionary = {}


## Ativação explícita para fixtures debug, antes de anexar a sessão à árvore.
func enable_transaction_test_profile(fixture_id: String, writer: Callable = Callable()) -> bool:
	if is_inside_tree() or not OS.is_debug_build() or not _valid_attempt_id(fixture_id) \
		or "--p01-3-test" not in OS.get_cmdline_user_args() \
		or "--studio-validate" in OS.get_cmdline_user_args():
		return false
	var directory := "user://p01-3-fixtures".path_join(fixture_id)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	_test_profile_path = directory.path_join("profile.json")
	save_path = _test_profile_path
	_test_writer = writer
	for species in ENEMY_CATALOG.lightweight_pool + ENEMY_CATALOG.planned_bosses:
		if species.bestiary_eligible:
			_eligible_species[String(species.id)] = true
	return true


func _ready() -> void:
	_seed_source.randomize()
	var smoke := "--studio-validate" in OS.get_cmdline_user_args()
	if smoke:
		save_path = ""
		_validate_startup.call_deferred()
	else:
		_load_progress()
	changed.emit()


func buy_offer(slot: int) -> bool:
	if phase != Phase.MENU:
		return false
	var previous := _snapshot()
	if not shop.buy(slot):
		return false
	if not _save():
		_restore_snapshot(previous)
		changed.emit()
		return false
	changed.emit()
	return true


func restart_progress() -> bool:
	if phase != Phase.MENU or not _test_profile_path.is_empty():
		return false
	var fresh_shop := ShopStock.new()
	var snapshot := {"version": ProgressSave.VERSION, "shop_layout": 1, "coins": fresh_shop.coins, "mastery": 0,
		"acquired": [], "bought": [], "drawn": [], "opened": [], "seed": 0}
	if not save_path.is_empty() and ProgressSave.restart(save_path, snapshot) != OK:
		save_notice = "SAVE_RESTART_FAILED"
		changed.emit()
		return false
	_restore_snapshot(snapshot)
	_save_suspended = false
	_legacy_save = ""
	save_notice = ""
	changed.emit()
	return true


func buy_upgrade(id: StringName) -> bool:
	if phase != Phase.MENU or _save_suspended:
		return false
	var previous := _snapshot()
	var cost := mastery.acquire(id, mastery_crystals)
	if cost == 0:
		return false
	mastery_crystals -= cost
	shop.apply_mastery(mastery)
	if not _save():
		_restore_snapshot(previous)
		save_notice = "SAVE_PURCHASE_FAILED"
		changed.emit()
		return false
	save_notice = ""
	changed.emit()
	return true


func prepared_pack_count() -> int:
	return _pack_contents.size()


## O argumento opcional permite repetir uma run a partir dos testes.
func start_preparation(replay_seed: int = -1) -> bool:
	var count := shop.reservation_count()
	if phase != Phase.MENU or count == 0:
		return false

	var previous := _snapshot()
	if count != prepared_pack_count():
		var selected_seed := seed_value
		if _pack_contents.is_empty():
			selected_seed = replay_seed if replay_seed >= 0 else _seed_source.randi()
		var rng := RandomNumberGenerator.new()
		rng.seed = selected_seed
		if not _draw_state.is_empty():
			rng.state = int(_draw_state)
		elif prepared_pack_count() > 0:
			# Saves antigos guardavam os resultados, mas não a posição do gerador.
			rng.seed = hash([selected_seed, prepared_pack_count()])
		var remaining: Array[PackDefinition] = shop.reservations().slice(prepared_pack_count())
		var contents := pack_pool.draw_for_packs(selected_seed, remaining, _tier_bonuses(), rng)
		if contents.size() != remaining.size():
			return false
		_pack_contents.append_array(contents)
		_draw_state = str(rng.state)
		seed_value = selected_seed
		_revealed.resize(count)

	if not _save():
		_restore_snapshot(previous)
		changed.emit()
		return false
	arena = ARENA.instantiate()
	arena.auto_start = false
	add_child(arena)
	arena.combat.spawn_seed = seed_value
	arena.set_combat_hud(false)
	phase = Phase.PREPARATION
	changed.emit()
	return true


func revealed_pack(index: int) -> HeroLoadout:
	if index < 0 or index >= _revealed.size():
		return null
	return _revealed[index]


func open_pack(index: int, animate: bool = false) -> bool:
	if phase != Phase.PREPARATION or opening_index != -1 or index < 0 or index >= _pack_contents.size():
		return false
	if _revealed[index] != null:
		return false
	var previous := _snapshot()
	var setup := _pack_contents[index]
	_revealed[index] = setup
	opened_count += 1
	if collection.record(setup):
		_run_discoveries.append(HeroCollection.key_for(setup.hero_class.id, setup.rarity))
	if not _save():
		_restore_snapshot(previous)
		changed.emit()
		return false
	if animate:
		opening_index = index
	changed.emit()
	return true


func finish_opening(index: int) -> void:
	if index == opening_index and index >= 0:
		opening_index = -1
		changed.emit()


func consult_hero(id: StringName) -> void:
	if phase != Phase.MENU:
		return
	var previous := collection.unread.duplicate()
	if collection.mark_read(id) and not _save():
		collection.unread = previous
	changed.emit()


func launch_combat() -> bool:
	if phase != Phase.PREPARATION or opening_index != -1 or opened_count != prepared_pack_count():
		return false
	if not _test_profile_path.is_empty():
		_attempt_id = Crypto.new().generate_random_bytes(16).hex_encode()
		if not _valid_attempt_id(_attempt_id):
			return false
	if not _configure_run():
		changed.emit()
		return false
	shop.consume_reservations()
	phase = Phase.COMBAT
	arena.combat.run_finished.connect(_on_run_finished.bind(arena), CONNECT_ONE_SHOT)
	var smoke := "--studio-validate" in OS.get_cmdline_user_args()
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC if smoke else ArenaCombat.Context.RUN)
	arena.set_combat_hud(true)
	changed.emit()
	return true


func _configure_run() -> bool:
	var team: Array[HeroLoadout] = []
	for setup in _revealed:
		if setup == null:
			save_notice = "COMBAT_INVALID_ATTRIBUTES"
			return false
		var effective := mastery.effective_hero(setup)
		if effective.resolved_profile() == null or effective.max_hp <= 0.0:
			save_notice = "COMBAT_INVALID_ATTRIBUTES"
			return false
		team.append(effective)
	var reposition := mastery.resolve_reposition(ArenaCombat.REPOSITION_INTERVAL)
	if not reposition.errors.is_empty() or not mastery.apply_tower(arena.tower, true):
		save_notice = "COMBAT_INVALID_ATTRIBUTES"
		return false
	arena.combat.starting_team = team
	arena.combat.reposition_interval = reposition.values[&"ATTRIBUTE.reposition_interval"]
	if save_notice == "COMBAT_INVALID_ATTRIBUTES":
		save_notice = ""
	return true


func open_hero_lab() -> void:
	if phase != Phase.MENU or hero_lab != null or not OS.is_debug_build():
		return
	hero_lab = HeroLab.new()
	hero_lab.classes = pack_pool.classes
	hero_lab.mastery = MasteryProgress.new(MASTERY_CATALOG)
	hero_lab.mastery.restore_acquired(mastery.acquired())
	hero_lab.closed.connect(_close_hero_lab)
	$SessionUI.hide()
	$SessionUI/Menu.hide()
	add_child(hero_lab)


func _close_hero_lab() -> void:
	remove_child(hero_lab)
	hero_lab.queue_free()
	hero_lab = null
	$SessionUI.show()
	changed.emit()


func starting_hp_for(setup: HeroLoadout) -> int:
	if not setup:
		return 0
	return int(mastery.effective_hero(setup).max_hp)


func starting_attack_for(setup: HeroLoadout) -> int:
	if not setup:
		return 0
	return roundi(mastery.effective_hero(setup).attack_damage)


func _tier_bonuses() -> Dictionary[PackDefinition.Type, int]:
	return {
		PackDefinition.Type.COMMON: mastery.effect(MasteryUpgrade.Effect.COMMON_TIER),
		PackDefinition.Type.RARE: mastery.effect(MasteryUpgrade.Effect.RARE_TIER),
		PackDefinition.Type.EPIC: mastery.effect(MasteryUpgrade.Effect.EPIC_TIER),
	}


func return_to_menu() -> void:
	if opening_index != -1 or (phase != Phase.PREPARATION and phase != Phase.RESULTS):
		return
	if not _pending_terminal.is_empty() and not retry_terminal_save():
		return
	_return_to_shop(phase == Phase.RESULTS)


func abandon_run() -> void:
	if phase != Phase.COMBAT or not get_tree().paused or arena.tower.showing_destruction():
		return
	shop.refill_coins()
	_return_to_shop(true)
	_save_and_notify()


func _return_to_shop(renew: bool) -> void:
	remove_child(arena)
	arena.queue_free()
	arena = null
	if renew:
		run_id += 1
		_run_discoveries.clear()
		shop.renew_offers()
		seed_value = 0
		_draw_state = ""
		_pack_contents.clear()
		_revealed.clear()
		opened_count = 0
		result = null
		_attempt_id = ""
	phase = Phase.MENU
	changed.emit()


func _on_run_finished(snapshot: RunResult, source: AshenArena) -> void:
	if snapshot.outcome == RunProgress.Outcome.DEFEAT and source.tower.showing_destruction():
		await source.tower.destruction_display.timeout
	if phase != Phase.COMBAT or not is_instance_valid(source) or source != arena:
		return
	phase = Phase.RESULTS
	arena.set_combat_hud(false)
	result = snapshot
	snapshot.run_id = run_id
	snapshot.new_record = snapshot.level > best_level
	snapshot.discoveries = _run_discoveries.duplicate()
	if not _test_profile_path.is_empty():
		if snapshot.context == ArenaCombat.Context.RUN:
			_prepare_terminal_save(snapshot)
		else:
			changed.emit()
		return
	best_level = maxi(best_level, snapshot.level)
	shop.refill_coins()
	snapshot.mastery_awarded = snapshot.mastery_points
	mastery_crystals += snapshot.mastery_awarded
	_save_and_notify()


func _prepare_terminal_save(terminal: RunResult) -> void:
	var candidate := _snapshot()
	candidate.mastery += terminal.mastery_points
	candidate.best_level = maxi(best_level, terminal.level)
	candidate.terminal_receipt = {"cycle": run_id, "attempt": _attempt_id, "outcome": int(terminal.outcome)}
	_pending_terminal = candidate
	for species_id: StringName in terminal.species_kills:
		var key := String(species_id)
		var delta := terminal.species_kills[species_id]
		if not _eligible_species.has(key) or delta <= 0:
			save_notice = "SAVE_INVALID_RESULT"
			_save_suspended = true
			changed.emit()
			return
		candidate.species_totals[key] = int(_species_totals.get(key, 0)) + delta
	retry_terminal_save()


func retry_terminal_save() -> bool:
	if phase != Phase.RESULTS or _pending_terminal.is_empty():
		return false
	var candidate := _pending_terminal
	var current := ProgressSave.read(_test_profile_path, ProgressSave.TEST_VERSION)
	if not _matches_snapshot(current, candidate):
		var newer_cycle := _restore_snapshot(current, false) and ProgressSave.number(current.get("run_id", 1)) > run_id
		if newer_cycle or not _write_test_snapshot(candidate):
			save_notice = "SAVE_PENDING_RETRY"
			changed.emit()
			return false
	result.mastery_awarded = int(candidate.mastery) - mastery_crystals
	mastery_crystals = candidate.mastery
	best_level = candidate.best_level
	_species_totals = candidate.species_totals
	_terminal_receipt = candidate.terminal_receipt
	shop.refill_coins()
	_pending_terminal = {}
	save_notice = ""
	changed.emit()
	return true


func has_pending_terminal_save() -> bool:
	return not _pending_terminal.is_empty()


func _matches_snapshot(current: Dictionary, candidate: Dictionary) -> bool:
	return _restore_snapshot(current, false) and current == JSON.parse_string(JSON.stringify(candidate))


func _write_test_snapshot(candidate: Dictionary) -> bool:
	if _save_suspended or save_path != _test_profile_path or not _restore_snapshot(candidate, false):
		return false
	if _has_unsupported_test_version():
		return false
	if not _legacy_save.is_empty():
		var archive := _test_profile_path + ".pre-v4"
		if not FileAccess.file_exists(archive) and DirAccess.copy_absolute(_legacy_save, archive) != OK:
			return false
	var validate := _restore_snapshot.bind(false)
	if _test_writer.is_valid():
		_test_writer.call(_test_profile_path, candidate.duplicate(true), validate)
	else:
		ProgressSave.store(_test_profile_path, candidate, true, validate)
	# Mesmo se o escritor reportar erro, o arquivo confirmado é a fonte de verdade.
	var confirmed := _matches_snapshot(ProgressSave.read(_test_profile_path, ProgressSave.TEST_VERSION), candidate)
	if confirmed:
		_legacy_save = ""
	return confirmed


func _has_unsupported_test_version() -> bool:
	var primary := ProgressSave.read_document(_test_profile_path)
	return primary.has("version") and ProgressSave.number(primary.version) not in [2, ProgressSave.VERSION, ProgressSave.TEST_VERSION]


func migrate_test_profile() -> bool:
	if phase != Phase.MENU or _test_profile_path.is_empty():
		return false
	if _legacy_save.is_empty():
		var current := ProgressSave.read(_test_profile_path, ProgressSave.TEST_VERSION)
		return current.get("version") == ProgressSave.TEST_VERSION and _restore_snapshot(current, false)
	var candidate := ProgressSave.read(_legacy_save)
	if not _restore_snapshot(candidate, false):
		return false
	candidate.version = ProgressSave.TEST_VERSION
	candidate.run_id = candidate.get("run_id", 1)
	candidate.species_totals = {}
	candidate.terminal_receipt = {}
	return _write_test_snapshot(candidate)


func _snapshot() -> Dictionary:
	var snapshot := {
		"version": ProgressSave.VERSION, "shop_layout": 1, "mastery": mastery_crystals, "acquired": mastery.acquired(),
		"coins": shop.coins, "bought": shop.purchased_slots(), "seed": seed_value, "draw_state": _draw_state,
		"drawn": [], "opened": [], "rarities": [],
		"collection": collection.counts, "unread": collection.unread, "best_level": best_level,
		"run_id": run_id, "run_discoveries": _run_discoveries,
	}
	if phase == Phase.RESULTS:
		# O próximo início já é a loja renovada. A simulação em curso fica fora do save.
		snapshot.coins = shop.max_coins
		snapshot.bought = []
		snapshot.seed = 0
		snapshot.draw_state = ""
		snapshot.run_id = run_id + 1
		snapshot.run_discoveries = []
	else:
		for index in _pack_contents.size():
			snapshot.drawn.append(String(_pack_contents[index].hero_class.id))
			snapshot.rarities.append(int(_pack_contents[index].rarity))
			if _revealed[index]:
				snapshot.opened.append(index)
	if not _test_profile_path.is_empty():
		snapshot.version = ProgressSave.TEST_VERSION
		snapshot.species_totals = _species_totals
		snapshot.terminal_receipt = _terminal_receipt
	return snapshot.duplicate(true)


func _save_and_notify() -> void:
	_save()
	changed.emit()


func _save() -> bool:
	if not _test_profile_path.is_empty():
		if _pending_terminal.is_empty() and _write_test_snapshot(_snapshot()):
			save_notice = ""
			return true
		save_notice = "SAVE_PROFILE_TEST_FAILED"
		return false
	if save_path.is_empty() or _save_suspended:
		return true
	if not _legacy_save.is_empty():
		var archive := save_path + ".pre-v3"
		if not FileAccess.file_exists(archive) and DirAccess.copy_absolute(_legacy_save, archive) != OK:
			save_notice = "SAVE_BACKUP_FAILED"
			return false
		_legacy_save = ""
	if ProgressSave.store(save_path, _snapshot()) == OK:
		save_notice = ""
		return true
	save_notice = "SAVE_PROGRESS_FAILED"
	return false


func _load_progress() -> void:
	if not _test_profile_path.is_empty():
		save_path = _test_profile_path
	if save_path.is_empty():
		return
	var primary_exists := FileAccess.file_exists(save_path)
	var test_profile := not _test_profile_path.is_empty()
	var max_version := ProgressSave.TEST_VERSION if test_profile else ProgressSave.VERSION
	var primary := ProgressSave.read(save_path, max_version) if primary_exists else {}
	if _restore_snapshot(primary):
		if primary.version < max_version:
			_legacy_save = save_path
		return
	var backup_path := save_path + ".bak"
	var backup := ProgressSave.read(backup_path, max_version)
	if _restore_snapshot(backup):
		if backup.version < max_version:
			_legacy_save = backup_path
		_save_suspended = primary_exists and (not test_profile or _has_unsupported_test_version())
		save_notice = "SAVE_BACKUP_MEMORY" if _save_suspended else "SAVE_BACKUP_RESTORED"
	elif primary_exists or FileAccess.file_exists(backup_path):
		save_notice = "SAVE_INVALID_PROFILE"
		_save_suspended = true


func _restore_snapshot(snapshot: Dictionary, apply: bool = true) -> bool:
	var version := ProgressSave.number(snapshot.get("version"))
	var totals: Dictionary = {}
	var receipt: Dictionary = {}
	if version == ProgressSave.TEST_VERSION and not _test_profile_path.is_empty():
		if not _valid_test_metadata(snapshot):
			return false
		totals = snapshot.species_totals
		receipt = snapshot.terminal_receipt
	elif version not in [2, ProgressSave.VERSION]:
		return false
	var crystals := ProgressSave.number(snapshot.get("mastery"))
	var coins := ProgressSave.number(snapshot.get("coins"))
	var saved_seed := ProgressSave.number(snapshot.get("seed"), 4294967295)
	var state: Variant = snapshot.get("draw_state", "")
	if not state is String or (not state.is_empty() and not state.is_valid_int()):
		return false
	if crystals < 0 or coins < 0 or saved_seed < 0:
		return false
	for field in ["acquired", "bought", "drawn", "opened"]:
		if not snapshot.get(field) is Array:
			return false
	var restored_mastery := MasteryProgress.new(MASTERY_CATALOG)
	if not restored_mastery.restore_acquired(snapshot.acquired):
		return false
	var layout := ProgressSave.number(snapshot.get("shop_layout", 0), 1)
	if layout < 0:
		return false
	var restored_shop := ShopStock.new()
	restored_shop.apply_mastery(restored_mastery)
	for slot in snapshot.bought:
		var index := ProgressSave.number(slot)
		if layout == 0:
			# A03 reservava os índices 2 e 3 para Rare e Epic antes de liberá-los.
			const LEGACY_SLOTS := [0, 1, 2, 5, 3, 4, 6, 7, 8, 9]
			if index < 0 or index >= LEGACY_SLOTS.size():
				return false
			index = LEGACY_SLOTS[index]
		if not restored_shop.buy(index):
			return false
	if restored_shop.coins != coins or snapshot.drawn.size() > restored_shop.reservation_count():
		return false

	var legacy := not snapshot.has("rarities")
	if not legacy and (not snapshot.rarities is Array or snapshot.rarities.size() != snapshot.drawn.size()):
		return false
	var reservations := restored_shop.reservations()
	var opened_indices: Array[int] = []
	for value in snapshot.opened:
		var opened_slot := ProgressSave.number(value)
		if opened_slot < 0 or opened_slot >= snapshot.drawn.size() or opened_indices.has(opened_slot):
			return false
		opened_indices.append(opened_slot)
	var legacy_draw: Array[HeroLoadout] = []
	var contents: Array[HeroLoadout] = []
	for index in snapshot.drawn.size():
		var id: Variant = snapshot.drawn[index]
		if not id is String:
			return false
		# Preserva a mesma reserva e normaliza o ID na próxima gravação.
		var class_id := &"guardian" if id == "tank" else StringName(id)
		var config := pack_pool.find_class(class_id)
		if not config:
			return false
		var setup := HeroLoadout.new()
		setup.hero_class = config
		var opened := opened_indices.has(index)
		if legacy and not opened:
			if legacy_draw.is_empty():
				legacy_draw = pack_pool.draw_for_packs(saved_seed, reservations)
			if legacy_draw.size() != reservations.size():
				return false
			setup = legacy_draw[index]
		elif not legacy:
			var value: Variant = snapshot.rarities[index]
			if value == -1 and opened:
				pass # Abertura legada já entregue antes da matriz.
			else:
				var rarity := ProgressSave.number(value, 2)
				if not reservations[index].allows(config.id, rarity):
					return false
				setup.rarity = rarity as HeroLoadout.Rarity
		contents.append(setup)
	var revealed: Array[HeroLoadout] = []
	revealed.resize(contents.size())
	for index in opened_indices:
		revealed[index] = contents[index]

	var restored_collection := HeroCollection.new()
	if not restored_collection.restore(snapshot.get("collection", {}), snapshot.get("unread", []), pack_pool):
		return false
	var restored_run := ProgressSave.number(snapshot.get("run_id", 1))
	var restored_record := ProgressSave.number(snapshot.get("best_level", 0))
	var new_variants: Variant = snapshot.get("run_discoveries", [])
	if restored_run <= 0 or restored_record < 0 or not new_variants is Array:
		return false
	var discoveries: Array[String] = []
	for key: Variant in new_variants:
		if not key is String or not restored_collection.counts.has(key) or discoveries.has(key):
			return false
		discoveries.append(key)
	if not snapshot.has("collection"):
		for index in opened_indices:
			restored_collection.record(contents[index])

	if not apply:
		return true
	_species_totals = totals.duplicate()
	_terminal_receipt = receipt.duplicate()
	collection = restored_collection
	run_id = restored_run
	best_level = restored_record
	_run_discoveries = discoveries
	mastery = restored_mastery
	mastery_crystals = crystals
	shop = restored_shop
	seed_value = saved_seed
	_draw_state = state
	_pack_contents = contents
	_revealed = revealed
	opened_count = snapshot.opened.size()
	return true


func _valid_test_metadata(snapshot: Dictionary) -> bool:
	if not snapshot.get("species_totals") is Dictionary or not snapshot.get("terminal_receipt") is Dictionary:
		return false
	for key: Variant in snapshot.species_totals:
		if not _eligible_species.has(key) or ProgressSave.number(snapshot.species_totals[key]) <= 0:
			return false
	var receipt: Dictionary = snapshot.terminal_receipt
	if receipt.is_empty():
		return snapshot.species_totals.is_empty()
	var cycle := ProgressSave.number(receipt.get("cycle"))
	var next_cycle := ProgressSave.number(snapshot.get("run_id"))
	var outcome := ProgressSave.number(receipt.get("outcome"))
	return cycle > 0 and cycle < next_cycle and _valid_attempt_id(receipt.get("attempt")) \
		and outcome in [RunProgress.Outcome.VICTORY, RunProgress.Outcome.DEFEAT]


func _valid_attempt_id(value: Variant) -> bool:
	if not value is String or value.length() != 32:
		return false
	for character: String in value:
		if not character in "0123456789abcdef":
			return false
	return true


func _validate_startup() -> void:
	if OS.is_debug_build():
		open_hero_lab()
		if not is_instance_valid(hero_lab) or not hero_lab.combat.running:
			push_error("O Hero Lab não inicializou na build de desenvolvimento.")
			return
		_close_hero_lab()
	if not buy_offer(0) or not start_preparation() or arena.combat.running:
		push_error("A sessão não iniciou na preparação.")
		return
	for index: int in range(prepared_pack_count()):
		if not open_pack(index):
			push_error("Um pacote do smoke não abriu.")
			return
	if (
		launch_combat() and arena.combat.running and arena.camera.is_current()
		and arena.tower.health.is_alive() and arena.combat.heroes_layer.get_child_count() == prepared_pack_count()
	):
		print("GODOT_SMOKE_OK")
	else:
		push_error("A câmera, a torre ou o time não inicializou.")
