class_name SoulChoices
extends RefCounted

enum Card { METEOR, INFERNO, DIVINE_HEALING, TOWER_RESTORATION, SACRED_REPAIRS,
	KNIGHT, COMMON, RARE, EPIC, THUNDERSTRIKE, DIVINE_JUDGMENT, ABYSSAL_RIFT, ARROW_RAIN,
	SACRED_GROUND, BATTLE_FURY, GUARDIAN_BLESSING, ARCANE_RENEWAL,
	ARCHER, MAGE, ASSASSIN, GUARDIAN, BARBARIAN, CLERIC, FIREMAGE, BARD,
	PALADIN, LANCER, DRUID, NECROMANCER, ALCHEMIST,
	VITALITY, WARRIORS_MIGHT, BATTLE_TEMPO, SWIFT_SOULS, EXTENDED_REACH, ARCANE_MASTERY,
	SOUL_GROWTH, IRON_WILL, VANGUARD, MARKSMANS_FOCUS, SACRED_DEVOTION, GIANT_SLAYER,
	FORTIFICATION, TOWER_MIGHT, RAPID_FIRE, WATCHTOWER, REINFORCED_WALLS, CURSED_ALTAR, FORGOTTEN_TREASURE,
	TREASURE_GOBLIN, ABYSSAL_PORTAL }
enum Category { OFFENSIVE, SUPPORT, TOWER, RECRUIT, CONTRACT, HERO_PASSIVE, WORLD_EVENT }

const EVENT_CARDS := {Card.CURSED_ALTAR: &"cursed_altar", Card.FORGOTTEN_TREASURE: &"forgotten_treasure",
	Card.TREASURE_GOBLIN: &"treasure_goblin", Card.ABYSSAL_PORTAL: &"abyssal_portal"}

const PASSIVES := {
	Card.VITALITY: [0.1, 5],
	Card.WARRIORS_MIGHT: [0.1, 5],
	Card.BATTLE_TEMPO: [0.1, 5],
	Card.SWIFT_SOULS: [0.1, 3],
	Card.EXTENDED_REACH: [0.1, 3],
	Card.ARCANE_MASTERY: [0.05, 3],
	Card.SOUL_GROWTH: [0.2, 3],
	Card.IRON_WILL: [0.05, 3],
	Card.VANGUARD: [0.2, 2],
	Card.MARKSMANS_FOCUS: [0.2, 2],
	Card.SACRED_DEVOTION: [0.2, 2],
	Card.GIANT_SLAYER: [0.15, 3],
	Card.FORTIFICATION: [0.15, 5],
	Card.TOWER_MIGHT: [0.15, 5],
	Card.RAPID_FIRE: [0.1, 5],
	Card.WATCHTOWER: [0.1, 3],
	Card.REINFORCED_WALLS: [0.05, 3],
}

const OFFENSIVE := [Card.METEOR, Card.INFERNO, Card.THUNDERSTRIKE, Card.DIVINE_JUDGMENT,
	Card.ABYSSAL_RIFT, Card.ARROW_RAIN]
const TARGETED_SUPPORT := [Card.DIVINE_HEALING, Card.SACRED_GROUND, Card.BATTLE_FURY,
	Card.GUARDIAN_BLESSING, Card.ARCANE_RENEWAL]
const RECRUIT_CLASSES := {
	Card.KNIGHT: &"knight", Card.ARCHER: &"archer", Card.MAGE: &"mage", Card.ASSASSIN: &"assassin",
	Card.GUARDIAN: &"guardian", Card.BARBARIAN: &"barbarian", Card.CLERIC: &"cleric", Card.FIREMAGE: &"firemage",
	Card.BARD: &"bard", Card.PALADIN: &"paladin", Card.LANCER: &"lancer", Card.DRUID: &"druid",
	Card.NECROMANCER: &"necromancer", Card.ALCHEMIST: &"alchemist",
}
## Dano por impacto/pulso, raio, duração. Duração zero indica impacto único.
const DAMAGE_RULES := {
	Card.METEOR: Vector3(5, 100, 0), Card.INFERNO: Vector3(2, 85, 6),
	Card.THUNDERSTRIKE: Vector3(12, 40, 0), Card.DIVINE_JUDGMENT: Vector3(6, 70, 0),
	Card.ABYSSAL_RIFT: Vector3(1.5, 120, 8), Card.ARROW_RAIN: Vector3(3, 75, 3),
}
const BASE_WEIGHTS := [20.0, 15.0, 10.0, 10.0, 15.0, 25.0, 5.0]
const CATEGORY_KEYS := ["P05_OFFENSIVE", "P05_SUPPORT", "P05_PASSIVE", "P05_RECRUIT", "P05_CONTRACT",
	"P072_HERO_PASSIVE", "P101_CATEGORY"]
