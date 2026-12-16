extends "res://tools/playtest_p04.gd"

## Deterministic input policy for the normal P04 runtime, driven by Godot physics frames.
const SEED := 704
const Card := SoulChoices.Card
const State := CombatJourney.State
const MID_GLOBALS := [&"capacity_1", &"capacity_2", &"capacity_3", &"offer_1", &"offer_2",
	&"tower_hp", &"tower_atk", &"tower_atk_spd", &"heroes_hp", &"heroes_atk",
	&"combat_mastery", &"soul_attunement", &"relic_slot_2"]
const PROFILES := ["early", "mid", "late"]
const INITIAL_SLOTS := [[0], [0, 2, 3], [0, 1, 3, 5, 7]]
const LOADOUTS := [[], [&"heart_of_the_phoenix", &"ashen_lantern"],
	[&"ancient_grimoire", &"astral_prism", &"ashen_lantern", &"demon_hunters_sigil"]]
const MAJOR_PASSIVES := [Card.SOUL_GROWTH, Card.VANGUARD, Card.FORTIFICATION,
	Card.VITALITY, Card.BATTLE_TEMPO, Card.WARRIORS_MIGHT, Card.ARCANE_MASTERY, Card.SACRED_REPAIRS]
const RECOVERY_CARDS := [Card.TOWER_RESTORATION, Card.DIVINE_HEALING, Card.SACRED_GROUND]

var _profile_index := 0
var _seed := SEED
var _depth_rows: Array[Dictionary] = []
var _recruited_source_ids: Dictionary[int, bool] = {}
var _recruited: Array[String] = []
var _choices: Array[String] = []
var _bosses_seen: Array[Dictionary] = []
var _credited_healing := 0.0
var _hero_damage_to_bosses := 0.0
var _boss_index := -1
var _chest_count := 0
var _shop_spent := 0
var _started_at := 0


