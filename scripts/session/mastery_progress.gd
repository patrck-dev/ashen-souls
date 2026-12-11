class_name MasteryProgress
extends RefCounted

enum State { UNAVAILABLE, LOCKED, INSUFFICIENT, AVAILABLE, ACQUIRED }

var catalog: MasteryCatalog

var _definitions: Dictionary[StringName, MasteryUpgrade] = {}
var _acquired: Array[StringName] = []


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
	return _acquired.has(id)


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
	var upgraded: HeroLoadout = setup.duplicate()
	var profile := setup.hero_class
	var factor := profile.percent_per_point
	upgraded.max_hp = setup.max_hp + effect(MasteryUpgrade.Effect.HERO_HP)
	upgraded.attack_damage = setup.attack_damage + effect(MasteryUpgrade.Effect.HERO_ATK)
	upgraded.attack_reach += profile.attack_reach * factor * effect(MasteryUpgrade.Effect.HERO_REACH)
	upgraded.move_speed += profile.move_speed * factor * effect(MasteryUpgrade.Effect.HERO_MOVE)
	if profile.attack != HeroConfig.Attack.MELEE:
		upgraded.projectile_speed *= 1.0 + factor * effect(MasteryUpgrade.Effect.HERO_PROJECTILE)
	return apply_individual(upgraded, _acquired if fixture.is_empty() else fixture)


func apply_tower(tower: CombatTower) -> void:
	tower.health.maximum += effect(MasteryUpgrade.Effect.TOWER_HP)
	tower.health.current = tower.health.maximum
	tower.attack_damage += effect(MasteryUpgrade.Effect.TOWER_ATK)
	tower.attack_interval /= 1.0 + effect(MasteryUpgrade.Effect.TOWER_SPEED_PERCENT) / 100.0


func apply_individual(setup: HeroLoadout, ids: Array[StringName]) -> HeroLoadout:
	for node in catalog.upgrades:
		if node.hero_id != setup.hero_class.id or not ids.has(node.id):
			continue
		if not setup.effective_basic:
			setup.effective_basic = HeroSkill.basic_for_class(node.hero_id).copy()
			setup.effective_skill = HeroSkill.for_class(node.hero_id).copy()
		node.apply_modifier(setup)
	return setup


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