const TIER_WEIGHTS := [
	Vector3(75, 20, 5), Vector3(60, 30, 10), Vector3(45, 40, 15), Vector3(30, 45, 25), Vector3(20, 40, 40),
]
const RECRUIT_MULTIPLIER := [4.0, 2.5, 1.5, 1.0]
const REPAIR_CAP := 2
const REGEN_PER_STACK := 0.005
const CHEST_ASHES := 10
const CHEST_SOULS: Array[int] = [5, 10, 15]
const PENDING_RECRUIT_INTERVAL := 1.0

var threshold: float
var _base_threshold: int
var _threshold_factor := 1.0
var _damage_factor := 1.0
var _healing_factor := 1.0
var _radius_factor := 1.0
var global_tree: MasteryProgress.GlobalTree
var increment: int
var total_ashes := 0
var total_hero_souls := 0
var bar_ashes := 0.0
var offer: Array[int] = []
var offer_id := 0
var aiming := -1
var repairs := 0
var stacks: Dictionary[int, int] = {}
var cdr_cap := 0.50
var damage_reduction_cap := 0.60
var basic_interval_floor := 0.20
var closed := false
var _settling := false
var _resolving := false
var _rng := RandomNumberGenerator.new()
var _recruitment := SoulRecruitment.new()
var _mastery: MasteryProgress
var _spawn_points: Dictionary[StringName, Vector2] = {}
var _chest_rng := RandomNumberGenerator.new()
var _chest_boss_id := 0
var _chest_recruit: HeroLoadout
var _pending_recruits: Array[HeroLoadout] = []
var _pending_retry_remaining := 0.0
var _event_positions: Dictionary[int, Vector2] = {}
var _offer_repaired := false


const RelicEffects := preload("res://scripts/combat/run_relic_effects.gd")
const GlobalMastery := preload("res://scripts/session/global_mastery.gd")
var relics: RelicEffects
var monster_bonuses: Dictionary[StringName, float] = {}
const RelicLedger := preload("res://scripts/session/relic_run_ledger.gd")
var relic_chests: RelicLedger
var chest_relic: StringName
var confirmed_relic: StringName


func _init(mastery: MasteryProgress, seed_value: int, initial_threshold := 10, step := 10,
		relic_loadout: Array = [], monster_masteries: Array = []) -> void:
	relics = RelicEffects.new(relic_loadout)
	monster_bonuses = SoulContractProfile.Bestiary.bonuses_for(monster_masteries)
	_mastery = mastery
	_rng.seed = seed_value ^ 0x534F554C
	_chest_rng.seed = seed_value ^ 0x43484553
	global_tree = mastery.global_tree
	if global_tree != null or not relic_loadout.is_empty():
		var source := global_tree if global_tree != null else GlobalMastery.new()
		var resolved := source.resolve_cards(relics.card_modifiers())
		if not resolved.errors.is_empty():
			push_error(str(resolved.errors))
			closed = true
			return
		_threshold_factor = resolved.values[&"ATTRIBUTE.threshold"]
		_damage_factor = resolved.values[&"ATTRIBUTE.damage"]
		_healing_factor = resolved.values[&"ATTRIBUTE.healing"]
		_radius_factor = resolved.values[&"ATTRIBUTE.radius"]
	_base_threshold = maxi(1, initial_threshold)
	threshold = _base_threshold * _threshold_factor
	increment = maxi(1, step)


func absorb(amount: int) -> void:
	if amount <= 0 or (closed and not _settling):
		return
	total_ashes += amount
	if not closed:
		bar_ashes += amount


