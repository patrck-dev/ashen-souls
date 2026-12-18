class_name SoulContractProfile
extends RefCounted

const TEAM_LIMIT := 5
const BASE_REROLL_LIMIT := 1
const SCHEMA := "p04-contracts-1"
const DIRECTORY := "user://p04-contract-fixtures"
const GAME_DIRECTORY := "user://ashen-souls-journey"
const GAME_PATH := GAME_DIRECTORY + "/profile.json"
const MASTERY_CATALOG: MasteryCatalog = preload("res://data/mastery/tree.tres")
const GlobalTree := MasteryProgress.GlobalTree
const HeroTree := MasteryProgress.HeroTree
const Bestiary := preload("res://scripts/session/bestiary.gd")
var bestiary := Bestiary.new()
var _prepared_masteries: Array[String] = []
const Relics := preload("res://scripts/session/relic_progress.gd")
const RelicRun := preload("res://scripts/session/relic_run_ledger.gd")
var in_combat := false
var _writing := false

var shop := ShopStock.new()
var mastery := MasteryProgress.new(MASTERY_CATALOG)
var recruitment := SoulRecruitment.new()
var mastery_crystals: int
var ashes: int
var hero_souls: int
var awakened_classes: Array[StringName] = []
var cycle := 1
var notice := ""
var _path: String
var _opened: bool
var _writer: Callable
var _seed: int
var _draw_state := ""
var _rerolls_used := 0
var _reroll_seed := 0
var _prepared: Array[StringName] = []
var _history: Dictionary = {}
var _primary: Dictionary = {}
var migration: Dictionary = {}
var _legacy_rarities: Array[int] = []
var _legacy_remaining_slots := 0
var _legacy_revealed := false
var _legacy_packs: Array[PackDefinition] = []
var _run_recruits: Dictionary[String, int] = {}
var _relics := Relics.new()
# Session-only slot positions; the persisted equipment list stays compact.
var _relic_slot_layout: Array[StringName] = []
var _relic_run: RelicRun
var _relic_fixture := false


static func has_isolated_root() -> bool:
	var fixture_root := OS.get_environment("ASHEN_FIXTURE_ROOT").replace("\\", "/").simplify_path()
	var data_path := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path()
	return fixture_root.is_absolute_path() and data_path.begins_with(fixture_root.trim_suffix("/") + "/")


## Os nomes fixos impedem usar um caminho de save legado ou arbitrário.
func open(fixture: String, writer := Callable()) -> bool:
	if _opened or not OS.is_debug_build() or fixture not in ["default", "stock", "test", "leveling",
			"global", "hero-souls", "migration", "relics", "relic-playtest", "bestiary"]:
		return false
	if not has_isolated_root():
		notice = "P04_ISOLATION"
		return false
	var directory := DIRECTORY.path_join(fixture)
	return _open_at(directory.path_join("profile.json"), fixture, writer)


func open_game() -> bool:
	if not _open_at(GAME_PATH, "", Callable()):
		return false
	if not _reveal_existing_reservations():
		_opened = false
		return false
	return true