func _open_slice() -> void:
	_started_at = Time.get_ticks_msec()
	super()
	if not is_instance_valid(_screen) or not SoulContractProfile.has_isolated_root():
		quit(1)
		return
	if Engine.physics_ticks_per_second != 60:
		_fail("The sample requires the normal 60 Hz physics ticks.")
		return
	var sample_name := OS.get_environment("ASHEN_BALANCE_PROFILE")
	var demon_fixture := sample_name == "demon"
	_profile_index = 2 if demon_fixture else PROFILES.find(sample_name)
	if _profile_index < 0:
		_fail("ASHEN_BALANCE_PROFILE must be early, mid, late or demon.")
		return
	_near_demon_lord = demon_fixture
	var seed_override := OS.get_environment("ASHEN_BALANCE_SEED")
	if not seed_override.is_empty():
		if not seed_override.is_valid_int() or seed_override.to_int() < 0 or seed_override.to_int() > 4294967295:
			_fail("ASHEN_BALANCE_SEED must be an unsigned 32-bit integer.")
			return
		_seed = seed_override.to_int()
	var increment_override := OS.get_environment("ASHEN_BALANCE_INCREMENT").to_int()
	if increment_override > 0:
		_soul_bar_increment = increment_override
	root.get_node("SettingsManager").preview_locale("en")
	root.size = Vector2i(1280, 720)
	await process_frame
	if not _configure_profile():
		return
	_prepare_team()
	_battle()
	if not is_instance_valid(_arena) or not _arena.combat.running:
		_fail("Prepared team could not start the real P04 arena.")
		return
	var combat := _arena.combat
	if demon_fixture and not _prepare_demon_checkpoint(combat):
		return
	var team := PackedStringArray()
	for item: CombatHero in combat.living_heroes():
		_track_hero(item)
		var config := item.loadout.hero_class
		team.append("%s T%d Lv%d" % [config.id, config.tier, item.run_level])
	combat.unit_added.connect(_inspect_unit)
	combat.enemy_died.connect(_inspect_kill)
	combat.lightweight_enemies.enemy_added.connect(_inspect_spawn)
	var balance := _profile.ashes
	var souls := _profile.hero_souls
	print("P143_START ", JSON.stringify({"profile": sample_name, "seed": combat.spawn_seed,
		"cycle": _profile.cycle,
		"fixed_fps": 60, "team": team, "initial_positions": combat.living_heroes().map(func(h: CombatHero) -> String:
			return str(h.global_position)), "coins_before": _profile.shop.coins + _shop_spent,
		"coins_spent": _shop_spent, "contracts": INITIAL_SLOTS[_profile_index],
		"first_soul_threshold": combat.soul_choices.threshold, "base_soul_increment": _soul_bar_increment,
		"checkpoint": "Depth V, last 5 s of Horde, nine prior choices, no prior rewards counted"
			if demon_fixture else "Depth I, new run",
		"initial_passives": combat.soul_choices.stacks,
		"tower_hp": _arena.tower.health.maximum, "global": _profile.mastery.global_tree.purchases,
		"hero_mastery": _profile.mastery.hero_purchases, "relics": _profile.prepared_relics(),
		"bestiary": _profile.prepared_monster_masteries(), "remaining_ashes": balance,
		"remaining_souls": souls, "policy": "No reposition. Prioritize tower healing below half, recruitment below four living heroes, major passives, then damage cards. First offer wins ties; aim for most eligible targets."}))
	var logical_limit := OS.get_environment("ASHEN_BALANCE_SECONDS").to_float()
	if logical_limit <= 0.0:
		logical_limit = 2100.0
	while combat.running:
		await physics_frame
		if not is_equal_approx(_arena.get_physics_process_delta_time(), 1.0 / 60.0):
			_fail("Physics step differs from the normal 60 Hz tick.")
			return
		var checkpoint: bool = Engine.get_physics_frames() % 60 == 0
		if checkpoint:
			_row().peak = maxi(_row().peak, combat.lightweight_enemies.count())
			if Time.get_ticks_msec() - _started_at > 23600:
				break
		if _journey.combat_seconds >= logical_limit - 0.000001 and _journey.active():
			break
		if not combat.running:
			break
		if _journey.state == State.REWARD:
			if not combat.soul_choices.claim_boss_chest(combat):
				_fail("The normal reward action did not advance.")
				return
			_chest_count += 1
		elif not combat.soul_choices.offer.is_empty():
			if not _choose(combat):
				_fail("No legal decision for the offered cards.")
				return
	_ledger_result(combat, balance, souls, sample_name)


func _configure_profile() -> bool:
	if _profile_index != 0:
		var globals: Array = MID_GLOBALS if _profile_index == 1 else SoulContractProfile.GlobalTree.NODES.keys()
		# Synthetic earned balances and history for the checkpoint; every purchase uses the production service.
		_profile.cycle = 21 if _profile_index == 1 else 81
		_profile.ashes = 1500 if _profile_index == 1 else 9905
		_profile.hero_souls = 30 if _profile_index == 1 else 250
		_profile.awakened_classes.assign([&"knight", &"archer"] if _profile_index == 1 else
			[&"knight", &"archer", &"mage", &"assassin", &"cleric", &"firemage", &"paladin", &"alchemist"])
		for id: StringName in globals:
			if not _profile.buy_upgrade(id):
				return _fail("Invalid checkpoint global purchase: " + id)
		for id: StringName in SoulContractProfile.HeroTree.NODES:
			var upgrade: Array = SoulContractProfile.HeroTree.NODES[id]
			var selected: bool = upgrade[0] in _profile.awakened_classes and int(upgrade[1]) <= (2 if _profile_index == 1 else 4)
			if selected and not _profile.buy_hero_upgrade(id):
				return _fail("Invalid checkpoint hero purchase: " + id)
		var owned: Array = LOADOUTS[_profile_index].duplicate()
		for index in owned.size():
			var prior_cycle := _profile.cycle - owned.size() + index
			if not _profile._relics.apply_confirmed({"cycle": prior_cycle, "chest": 100, "misses": 0,
					"boss": GreaterBossSpec.IDS[0], "id": owned[index]}, prior_cycle):
				return _fail("Invalid checkpoint relic discovery.")
		if not _profile.set_relic_equipment(owned):
			return _fail("Invalid checkpoint relic unlocks or equipment.")
		if _profile_index == 2:
			var species := "mushroom_monster"
			if not _profile.bestiary.consolidate({species: SoulContractProfile.Bestiary.milestone(species)}):
				return _fail("Invalid Bestiary checkpoint.")
	for slot: int in INITIAL_SLOTS[_profile_index]:
		_shop_spent += _profile.shop.price(slot)
		if not _profile.buy(slot):
			return _fail("Invalid contract purchase in slot %d." % slot)
	return _profile.prepare(_seed) or _fail("Seeded preparation failed.")