func stage_boss_chest(boss_id: int, depth_index: int) -> void:
	if closed or boss_id <= _chest_boss_id:
		return
	var tier := maxi(1, depth_index)
	_chest_boss_id = boss_id
	chest_relic = &""
	_chest_recruit = _recruitment.draw(tier, _chest_rng)


func stage_relic_reward(journey: CombatJourney, context: ArenaCombat.Context) -> void:
	if relic_chests != null and chest_tier(journey) > 0:
		var reward := relic_chests.stage(journey, context)
		chest_relic = reward.get("id", &"")


func chest_tier(journey: CombatJourney) -> int:
	if closed or journey.state != CombatJourney.State.REWARD or not journey.has_boss_chest() \
			or _chest_boss_id != journey.boss_id or _chest_recruit == null:
		return 0
	return _chest_recruit.hero_class.tier


func claim_boss_chest(combat: ArenaCombat) -> bool:
	var journey := combat.journey
	if journey == null or journey.paused \
			or combat.session_context() != ArenaCombat.Context.DIAGNOSTIC:
		return false
	var tier := chest_tier(journey)
	if tier == 0:
		return false
	journey.begin_reward_choices()
	if relic_chests != null and relic_chests.confirm(journey, combat.session_context()):
		confirmed_relic = chest_relic
	_pending_recruits.append(_chest_recruit)
	_chest_recruit = null
	total_hero_souls += CHEST_SOULS[tier - 1]
	absorb(CHEST_ASHES)
	_try_pending_recruits(combat)
	offer_if_ready(combat)
	return true


func pending_recruit_count() -> int:
	return _pending_recruits.size()


func enqueue_event_contract(combat: ArenaCombat, tier: int, rng: RandomNumberGenerator) -> void:
	if closed:
		return
	var setup := _recruitment.draw(tier, rng)
	if setup == null:
		push_error("Contrato do evento sem classe elegível.")
		return
	_pending_recruits.append(setup)
	_try_pending_recruits(combat)


func advance_pending_recruits(combat: ArenaCombat, delta: float) -> void:
	if _pending_recruits.is_empty() or (combat.journey != null and not combat.journey.active()):
		return
	_pending_retry_remaining -= delta
	if _pending_retry_remaining <= 0.0:
		_try_pending_recruits(combat)


func _try_pending_recruits(combat: ArenaCombat) -> void:
	_pending_retry_remaining = PENDING_RECRUIT_INTERVAL
	while not _pending_recruits.is_empty():
		var setup := _pending_recruits.front() as HeroLoadout
		var position := combat.find_recruit_position(setup)
		if _recruitment.spawn_loadout(combat, setup, position, _mastery) == null or closed:
			return
		_pending_recruits.pop_front()


func amount(card: int) -> float:
	var result := float(stacks.get(card, 0)) * float(PASSIVES[card][0])
	if global_tree != null:
		match card:
			Card.BATTLE_TEMPO: result += global_tree.bonus(&"combat_mastery", 0.10)
			Card.ARCANE_MASTERY: result += global_tree.bonus(&"arcane_knowledge", 0.05)
			Card.SOUL_GROWTH: result += global_tree.bonus(&"soul_wisdom", 0.15)
	if card == Card.SOUL_GROWTH:
		result += relics.amount(&"soulbound_ring", "multiplier_bonus")
	return result


func effective_radius(card: int) -> float:
	return radius(card) * _radius_factor


func fill() -> float:
	return clampf(float(bar_ashes) / threshold, 0.0, 1.0)


func finish(journey: CombatJourney, collection: CrystalCollection) -> void:
	if closed:
		return
	closed = true
	bar_ashes = 0
	aiming = -1
	offer.clear()
	_chest_recruit = null
	_pending_recruits.clear()
	reset_passives()
	journey.choice_blocked = false
	_settling = true
	collection.settle()
	_settling = false


func reset_passives() -> void:
	stacks.clear()
	repairs = 0


func advance_regeneration(health: CombatHealth, delta: float) -> void:
	if repairs > 0:
		health.heal(health.maximum * repairs * REGEN_PER_STACK * delta)


