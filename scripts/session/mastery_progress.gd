class_name MasteryProgress
extends RefCounted

enum State { UNAVAILABLE, LOCKED, INSUFFICIENT, AVAILABLE, ACQUIRED }
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")
const GlobalTree := preload("res://scripts/session/global_mastery.gd")
const HeroTree := preload("res://scripts/session/hero_soul_mastery.gd")
var global_tree: GlobalTree
var hero_purchases: Array[StringName] = []
var catalog: MasteryCatalog
var _definitions: Dictionary[StringName, MasteryUpgrade] = {}
var _acquired: Array[StringName] = []


func restore_isolated(legacy: Array, purchases: Array) -> bool:
	var tree := GlobalTree.new()
	var combined: Array[StringName] = []
	for value in legacy:
		if not (value is String or value is StringName) or not _definitions.has(value) or value in tree.legacy:
			return false
		tree.legacy.append(value)
		combined.append(value)
	for value in purchases:
		if not (value is String or value is StringName):
			return false
		if not tree.available(value):
			return false
		tree.purchases.append(value)
		if _definitions.has(value):
			combined.append(value)
	for id in tree.legacy:
		if GlobalTree.NODES.has(id):
			var parent: StringName = GlobalTree.NODES[id][1]
			if parent != &"" and not tree.owns(parent):
				return false
	global_tree = tree
	_acquired = combined
	return true


func _init(definition: MasteryCatalog) -> void:
	catalog = definition
	if not catalog.is_valid():
		push_error("Catálogo de maestria inválido.")
		return
	for upgrade in catalog.upgrades:
		_definitions[upgrade.id] = upgrade


func find(id: StringName) -> MasteryUpgrade:
	return _definitions.get(id)


func state(id: StringName, crystals: int) -> State:
	var upgrade := find(id)
	if not upgrade or upgrade.effect == MasteryUpgrade.Effect.NONE:
		return State.UNAVAILABLE
	if _acquired.has(id):
		return State.ACQUIRED
	if not is_revealed(id):
		return State.LOCKED
	return State.AVAILABLE if crystals >= upgrade.cost else State.INSUFFICIENT


func acquire(id: StringName, crystals: int) -> int:
	if state(id, crystals) != State.AVAILABLE:
		return 0
	_acquired.append(id)
	return _definitions[id].cost


func effect(kind: MasteryUpgrade.Effect) -> int:
	var total := 0
	for id in _acquired:
		var upgrade := _definitions[id]
		if upgrade.effect == kind:
			total += upgrade.amount
	return total


func acquired() -> Array[StringName]:
	return _acquired.duplicate()


func owns(id: StringName) -> bool:
	return global_tree.owns(id) if global_tree != null else _acquired.has(id)


func is_revealed(id: StringName) -> bool:
	if owns(id):
		return true
	var upgrade := find(id)
	if not upgrade or upgrade.effect == MasteryUpgrade.Effect.NONE:
		return false
	if upgrade.hero_order == 1 and not tier_unlocked(upgrade.hero_tier, _acquired):
		return false
	for parent in upgrade.requires:
		if not owns(parent):
			return false
	return true


## Saves da A03 podem conter compras que antecedem os requisitos atuais.
func restore_acquired(ids: Array) -> bool:
	var restored: Array[StringName] = []
	for value in ids:
		if not (value is String or value is StringName):
			return false
		var id := StringName(value)
		if not _definitions.has(id) or restored.has(id):
			return false
		restored.append(id)
	# Estes nós eram raízes independentes. Todos os demais já exigiam
	# seus pais atuais na A03, inclusive as cadeias de oferta, reserva e sorte.
	const A03_ROOTS := [&"capacity_1", &"offer_1", &"tower_atk", &"tower_atk_spd", &"tower_hp",
		&"heroes_reach", &"heroes_atk", &"heroes_move", &"heroes_projectile_speed", &"heroes_hp",
		&"drag_1", &"common_tier_5"]
	for id in restored:
		if id in A03_ROOTS:
			continue
		for parent in _definitions[id].requires:
			if not restored.has(parent):
				return false
	for id in restored:
		var upgrade := find(id)
		if upgrade.hero_order == 1 and not tier_unlocked(upgrade.hero_tier, restored):
			return false
	_acquired = restored
	return true


func effective_hero(setup: HeroLoadout, fixture: Array[StringName] = []) -> HeroLoadout:
	var upgrades: Array[MasteryUpgrade] = []
	for id in _acquired:
		var upgrade: MasteryUpgrade = find(id)
		if upgrade.effect in [MasteryUpgrade.Effect.HERO_HP, MasteryUpgrade.Effect.HERO_ATK,
				MasteryUpgrade.Effect.HERO_REACH, MasteryUpgrade.Effect.HERO_MOVE,
				MasteryUpgrade.Effect.HERO_PROJECTILE]:
			upgrades.append(upgrade)
	var individual := _acquired if fixture.is_empty() else fixture
	if fixture.is_empty():
		individual = individual.duplicate()
		individual.append_array(hero_purchases)
	upgrades.append_array(_individual_upgrades(setup, individual))
	return setup.with_upgrades(upgrades, HeroTree.modifiers(setup.hero_class.id, individual) if setup.hero_class else [])


func apply_tower(tower: CombatTower, initialize: bool = true) -> bool:
	if global_tree != null:
		return tower.apply_attributes(ADAPTER.resolve_tower(tower.attribute_reference()), initialize)
	return tower.apply_attributes(ADAPTER.resolve_tower(tower.attribute_reference(),
		_owned_combat_upgrades([MasteryUpgrade.Effect.TOWER_HP, MasteryUpgrade.Effect.TOWER_ATK,
			MasteryUpgrade.Effect.TOWER_SPEED_PERCENT])), initialize)


func resolve_reposition(seconds: float) -> AttributeResolver.Resolution:
	return ADAPTER.resolve_reposition(seconds, _owned_combat_upgrades([MasteryUpgrade.Effect.DRAG_TENTHS]),
		global_tree.drag_floor if global_tree != null else 0.1)


func apply_individual(setup: HeroLoadout, ids: Array[StringName]) -> HeroLoadout:
	return setup.with_upgrades(_individual_upgrades(setup, ids))


func _individual_upgrades(setup: HeroLoadout, ids: Array[StringName]) -> Array[MasteryUpgrade]:
	var upgrades: Array[MasteryUpgrade] = []
	if setup.hero_class != null:
		for id in ids:
			var upgrade := find(id)
			if upgrade != null and upgrade.hero_id == setup.hero_class.id:
				upgrades.append(upgrade)
	return upgrades


func _owned_combat_upgrades(effects: Array[MasteryUpgrade.Effect]) -> Array[MasteryUpgrade]:
	var upgrades: Array[MasteryUpgrade] = []
	for id in _acquired:
		var upgrade := find(id)
		if upgrade.effect in effects:
			upgrades.append(upgrade)
	return upgrades


func tier_progress(tier: int, ids: Array[StringName]) -> Vector2i:
	var points := 0
	var classes: Dictionary[StringName, bool] = {}
	for id in ids:
		var node := find(id)
		if node.hero_tier == tier:
			points += 1
			classes[node.hero_id] = true
	return Vector2i(points, classes.size())


func tier_unlocked(tier: int, ids: Array[StringName]) -> bool:
	for previous in range(1, tier):
		var progress := tier_progress(previous, ids)
		if progress.x < 4 or progress.y < 2:
			return false
	return true