func _prepare_demon_checkpoint(combat: ArenaCombat) -> bool:
	# Earlier surviving contracts and cards are represented by a snapshot, not granted as rewards here.
	var progression := combat.hero_progression
	for hero: CombatHero in combat.living_heroes():
		if not progression.grant(hero, progression.thresholds[-1]):
			return _fail("Could not initialize veteran XP.")
	var recruits := [&"mage", &"cleric", &"paladin"]
	for index in recruits.size():
		var setup := _profile.recruitment.loadout_for(recruits[index])
		var position := combat.find_recruit_position(setup)
		var hero := _profile.recruitment.spawn_loadout(combat, setup, position, _profile.mastery)
		if hero == null or not progression.grant(hero, progression.thresholds[3 - index]):
			return _fail("Could not initialize an earlier contract survivor.")
	progression.awakenings.clear()
	var choices := combat.soul_choices
	choices.stacks = {Card.VANGUARD: 1, Card.VITALITY: 1, Card.BATTLE_TEMPO: 1,
		Card.WARRIORS_MIGHT: 1, Card.IRON_WILL: 1}
	combat.apply_run_passives(choices)
	choices._base_threshold += 9 * choices.increment
	choices.threshold = choices._base_threshold * choices._threshold_factor
	return true


func _row() -> Dictionary:
	while _depth_rows.size() <= _journey.depth_index:
		_depth_rows.append({"depth": _depth_rows.size() + 1, "spawned": 0, "killed": 0, "peak": 0})
	return _depth_rows[_journey.depth_index]


func _inspect_spawn(_enemy: CombatTarget) -> void:
	var row := _row()
	row.spawned += 1
	row.peak = maxi(row.peak, _arena.combat.lightweight_enemies.count())


func _track_hero(hero: CombatHero) -> void:
	if hero.summoner_id != 0:
		return
	_recruited_source_ids[hero.spawn_id] = true
	hero.health.resolved.connect(func(kind: StringName, amount: float, source: int) -> void:
		if kind == &"heal" and _recruited_source_ids.has(source):
			_credited_healing += amount)


func _inspect_unit(unit: CombatUnit) -> void:
	if unit is CombatHero and (unit as CombatHero).summoner_id == 0:
		_track_hero(unit)
		_recruited.append(String((unit as CombatHero).loadout.hero_class.id))
	elif unit is CombatBoss:
		var boss := unit as CombatBoss
		_boss_index = _bosses_seen.size()
		_bosses_seen.append({"id": boss.species.id, "depth": _journey.depth_index + 1,
			"start": _journey.combat_seconds, "duration": null})
		boss.health.resolved.connect(func(kind: StringName, amount: float, source: int) -> void:
			if kind != &"heal" and kind != &"absorb" and _recruited_source_ids.has(source):
				_hero_damage_to_bosses += amount)