func offer_if_ready(combat: ArenaCombat) -> bool:
	if closed or not combat.running or not combat.journey.can_offer_choice():
		return false
	if not offer.is_empty():
		return true
	if bar_ashes < threshold:
		combat.journey.finish_reward_choices()
		return false
	var eligible := _eligible(combat, combat.living_heroes().size())
	if eligible.size() < 3:
		push_error("P05: a oferta exige três cartas elegíveis.")
		return false
	while offer.size() < 3:
		offer.append(_draw_card(combat, eligible))
	_offer_repaired = false
	offer_id += 1
	combat.journey.choice_blocked = true
	combat.arena.get_node("HeroDrag").cancel_for_choice()
	return true


func _draw_card(combat: ArenaCombat, eligible: Array[int]) -> int:
	var heroes := combat.living_heroes()
	var hero_health := 0.0
	for hero in heroes:
		hero_health += hero.health.current / hero.health.maximum
	hero_health /= maxi(1, heroes.size())
	var tower := combat.arena.tower.health
	var weights := weights_for(eligible, combat.journey.depth_index, heroes.size(),
		hero_health, tower.current / tower.maximum, 1.0 + relics.amount(&"pact_of_rebirth", "weight_bonus"))
	return eligible.pop_at(_rng.rand_weighted(weights))


func _repair_event_offer(combat: ArenaCombat) -> void:
	if _offer_repaired:
		return
	_offer_repaired = true
	var eligible := _eligible(combat, combat.living_heroes().size())
	var retained: Array[int] = []
	var missing: Array[int] = []
	for index in offer.size():
		var card := offer[index]
		if EVENT_CARDS.has(card) and card not in eligible:
			missing.append(index)
		else:
			retained.append(card)
	for card in retained:
		eligible.erase(card)
	if eligible.size() < missing.size():
		push_error("Oferta de evento sem três escolhas válidas.")
		return
	var changed := not missing.is_empty()
	var has_non_event := false
	for card in retained:
		if not EVENT_CARDS.has(card):
			has_non_event = true
	# Com quatro eventos, uma oferta pode conter exclusivamente eventos.
	# No reparo único, garantir que uma nova mudança de geometria ainda permita escolher.
	if not has_non_event and not missing.is_empty():
		var alternatives: Array[int] = []
		for card in eligible:
			if not EVENT_CARDS.has(card):
				alternatives.append(card)
		if not alternatives.is_empty():
			var replacement := _draw_card(combat, alternatives)
			offer[missing.pop_front()] = replacement
			eligible.erase(replacement)
	for index in missing:
		offer[index] = _draw_card(combat, eligible)
	if changed:
		offer_id += 1


func select(combat: ArenaCombat, card: int, displayed_offer: int) -> bool:
	if closed or _resolving or aiming != -1 or displayed_offer != offer_id or not offer.has(card):
		return false
	if radius(card) > 0.0:
		aiming = card
		return true
	return _resolve(combat, card, Vector2.ZERO)


func valid_target(combat: ArenaCombat, position: Vector2) -> bool:
	return not closed and aiming != -1 and _valid_point(combat, position)


static func _valid_point(combat: ArenaCombat, position: Vector2) -> bool:
	return position.is_finite() and combat.arena.combat_bounds.has_point(position) \
		and combat.arena.get_visible_world_rect().has_point(position)


func diagnose(combat: ArenaCombat, card: int, position := Vector2.INF) -> bool:
	if combat.session_context() != ArenaCombat.Context.HERO_LAB:
		return false
	if radius(card) > 0.0 and not _valid_point(combat, position):
		return false
	if combat.run_passives != self:
		combat.apply_run_passives(self)
	if card == Card.SOUL_GROWTH:
		combat.enable_hero_progression()
	return _eligible(combat, combat.living_heroes().size()).has(card) and _apply(combat, card, position)


func confirm_target(combat: ArenaCombat, position: Vector2) -> bool:
	return valid_target(combat, position) and _resolve(combat, aiming, position)


func cancel_target() -> void:
	aiming = -1


func _resolve(combat: ArenaCombat, card: int, position: Vector2) -> bool:
	if _resolving or closed or not combat.running:
		return false
	_resolving = true
	var applied := _apply(combat, card, position)
	_resolving = false
	if not applied or closed:
		if not closed and EVENT_CARDS.has(card):
			_repair_event_offer(combat)
		return false
	bar_ashes -= threshold
	_base_threshold += increment
	threshold = _base_threshold * _threshold_factor
	aiming = -1
	offer.clear()
	combat.journey.choice_blocked = false
	offer_if_ready(combat)
	return true