## Reset only the current game profile. Archives are never read automatically.
static func reset_game_save() -> Error:
	var archive := "%s.reinicio-%d-%d" % [GAME_PATH, int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	var backup := GAME_PATH + ".bak"
	var moved_backup := false
	# Move the fallback first: until the primary is moved, the old game can still load.
	if FileAccess.file_exists(backup):
		var error := DirAccess.rename_absolute(backup, archive + ".bak")
		if error != OK:
			return error
		moved_backup = true
	if FileAccess.file_exists(GAME_PATH):
		var error := DirAccess.rename_absolute(GAME_PATH, archive)
		if error != OK:
			if moved_backup:
				var rollback := DirAccess.rename_absolute(archive + ".bak", backup)
				if rollback != OK:
					push_error("Save reset: backup retained at " + archive + ".bak")
			return error
	return OK


func _open_at(path: String, fixture: String, writer: Callable) -> bool:
	if _opened:
		return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		notice = "P04_INVALID_PROFILE"
		return false
	_path = path
	_relic_fixture = fixture == "relics"
	mastery.restore_isolated([], [])
	_writer = writer
	var primary := FileAccess.file_exists(_path)
	var backup := FileAccess.file_exists(_path + ".bak")
	_primary = ProgressSave.read_document(_path)
	if not _primary.is_empty() and (_primary.get("schema") != SCHEMA \
			or _primary.get("version") != ProgressSave.VERSION):
		notice = "P04_INVALID_PROFILE"
		return false
	if primary or backup:
		if not _restore(_primary):
			if not _restore(ProgressSave.read_document(_path + ".bak")):
				notice = "P04_INVALID_PROFILE"
				return false
			notice = "SAVE_BACKUP_RESTORED"
	elif fixture in ["stock", "global"]:
		mastery_crystals = 1000
		ashes = 7955
	elif fixture == "bestiary":
		bestiary.totals["mushroom_monster"] = Bestiary.DEFAULT_MILESTONE - 1
	elif fixture == "relic-playtest":
		ashes = 1950
	elif fixture == "hero-souls":
		hero_souls = 553
		for config in SoulRecruitment.CATALOG.classes:
			awakened_classes.append(config.id)
	_opened = true
	return true


func discovered(id: StringName) -> bool:
	if id in awakened_classes:
		return true
	var source: Dictionary = migration.get("source", {})
	if _history.has(String(id)) and (_legacy_remaining_slots == 0 or _legacy_revealed):
		return true
	var collection: Dictionary = source.get("collection", {})
	for key: String in collection:
		if key.get_slice("/", 0) == String(id):
			return true
	for index in source.get("opened", []):
		var drawn: String = source.drawn[int(index)]
		if drawn == String(id) or (drawn == "tank" and id == &"guardian"):
			return true
	return false


func track_run_recruit(unit: CombatUnit) -> void:
	if in_combat and unit is CombatHero and unit.summoner_id == 0:
		var id := String(unit.loadout.hero_class.id)
		_run_recruits[id] = int(_run_recruits.get(id, 0)) + 1


func leave_run() -> void:
	_run_recruits.clear()
	_relic_run = null
	_prepared_masteries.clear()
	in_combat = false


func relic_collection() -> Array[StringName]:
	return _relics.collection()


func equipped_relics() -> Array[StringName]:
	return _relics.equipment()


func relic_capacity() -> int:
	return mastery.global_tree.relic_capacity()


func set_relic_equipment(ids: Array) -> bool:
	if not _opened or _writing or in_combat or _relic_run != null:
		return false
	var previous := snapshot()
	if not _relics.set_equipment(ids, relic_capacity()):
		return false
	return ids == previous.relics.equipped or _commit(previous)


## Reconcile the visual slot layout with the authoritative equipped IDs.
func relic_slots() -> Array[StringName]:
	var equipped := equipped_relics()
	var capacity := relic_capacity()
	if _relic_slot_layout.size() != 4:
		_relic_slot_layout.assign([&"", &"", &"", &""])
	for index in 4:
		if index >= capacity or _relic_slot_layout[index] not in equipped:
			_relic_slot_layout[index] = &""
	for id in equipped:
		if id not in _relic_slot_layout:
			var index := _relic_slot_layout.find(&"")
			if index >= 0 and index < capacity:
				_relic_slot_layout[index] = id
	return _relic_slot_layout.duplicate()


## Commit the compact list using the existing validation and atomic save path.
func set_relic_slots(slots: Array[StringName]) -> bool:
	if slots.size() != 4:
		return false
	var ids: Array[StringName] = []
	var capacity := relic_capacity()
	for index in 4:
		if slots[index] == &"":
			continue
		if index >= capacity:
			return false
		ids.append(slots[index])
	if not set_relic_equipment(ids):
		return false
	_relic_slot_layout.assign(slots)
	return true


func prepared_relics() -> Array[StringName]:
	if _relic_run != null:
		return _relic_run.equipment()
	var empty: Array[StringName] = []
	empty.make_read_only()
	return empty


func bind_relic_chests(combat: ArenaCombat) -> void:
	if _opened and in_combat and _relic_run != null and combat.journey != null and combat.soul_choices != null:
		combat.soul_choices.relic_chests = _relic_run


func stage_relic_fixture_chest(journey: CombatJourney, context: ArenaCombat.Context,
		rng: RandomNumberGenerator = null) -> Dictionary:
	if not _relic_fixture or not in_combat or _relic_run == null:
		return {}
	return _relic_run.stage(journey, context, rng)


func confirm_relic_fixture_chest(journey: CombatJourney, context: ArenaCombat.Context) -> bool:
	return _relic_fixture and in_combat and _relic_run != null and _relic_run.confirm(journey, context)


func cancel_relic_fixture_chest(chest_id: int) -> void:
	if _relic_fixture and in_combat and _relic_run != null:
		_relic_run.cancel(chest_id)


func can_recruit() -> bool:
	return shop.reservation_count() < TEAM_LIMIT


func buy(slot: int) -> bool:
	if not _opened or in_combat or _writing or not can_recruit():
		return false
	var previous := snapshot()
	if not shop.buy(slot):
		return false
	var seed_value := _reroll_seed if _rerolls_used > 0 and _prepared.is_empty() else randi()
	if not _stage_contracts(seed_value):
		_restore(previous)
		notice = "P04_INVALID_PROFILE"
		return false
	return _commit(previous)


func reroll_limit() -> int:
	return BASE_REROLL_LIMIT


func rerolls_remaining() -> int:
	return reroll_limit() - _rerolls_used


func can_reroll() -> bool:
	if rerolls_remaining() <= 0:
		return false
	for slot in shop.offer_count():
		if shop.state(slot) in [ShopStock.OfferState.AVAILABLE, ShopStock.OfferState.UNAFFORDABLE]:
			return true
	return false


func reroll() -> bool:
	if not _opened or in_combat or _writing or not can_reroll():
		return false
	var previous := snapshot()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not shop.reroll(rng):
		return false
	_rerolls_used += 1
	_reroll_seed = rng.randi()
	if not _prepared.is_empty():
		rng.seed = _reroll_seed
		_draw_state = str(rng.state)
	return _commit(previous)


func _reveal_existing_reservations() -> bool:
	if _prepared.size() == shop.reservation_count():
		return true
	var previous := snapshot()
	if not _stage_contracts(randi()):
		notice = "P04_INVALID_PROFILE"
		return false
	return _commit(previous)


func buy_upgrade(id: StringName) -> bool:
	if not _opened or in_combat or _writing or not mastery.global_tree.available(id):
		return false
	if id in GlobalTree.RELIC_SLOTS and _relic_run != null:
		return false
	var cost: int = GlobalTree.NODES[id][0]
	if cost <= 0 or ashes < cost:
		return false
	var previous := snapshot()
	var purchases := mastery.global_tree.purchases.duplicate()
	purchases.append(id)
	if not mastery.restore_isolated(mastery.global_tree.legacy, purchases):
		return false
	ashes -= cost
	shop.apply_mastery(mastery)
	return _commit(previous)


func hero_upgrade_available(id: StringName) -> bool:
	return HeroTree.NODES.has(id) and id not in mastery.acquired() and id not in mastery.hero_purchases \
		and HeroTree.NODES[id][0] in awakened_classes \
		and HeroTree.prerequisites_met(id, mastery.acquired(), mastery.hero_purchases)


func buy_hero_upgrade(id: StringName) -> bool:
	if not _opened or in_combat or _writing or not hero_upgrade_available(id):
		return false
	var cost: int = HeroTree.NODES[id][2]
	if hero_souls < cost:
		return false
	var previous := snapshot()
	mastery.hero_purchases.append(id)
	hero_souls -= cost
	return _commit(previous)


func prepare(seed_value: int) -> bool:
	if not _opened or in_combat or _writing or shop.reservation_count() == 0:
		return false
	var previous := snapshot()
	bestiary.reconcile()
	if bestiary.unlocked != previous.bestiary.unlocked and not _commit(previous):
		return false
	if not _prepare_contracts(seed_value):
		return false
	if _relic_run == null:
		_relic_run = RelicRun.new(_relics, cycle, _seed)
		_prepared_masteries = bestiary.unlocked.duplicate()
	return true


func _prepare_contracts(seed_value: int) -> bool:
	var previous := snapshot()
	if not _stage_contracts(seed_value):
		return false
	if _prepared.size() != previous.prepared.size() or _legacy_revealed != previous.legacy_revealed:
		return _commit(previous)
	return true


func _stage_contracts(seed_value: int) -> bool:
	if _prepared.size() == shop.reservation_count():
		_legacy_revealed = _legacy_remaining_slots > 0
		return true
	if ProgressSave.number(seed_value, 4294967295) < 0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if _prepared.is_empty() else _seed
	if not _draw_state.is_empty():
		rng.state = int(_draw_state)
	var staged: Array[StringName] = []
	var reservations := shop.reservations()
	var legacy_start := mini(_prepared.size(), _legacy_remaining_slots)
	var legacy_draws: Array[HeroLoadout] = []
	if legacy_start < _legacy_remaining_slots:
		var pack_rng := rng
		if not _prepared.is_empty() and _draw_state.is_empty():
			pack_rng.seed = hash([_seed, _prepared.size()])
		var bonuses: Dictionary[PackDefinition.Type, int] = {
			PackDefinition.Type.COMMON: mastery.effect(MasteryUpgrade.Effect.COMMON_TIER),
			PackDefinition.Type.RARE: mastery.effect(MasteryUpgrade.Effect.RARE_TIER),
			PackDefinition.Type.EPIC: mastery.effect(MasteryUpgrade.Effect.EPIC_TIER),
		}
		var old_packs: Array[PackDefinition] = []
		for slot in range(legacy_start, _legacy_remaining_slots):
			old_packs.append(_legacy_packs[reservations[slot].type])
		legacy_draws = SoulRecruitment.CATALOG.draw_for_packs(
			rng.seed if _prepared.is_empty() else _seed,
			old_packs, bonuses, pack_rng)
		if legacy_draws.size() != _legacy_remaining_slots - legacy_start:
			return false
		for setup in legacy_draws:
			staged.append(setup.hero_class.id)
	for index in range(_prepared.size() + legacy_draws.size(), reservations.size()):
		var setup := recruitment.draw(int(reservations[index].type) + 1, rng)
		if setup == null or mastery.effective_hero(setup).resolved_profile() == null:
			return false
		staged.append(setup.hero_class.id)
	if _prepared.is_empty():
		_seed = seed_value
	_draw_state = str(rng.state)
	for id in staged:
		_history[String(id)] = int(_history.get(String(id), 0)) + 1
	for setup in legacy_draws:
		_legacy_rarities.append(int(setup.rarity))
	_prepared.append_array(staged)
	_legacy_revealed = _legacy_remaining_slots > 0
	return true


func team() -> Array[HeroLoadout]:
	var lineup: Array[HeroLoadout] = []
	if _prepared.size() != shop.reservation_count():
		return lineup
	for index in _prepared.size():
		var setup := recruitment.loadout_for(_prepared[index])
		if index < _legacy_rarities.size():
			setup.rarity = _legacy_rarities[index] as HeroLoadout.Rarity
		lineup.append(mastery.effective_hero(setup))
	return lineup


func has_valid_team(lineup: Array[HeroLoadout]) -> bool:
	if lineup.is_empty() or lineup.size() > TEAM_LIMIT:
		return false
	for setup in lineup:
		if setup.resolved_profile() == null:
			return false
	return true


func prepared_monster_masteries() -> Array[String]:
	return _prepared_masteries.duplicate()


func configure_arena(arena: AshenArena) -> bool:
	var lineup := team()
	if not has_valid_team(lineup) or lineup.size() > arena.get_hero_spawn_points().size():
		return false
	var reposition := mastery.resolve_reposition(ArenaCombat.REPOSITION_INTERVAL)
	if not reposition.errors.is_empty() or not mastery.apply_tower(arena.tower, true):
		return false
	arena.combat.capture_isolated_bestiary = arena.combat.journey != null
	arena.combat.starting_team = lineup
	arena.combat.spawn_seed = _seed
	arena.combat.reposition_interval = reposition.values[&"ATTRIBUTE.reposition_interval"]
	in_combat = true
	return true


func finish(completed_cycle: int, journey: CombatJourney, choices: SoulChoices = null,
		progression: HeroProgression = null, species_kills: Dictionary = {}) -> bool:
	if not _opened or journey.state != CombatJourney.State.ENDED or journey.ending == CombatJourney.Ending.NONE \
			or completed_cycle != cycle or _prepared.is_empty() \
			or _prepared.size() != shop.reservation_count():
		return false
	if choices != null and not choices.closed:
		return false
	var previous := snapshot()
	if not bestiary.consolidate(species_kills):
		return false
	if _relic_run != null:
		var receipt := _relic_run.confirmed_receipt()
		if not receipt.is_empty() and not _relics.apply_confirmed(receipt, completed_cycle):
			_restore(previous)
			return false
	for id: String in _run_recruits:
		_history[id] = int(_history.get(id, 0)) + _run_recruits[id]
	if choices != null:
		ashes += choices.total_ashes
		hero_souls += choices.total_hero_souls
	if progression != null:
		for id in progression.awakenings:
			if not awakened_classes.has(id):
				awakened_classes.append(id)
	shop.consume_reservations()
	shop.refill_coins()
	shop.renew_offers()
	_prepared.clear()
	_legacy_rarities.clear()
	_legacy_remaining_slots = 0
	_legacy_revealed = false
	_legacy_packs.clear()
	_seed = 0
	_draw_state = ""
	_rerolls_used = 0
	_reroll_seed = 0
	cycle += 1
	var committed := _commit(previous)
	if committed:
		leave_run()
	return committed


func snapshot() -> Dictionary:
	return {
		"version": ProgressSave.VERSION, "schema": SCHEMA, "cycle": cycle,
		"coins": shop.coins, "bought": shop.purchased_slots(),
		"rerolls_used": _rerolls_used, "reroll_seed": _reroll_seed, "rerolled_offers": shop.rerolled_offers(),
		"mastery": mastery_crystals, "acquired": mastery.global_tree.legacy.duplicate(),
		"global_purchases": mastery.global_tree.purchases.duplicate(),
		"hero_purchases": mastery.hero_purchases.duplicate(),
		"seed": _seed, "draw_state": _draw_state, "prepared": _prepared.duplicate(),
		"history": _history.duplicate(), "ashes": ashes, "hero_souls": hero_souls,
		"awakened": awakened_classes.duplicate(),
		"migration": migration.duplicate(true), "legacy_rarities": _legacy_rarities.duplicate(),
		"legacy_slots": _legacy_remaining_slots,
		"legacy_revealed": _legacy_revealed,
		"relics": _relics.snapshot(),
		"bestiary": bestiary.snapshot(),
	}


func _commit(previous: Dictionary) -> bool:
	_writing = true
	var committed := _store_candidate(previous)
	_writing = false
	return committed


func _store_candidate(previous: Dictionary) -> bool:
	var candidate := snapshot()
	if ProgressSave.read_document(_path) == _primary:
		var validate := _restore.bind(false)
		if _writer.is_valid():
			_writer.call(_path, candidate, validate)
		else:
			ProgressSave.store(_path, candidate, true, validate)
		# Como na P01, o snapshot confirmado em disco resolve uma resposta de escrita ambígua.
		var confirmed := ProgressSave.read_document(_path)
		if validate.call(confirmed) and confirmed == JSON.parse_string(JSON.stringify(candidate)):
			_primary = confirmed
			notice = ""
			return true
	_restore(previous)
	notice = "SAVE_PROGRESS_FAILED"
	return false


func _restore(payload: Dictionary, apply := true) -> bool:
	if payload.get("schema") != SCHEMA or payload.get("version") != ProgressSave.VERSION:
		return false
	var new_cycle := ProgressSave.number(payload.get("cycle"))
	var crystals := ProgressSave.number(payload.get("mastery"))
	var restored_ashes := ProgressSave.number(payload.get("ashes", 0))
	var restored_souls := ProgressSave.number(payload.get("hero_souls", 0))
	var saved_awakened: Variant = payload.get("awakened", [])
	if not saved_awakened is Array:
		return false
	var restored_awakened: Array[StringName] = []
	for id in saved_awakened:
		if not (id is String or id is StringName) or SoulRecruitment.CATALOG.find_class(id) == null \
				or restored_awakened.has(StringName(id)):
			return false
		restored_awakened.append(StringName(id))
	var seed_value := ProgressSave.number(payload.get("seed"), 4294967295)
	var state: Variant = payload.get("draw_state")
	if new_cycle < 1 or crystals < 0 or restored_ashes < 0 or restored_souls < 0 \
			or seed_value < 0 or not state is String:
		return false
	for field in ["acquired", "bought", "prepared"]:
		if not payload.get(field) is Array:
			return false
	var learned := MasteryProgress.new(MASTERY_CATALOG)
	var purchases: Variant = payload.get("global_purchases", [])
	if not purchases is Array or not learned.restore_isolated(payload.acquired, purchases):
		return false
	var restored_relics := Relics.new()
	if not restored_relics.restore(payload.get("relics", restored_relics.snapshot()),
			learned.global_tree.relic_capacity(), new_cycle, _relic_fixture):
		return false
	var individual: Variant = payload.get("hero_purchases", [])
	if not individual is Array:
		return false
	for id in individual:
		if not (id is String or id is StringName) or not HeroTree.NODES.has(id) \
				or id in payload.acquired or id in learned.hero_purchases \
				or HeroTree.NODES[id][0] not in restored_awakened \
				or not HeroTree.prerequisites_met(id, payload.acquired, learned.hero_purchases):
			return false
		learned.hero_purchases.append(id)
	var stock := ShopStock.new()
	stock.apply_mastery(learned)
	var rerolls := ProgressSave.number(payload.get("rerolls_used", 0), reroll_limit())
	var reroll_seed := ProgressSave.number(payload.get("reroll_seed", 0), 4294967295)
	var rerolled: Variant = payload.get("rerolled_offers", {})
	if rerolls < 0 or reroll_seed < 0 or not rerolled is Dictionary \
			or (rerolls == 0 and (not rerolled.is_empty() or reroll_seed != 0)) \
			or (rerolls > 0 and rerolled.is_empty()) or not stock.restore_rerolled_offers(rerolled):
		return false
	for value in payload.bought:
		if not stock.buy(ProgressSave.number(value)):
			return false
	if stock.coins != ProgressSave.number(payload.get("coins")) or payload.prepared.size() > stock.reservation_count():
		return false
	var history: Variant = payload.get("history")
	if not history is Dictionary:
		return false
	var restored_history: Dictionary[String, int] = {}
	for id in history:
		if not (id is String or id is StringName) or SoulRecruitment.CATALOG.find_class(id) == null \
				or ProgressSave.number(history[id]) <= 0:
			return false
		restored_history[String(id)] = int(history[id])
	var prepared: Array[StringName] = []
	var receipt: Variant = payload.get("migration", {})
	var old_slots := ProgressSave.number(payload.get("legacy_slots", 0), stock.reservation_count())
	var saved_rarities: Variant = payload.get("legacy_rarities", [])
	var revealed: Variant = payload.get("legacy_revealed", false)
	if old_slots < 0 or not receipt is Dictionary or not saved_rarities is Array \
			or saved_rarities.size() != mini(old_slots, payload.prepared.size()) or not revealed is bool \
			or (revealed and (old_slots == 0 or payload.prepared.size() < old_slots)):
		return false
	if not receipt.is_empty():
		if receipt.get("version") != 1 or not receipt.get("source") is Dictionary \
				or not receipt.get("credits") is Dictionary or not receipt.get("sha256") is String \
				or receipt.sha256.length() != 64:
			return false
		var origin: Dictionary = receipt.source
		if not origin.get("bought") is Array or (not origin.has("schema") \
				and (not origin.get("opened") is Array or not origin.get("drawn") is Array \
				or (origin.has("rarities") and (not origin.rarities is Array or origin.rarities.size() != origin.drawn.size())))):
			return false
		if old_slots != (origin.bought.size() if new_cycle == int(origin.get("run_id", 1)) and not origin.has("schema") else 0):
			return false
	elif old_slots != 0:
		return false
	var restored_rarities: Array[int] = []
	var old_packs: Array[PackDefinition] = []
	if old_slots > 0:
		var rules: Variant = receipt.get("pack_rules", [])
		if not rules is Array or rules.size() != ShopStock.PACK_DEFINITIONS.size():
			return false
		for pack in ShopStock.PACK_DEFINITIONS:
			var definition := pack.with_draw_rules(rules[pack.type])
			if definition == null:
				return false
			old_packs.append(definition)
	var pending_counts: Dictionary[String, int] = {}
	var reservations := stock.reservations()
	for index in payload.prepared.size():
		var id: Variant = payload.prepared[index]
		if not (id is String or id is StringName):
			return false
		var config := SoulRecruitment.CATALOG.find_class(id)
		if config == null:
			return false
		if index < old_slots:
			var rarity := int(saved_rarities[index]) if saved_rarities[index] == -1 else ProgressSave.number(saved_rarities[index], 2)
			var had_legacy_variant: bool = index in receipt.source.opened and index < receipt.source.drawn.size() \
				and (not receipt.source.has("rarities") or receipt.source.rarities[index] == -1)
			if rarity == -1 and (saved_rarities[index] != -1 or not had_legacy_variant):
				return false
			if rarity >= 0 and not old_packs[reservations[index].type].allows(config.id, rarity):
				return false
			restored_rarities.append(rarity)
		elif config.tier != int(reservations[index].type) + 1:
			return false
		var key := String(id)
		pending_counts[key] = pending_counts.get(key, 0) + 1
		if restored_history.get(key, 0) < pending_counts[key]:
			return false
		prepared.append(config.id)
	if prepared.is_empty():
		if old_slots == 0 and (not state.is_empty() or seed_value != 0):
			return false
	elif not state.is_valid_int() and (old_slots == 0 or not state.is_empty()):
		return false
	var restored_bestiary := Bestiary.new()
	var source: Dictionary = receipt.get("source", {})
	var historical := {"version": 1, "totals": source.get("species_totals", {}), "unlocked": []}
	if not restored_bestiary.restore(payload.get("bestiary", historical)):
		return false
	if apply:
		bestiary = restored_bestiary
		shop = stock
		mastery = learned
		mastery_crystals = crystals
		ashes = restored_ashes
		hero_souls = restored_souls
		awakened_classes = restored_awakened
		cycle = new_cycle
		_seed = seed_value
		_draw_state = state
		_rerolls_used = rerolls
		_reroll_seed = reroll_seed
		_prepared = prepared
		_history = restored_history
		migration = receipt.duplicate(true)
		_legacy_remaining_slots = old_slots
		_legacy_rarities = restored_rarities
		_legacy_revealed = revealed
		_legacy_packs = old_packs
		_relics = restored_relics
	return true