func _inspect_kill(_id: int, _species: StringName, kind: EnemySpecies.Kind, _context: ArenaCombat.Context) -> void:
	if kind == EnemySpecies.Kind.COMMON:
		var row := _row()
		row.killed += 1
	elif kind == EnemySpecies.Kind.BOSS and _boss_index >= 0:
		var encounter := _bosses_seen[_boss_index]
		encounter.duration = snappedf(_journey.combat_seconds - encounter.start, 0.01)


func _choose(combat: ArenaCombat) -> bool:
	var choices := combat.soul_choices
	var offer := choices.offer.duplicate()
	var tower := _arena.tower
	var tower_low: bool = tower.health.current * 2 < tower.health.maximum
	var team_size := combat.living_heroes().size()
	var ranks: Dictionary = {}
	for id in offer:
		var category := SoulChoices.category_of(id)
		var rank := 10
		if id == Card.TOWER_RESTORATION and tower_low:
			rank = 100
		elif category in [SoulChoices.Category.RECRUIT, SoulChoices.Category.CONTRACT]:
			rank = 90 if team_size < 4 else 50
		elif id in MAJOR_PASSIVES:
			rank = 80 - MAJOR_PASSIVES.find(id)
		elif category == SoulChoices.Category.OFFENSIVE:
			rank = 60
		ranks[id] = rank * 10 - offer.find(id)
	offer.sort_custom(func(a: int, b: int) -> bool: return ranks[a] > ranks[b])
	for id in offer:
		if not choices.select(combat, id, choices.offer_id):
			continue
		_choices.append(String(SoulChoices.Card.keys()[id]))
		return true
	return false


func _ledger_result(combat: ArenaCombat, balance: int, souls: int, sample_name: String) -> void:
	var terminal := _journey.state == State.ENDED
	var settled := _finish_profile() if terminal else false
	var survivors: Array[String] = []
	for hero: CombatHero in combat.living_heroes():
		survivors.append("%s Lv%d" % [hero.loadout.hero_class.id, hero.run_level])
	for boss in _bosses_seen:
		if boss.duration == null:
			boss.elapsed = snappedf(_journey.combat_seconds - boss.start, 0.01)
	var choices := combat.soul_choices
	var tower_hp := _arena.tower.health.current if is_instance_valid(_arena.tower) else 0.0
	var next_global: Array[String] = []
	for id: StringName in SoulContractProfile.GlobalTree.NODES:
		if _profile.mastery.global_tree.available(id) and _profile.ashes >= SoulContractProfile.GlobalTree.NODES[id][0]:
			next_global.append(id)
	print("P143_RESULT ", JSON.stringify({"profile": sample_name, "terminal": terminal, "settled": settled,
		"outcome": CombatJourney.Ending.keys()[_journey.ending], "phase": State.keys()[_journey.state],
		"active_seconds": snappedf(_journey.combat_seconds, 0.01), "depth": _journey.depth_index + 1,
		"horde_seconds_in_depth": snappedf(_journey.horde_seconds, 0.01),
		"tower_hp": snappedf(tower_hp, 0.01), "tower_max": _tower_max_hp,
		"hero_losses": combat._hero_deaths, "survivors": survivors, "recruited": _recruited,
		"choices": _choices, "chests": _chest_count, "bosses": _bosses_seen, "depth_metrics": _depth_rows,
		"ashes": choices.total_ashes, "hero_souls": choices.total_hero_souls,
		"ashes_per_min": snappedf(choices.total_ashes * 60.0 / maxf(1.0, _journey.combat_seconds), 0.01),
		"banked_ashes": _profile.ashes - balance, "banked_souls": _profile.hero_souls - souls,
		"coins_after": _profile.shop.coins, "affordable_next": next_global,
		"attributed_hero_damage_to_bosses": snappedf(_hero_damage_to_bosses, 0.01),
		"attributed_hero_healing_to_recruits": snappedf(_credited_healing, 0.01)}))
	quit(0 if not terminal or settled else 1)


func _fail(message: String) -> bool:
	push_error(message)
	quit(1)
	return false


func _refresh() -> void:
	# The headless observer settles once in _ledger_result instead of updating a HUD.
	pass