func _apply(combat: ArenaCombat, card: int, position: Vector2) -> bool:
	if EVENT_CARDS.has(card):
		return combat.world_events != null and combat.world_events.activate(EVENT_CARDS[card],
			_event_positions.get(card, Vector2.INF))
	if PASSIVES.has(card):
		var count: int = stacks.get(card, 0)
		if count >= int(PASSIVES[card][1]):
			return false
		stacks[card] = count + 1
		combat.apply_run_passives(self)
		return true
	if card in OFFENSIVE:
		var rules: Vector3 = DAMAGE_RULES[card]
		var reach := effective_radius(card)
		if rules.z > 0.0:
			_add_area(combat, position, reach, rules.z, rules.x * _damage_factor)
		else:
			for enemy in HeroSkills.in_radius(combat.enemy_targets(), position, reach):
				var damage := 12.0 if card == Card.DIVINE_JUDGMENT and enemy is CombatBoss else rules.x
				combat.skills.damage(enemy, damage * _damage_factor, 0, &"skill_damage")
			combat.skills.effect.emit(&"area", _area_visual(), position, position, reach)
		return true
	if card in TARGETED_SUPPORT:
		_apply_targeted_support(combat, card, position)
		return true
	if RECRUIT_CLASSES.has(card) or card in [Card.COMMON, Card.RARE, Card.EPIC]:
		if not _pending_recruits.is_empty():
			return false
		var state := _rng.state
		var setup := _recruitment.loadout_for(RECRUIT_CLASSES[card]) if RECRUIT_CLASSES.has(card) \
			else _recruitment.draw(card - Card.COMMON + 1, _rng)
		if setup == null or _recruitment.spawn_loadout(combat, setup,
				_spawn_points.get(setup.hero_class.id, Vector2.INF), _mastery) == null:
			_rng.state = state
			return false
		return true
	match card:
		Card.TOWER_RESTORATION:
			var tower := combat.arena.tower.health
			tower.heal(tower.maximum * 0.25 * _healing_factor)
		Card.SACRED_REPAIRS:
			if repairs >= REPAIR_CAP:
				return false
			repairs += 1
		_:
			return false
	return true


func _add_area(combat: ArenaCombat, point: Vector2, reach: float, seconds: float,
		damage: float, heal_fraction := 0.0) -> void:
	var skill := _area_visual()
	skill.radius = reach
	skill.duration = _card_duration(seconds)
	skill.secondary = damage
	skill.limit = 0
	if heal_fraction > 0.0:
		skill.color = Color("#e6d797")
		combat.skills.persistent_areas.add_healing(point, skill, heal_fraction)
	else:
		combat.skills.persistent_areas.add(point, skill, 1.0, 0)
	combat.visuals.queue_redraw()


func _apply_targeted_support(combat: ArenaCombat, card: int, point: Vector2) -> void:
	if card == Card.SACRED_GROUND:
		_add_area(combat, point, effective_radius(card), 8.0, 0.0, 0.10 * _healing_factor)
		return
	for hero: CombatHero in HeroSkills.in_radius(combat.living_heroes(), point, effective_radius(card)):
		match card:
			Card.DIVINE_HEALING:
				hero.health.heal(hero.health.maximum * 0.60 * _healing_factor)
			Card.BATTLE_FURY:
				var fury := SkillStatus.new(_card_duration(10.0), 0, 0.30)
				fury.secondary_magnitude = 0.20
				hero.set_status(&"battle_fury", fury)
			Card.GUARDIAN_BLESSING:
				hero.set_status(&"guardian_blessing", SkillStatus.new(_card_duration(8.0), 0, 0.40))
			Card.ARCANE_RENEWAL:
				hero.special_remaining = 0.0


func _card_duration(seconds: float) -> float:
	return seconds * (1.0 + relics.amount(&"echo_of_eternity", "duration"))


func _eligible(combat: ArenaCombat, hero_count: int) -> Array[int]:
	var cards: Array[int] = []
	cards.assign(OFFENSIVE)
	cards.append(Card.TOWER_RESTORATION)
	if hero_count > 0:
		cards.append_array(TARGETED_SUPPORT)
	if repairs < REPAIR_CAP:
		cards.append(Card.SACRED_REPAIRS)
	for card: int in PASSIVES:
		if int(stacks.get(card, 0)) < int(PASSIVES[card][1]):
			cards.append(card)
	_event_positions.clear()
	if combat.world_events != null:
		for card: int in EVENT_CARDS:
			var point := combat.world_events.find_position(EVENT_CARDS[card])
			if point.is_finite():
				_event_positions[card] = point
				cards.append(card)
	_spawn_points.clear()
	if not _pending_recruits.is_empty():
		return cards
	var valid_tier := [true, true, true]
	for config in SoulRecruitment.CATALOG.classes:
		var point := combat.find_recruit_position(_recruitment.loadout_for(config.id))
		if point.is_finite():
			_spawn_points[config.id] = point
		else:
			valid_tier[config.tier - 1] = false
	for card: int in RECRUIT_CLASSES:
		if _spawn_points.has(RECRUIT_CLASSES[card]):
			cards.append(card)
	for index in 3:
		if valid_tier[index]:
			cards.append(Card.COMMON + index)
	return cards


## Contribuições conjuntas de categoria e carta. Um sorteio sobre elas equivale às duas etapas.
static func weights_for(cards: Array[int], depth_index: int, heroes: int,
		hero_hp: float, tower_hp: float, recruitment_factor := 1.0) -> PackedFloat32Array:
	var base_card_weights: Array[float] = []
	var sum_by_category := PackedFloat32Array()
	sum_by_category.resize(Category.size())
	var recruit_tiers: Dictionary[int, int] = {}
	var recruits_per_tier := PackedInt32Array([0, 0, 0])
	for card in cards:
		if RECRUIT_CLASSES.has(card):
			var tier := SoulRecruitment.CATALOG.find_class(RECRUIT_CLASSES[card]).tier - 1
			recruit_tiers[card] = tier
			recruits_per_tier[tier] += 1
	for card in cards:
		var category := category_of(card)
		var weight: float = TIER_WEIGHTS[depth_index][card - Card.COMMON] if category == Category.CONTRACT else 1.0
		if category == Category.RECRUIT:
			var tier := recruit_tiers[card]
			weight = TIER_WEIGHTS[depth_index][tier] / recruits_per_tier[tier]
		base_card_weights.append(weight)
		sum_by_category[category] += weight
	var result := PackedFloat32Array()
	for index in cards.size():
		var card := cards[index]
		var category := category_of(card)
		var factor := 1.0
		if category == Category.CONTRACT or category == Category.RECRUIT:
			factor = RECRUIT_MULTIPLIER[mini(heroes, 3)] * recruitment_factor
		elif card in [Card.DIVINE_HEALING, Card.SACRED_GROUND]:
			factor = 2.0 if hero_hp < 0.4 else (0.25 if hero_hp >= 1.0 else 1.0)
		elif card == Card.TOWER_RESTORATION:
			factor = 3.0 if tower_hp < 0.3 else (0.25 if tower_hp >= 1.0 else 1.0)
		result.append(BASE_WEIGHTS[category] * base_card_weights[index] / sum_by_category[category] * factor)
	return result


static func category_of(card: int) -> int:
	if EVENT_CARDS.has(card):
		return Category.WORLD_EVENT
	if card in OFFENSIVE:
		return Category.OFFENSIVE
	if card in TARGETED_SUPPORT or card == Card.TOWER_RESTORATION:
		return Category.SUPPORT
	if card == Card.SACRED_REPAIRS or card >= Card.FORTIFICATION:
		return Category.TOWER
	if PASSIVES.has(card):
		return Category.HERO_PASSIVE
	if RECRUIT_CLASSES.has(card):
		return Category.RECRUIT
	return Category.CONTRACT


static func radius(card: int) -> float:
	if DAMAGE_RULES.has(card):
		var rules: Vector3 = DAMAGE_RULES[card]
		return rules.y
	if card in TARGETED_SUPPORT:
		return 90.0 if card == Card.ARCANE_RENEWAL else 100.0
	return 0.0


static func _area_visual() -> HeroSkill:
	var skill := HeroSkill.new()
	skill.color = Color("#f58955")
	return skill
