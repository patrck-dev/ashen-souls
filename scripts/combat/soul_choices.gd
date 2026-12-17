class_name SoulChoices
extends RefCounted

signal ashes_credited(amount: int)
signal offer_opened
signal choice_confirmed(card: int)

enum Card { METEOR, INFERNO, DIVINE_HEALING, TOWER_RESTORATION, SACRED_REPAIRS,
	KNIGHT, COMMON, RARE, EPIC, THUNDERSTRIKE, DIVINE_JUDGMENT, ABYSSAL_RIFT, ARROW_RAIN,
	SACRED_GROUND, BATTLE_FURY, GUARDIAN_BLESSING, ARCANE_RENEWAL,
	ARCHER, MAGE, ASSASSIN, GUARDIAN, BARBARIAN, CLERIC, FIREMAGE, BARD,
	PALADIN, LANCER, DRUID, NECROMANCER, ALCHEMIST,
	VITALITY, WARRIORS_MIGHT, BATTLE_TEMPO, SWIFT_SOULS, EXTENDED_REACH, ARCANE_MASTERY,
	SOUL_GROWTH, IRON_WILL, VANGUARD, MARKSMANS_FOCUS, SACRED_DEVOTION, GIANT_SLAYER,
	FORTIFICATION, TOWER_MIGHT, RAPID_FIRE, WATCHTOWER, REINFORCED_WALLS, TIME_DISTORTION }
enum Category { OFFENSIVE, SUPPORT, TOWER, RECRUIT, CONTRACT, HERO_PASSIVE }
enum OfferGroup { RECRUITMENT, ENHANCEMENT }

const OFFER_SIZE := 3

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
	Card.ABYSSAL_RIFT, Card.ARROW_RAIN, Card.TIME_DISTORTION]
const HERO_SUPPORT := [Card.DIVINE_HEALING, Card.SACRED_GROUND, Card.BATTLE_FURY,
	Card.GUARDIAN_BLESSING, Card.ARCANE_RENEWAL]
const RECRUIT_CLASSES := {
	Card.KNIGHT: &"knight", Card.ARCHER: &"archer", Card.MAGE: &"mage", Card.ASSASSIN: &"assassin",
	Card.GUARDIAN: &"guardian", Card.BARBARIAN: &"barbarian", Card.CLERIC: &"cleric", Card.FIREMAGE: &"firemage",
	Card.BARD: &"bard", Card.PALADIN: &"paladin", Card.LANCER: &"lancer", Card.DRUID: &"druid",
	Card.NECROMANCER: &"necromancer", Card.ALCHEMIST: &"alchemist",
}
const ACTIVE_EFFECTS: SoulCardEffectCatalog = preload("res://data/cards/active_effects.tres")
const OFFER_BALANCE := preload("res://data/cards/offer_balance.tres")
const CATEGORY_KEYS := ["P05_OFFENSIVE", "P05_SUPPORT", "P05_PASSIVE", "P05_RECRUIT", "P05_CONTRACT",
	"P072_HERO_PASSIVE"]
const TIER_WEIGHTS := [
	Vector3(75, 20, 5), Vector3(60, 30, 10), Vector3(45, 40, 15), Vector3(30, 45, 25), Vector3(20, 40, 40),
]
const REPAIR_CAP := 2
const REGEN_PER_STACK := 0.005
const CHEST_ASHES := 10
const CHEST_SOULS: Array[int] = [5, 10, 15]
const VICTORY_ASHES := 20
const VICTORY_HERO_SOULS := 25
const PENDING_RECRUIT_INTERVAL := 1.0

class Selection:
	var card: int
	var recruit: HeroLoadout
	var spawn := Vector2.INF
	var footprint: Rect2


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
## Counts presented enhancement offers, not selections or physics ticks. Run-local only.
var _enhancement_streak := 0
var repairs := 0
var stacks: Dictionary[int, int] = {}
var cdr_cap := 0.50
var damage_reduction_cap := 0.60
var basic_interval_floor := 0.20
var closed := false
var _settling := false
var _activating := false
var _selected: Array[Selection] = []
var _casting: SoulCardCasting
var _rng := RandomNumberGenerator.new()
var _recruitment := SoulRecruitment.new()
var _mastery: MasteryProgress
var _spawn_points: Dictionary[StringName, Vector2] = {}
var _chest_rng := RandomNumberGenerator.new()
var _chest_boss_id := 0
var _chest_recruit: HeroLoadout
var _pending_recruits: Array[HeroLoadout] = []
var _pending_retry_remaining := 0.0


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
	_casting = SoulCardCasting.new(seed_value)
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


func absorb(ashes: int) -> void:
	if ashes <= 0 or (closed and not _settling):
		return
	total_ashes += ashes
	if not closed:
		bar_ashes += ashes
	ashes_credited.emit(ashes)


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
			or combat.session_context() not in [ArenaCombat.Context.RUN, ArenaCombat.Context.DIAGNOSTIC]:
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
	if journey.ending == CombatJourney.Ending.VICTORY:
		total_ashes += VICTORY_ASHES
		total_hero_souls += VICTORY_HERO_SOULS
		ashes_credited.emit(VICTORY_ASHES)
	bar_ashes = 0
	offer.clear()
	discard_selections()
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
	if closed or not combat.running or not combat.journey.can_offer_choice() or combat.journey.final_boss_fallen():
		return false
	if not offer.is_empty():
		return true
	if bar_ashes < threshold:
		combat.journey.finish_reward_choices()
		return false
	var eligible := _eligible(combat, combat.living_heroes().size())
	var generated := _build_offer(combat, eligible)
	if generated.is_empty():
		push_error("SoulChoices: nenhum grupo pode preencher uma oferta elegível.")
		return false
	offer.assign(generated)
	offer_id += 1
	combat.journey.choice_blocked = true
	var drag := combat.arena.get_node_or_null("HeroDrag")
	if drag != null:
		drag.cancel_for_choice()
	offer_opened.emit()
	return true


## Select one group per offer. Only eligible contracts may repeat, after exhausting
## distinct recruitment options. No partial or cross-group offers.
func _build_offer(combat: ArenaCombat, eligible: Array[int]) -> Array[int]:
	var recruitment: Array[int] = []
	var enhancement: Array[int] = []
	var contracts: Array[int] = []
	for card: int in eligible:
		if group_of(card) == OfferGroup.RECRUITMENT:
			if not recruitment.has(card):
				recruitment.append(card)
				if category_of(card) == Category.CONTRACT:
					contracts.append(card)
		elif not enhancement.has(card):
			enhancement.append(card)
	var recruitment_ready := recruitment.size() >= OFFER_SIZE or not contracts.is_empty()
	var enhancement_ready := enhancement.size() >= OFFER_SIZE
	var result: Array[int] = []
	if not recruitment_ready and not enhancement_ready:
		return result

	var limit: int = maxi(0, OFFER_BALANCE.max_consecutive_enhancement_offers)
	var recruit_group := recruitment_ready and not enhancement_ready
	if recruitment_ready and enhancement_ready:
		if _enhancement_streak >= limit:
			recruit_group = true
		else:
			var chance: float = OFFER_BALANCE.recruitment_probability(combat.living_heroes().size(),
				1.0 + relics.amount(&"pact_of_rebirth", "weight_bonus"))
			recruit_group = _rng.randf() < chance

	var pool: Array[int] = recruitment if recruit_group else enhancement
	while result.size() < OFFER_SIZE and not pool.is_empty():
		result.append(_draw_card(combat, pool))
	while recruit_group and result.size() < OFFER_SIZE:
		# Readiness guarantees a non-empty contract pool in this branch.
		var repeat_pool := contracts.duplicate()
		result.append(_draw_card(combat, repeat_pool))

	if recruit_group:
		_enhancement_streak = 0
	else:
		# Preserve the guarantee for the next eligible offer if recruitment is unavailable.
		_enhancement_streak = mini(limit, _enhancement_streak + 1)
	return result


static func group_of(card: int) -> int:
	var category := category_of(card)
	return OfferGroup.RECRUITMENT if category in [Category.RECRUIT, Category.CONTRACT] else OfferGroup.ENHANCEMENT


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


func select(combat: ArenaCombat, card: int, displayed_offer: int) -> bool:
	if closed or _activating or not combat.running or displayed_offer != offer_id or not offer.has(card):
		return false
	if not _queue(combat, card):
		return false
	bar_ashes -= threshold
	_base_threshold += increment
	threshold = _base_threshold * _threshold_factor
	offer.clear()
	combat.journey.choice_blocked = false
	choice_confirmed.emit(card)
	offer_if_ready(combat)
	return true


func diagnose(combat: ArenaCombat, card: int) -> bool:
	if closed or not combat.running or not combat.allows_card_diagnostics():
		return false
	var hero_count := combat.living_heroes().size()
	if active_effect(card) != null:
		if card in HERO_SUPPORT and hero_count == 0:
			return false
	elif not _eligible(combat, hero_count).has(card):
		return false
	if combat.run_passives != self:
		combat.apply_run_passives(self)
	return _queue(combat, card)


func discard_selections() -> void:
	_selected.clear()


func queued_count() -> int:
	return _selected.size()


func advance_selected(combat: ArenaCombat) -> void:
	if _selected.is_empty() or _activating or closed or not combat.running \
			or (combat.journey != null and not combat.journey.active()):
		return
	_activating = true
	while not _selected.is_empty() and not closed and combat.running:
		var selection := _selected.pop_front() as Selection
		var card := selection.card
		if active_effect(card) != null:
			_casting.activate(combat, card, self)
		elif selection.recruit != null:
			if _recruitment.spawn_loadout(combat, selection.recruit, selection.spawn, _mastery) == null:
				_pending_recruits.append(selection.recruit)
		elif card == Card.SACRED_REPAIRS:
			repairs += 1
		else:
			if card == Card.SOUL_GROWTH and combat.session_context() == ArenaCombat.Context.HERO_LAB:
				combat.enable_hero_progression()
			stacks[card] = int(stacks.get(card, 0)) + 1
			combat.apply_run_passives(self)
	_activating = false


func _queue(combat: ArenaCombat, card: int) -> bool:
	if (PASSIVES.has(card) and acquired_count(card) >= int(PASSIVES[card][1])) \
			or (card == Card.SACRED_REPAIRS and acquired_count(card) >= REPAIR_CAP):
		return false
	var selection := Selection.new()
	selection.card = card
	var tier := card - Card.COMMON + 1
	if RECRUIT_CLASSES.has(card) or tier in [1, 2, 3]:
		if not _pending_recruits.is_empty():
			return false
		var state := _rng.state
		selection.recruit = _recruitment.loadout_for(RECRUIT_CLASSES[card]) if RECRUIT_CLASSES.has(card) \
			else _recruitment.draw(tier, _rng)
		if selection.recruit != null:
			selection.spawn = _spawn_points.get(selection.recruit.hero_class.id, Vector2.INF)
		if not selection.spawn.is_finite():
			_rng.state = state
			return false
		selection.footprint = combat.recruit_footprint(selection.recruit, selection.spawn)
	elif active_effect(card) == null and not PASSIVES.has(card) and card != Card.SACRED_REPAIRS:
		return false
	_selected.append(selection)
	return true


func acquired_count(card: int) -> int:
	var count: int = repairs if card == Card.SACRED_REPAIRS else stacks.get(card, 0)
	for selection in _selected:
		if selection.card == card:
			count += 1
	return count


static func active_effect(card: int) -> SoulCardEffect:
	return ACTIVE_EFFECTS.effects.get(card)


func effective_damage(card: int, boss := false) -> float:
	var effect := active_effect(card)
	var base := effect.boss_damage if boss and effect.boss_damage > 0.0 else effect.damage
	return base * _damage_factor


func effective_heal_fraction(card: int) -> float:
	return active_effect(card).healing * _healing_factor


func effective_duration(card: int) -> float:
	var effect := active_effect(card)
	return effect.duration * (1.0 + relics.amount(&"echo_of_eternity", "duration")) if effect != null else 0.0


func _eligible(combat: ArenaCombat, hero_count: int) -> Array[int]:
	var cards: Array[int] = []
	cards.assign(OFFENSIVE)
	cards.append(Card.TOWER_RESTORATION)
	if hero_count > 0:
		cards.append_array(HERO_SUPPORT)
	if acquired_count(Card.SACRED_REPAIRS) < REPAIR_CAP:
		cards.append(Card.SACRED_REPAIRS)
	for card: int in PASSIVES:
		if acquired_count(card) < int(PASSIVES[card][1]):
			cards.append(card)
	_spawn_points.clear()
	if not _pending_recruits.is_empty():
		return cards
	var reserved: Array[Rect2] = []
	for selection in _selected:
		if selection.recruit != null:
			reserved.append(selection.footprint)
	var valid_tier := [true, true, true]
	for config in SoulRecruitment.CATALOG.classes:
		var point := combat.find_recruit_position(_recruitment.loadout_for(config.id), reserved)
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
	var army_factor: float = OFFER_BALANCE.army_multiplier(heroes) * recruitment_factor
	for index in cards.size():
		var card := cards[index]
		var category := category_of(card)
		var factor := 1.0
		if category == Category.CONTRACT or category == Category.RECRUIT:
			factor = army_factor
		elif card in [Card.DIVINE_HEALING, Card.SACRED_GROUND]:
			factor = 2.0 if hero_hp < 0.4 else (0.25 if hero_hp >= 1.0 else 1.0)
		elif card == Card.TOWER_RESTORATION:
			factor = 3.0 if tower_hp < 0.3 else (0.25 if tower_hp >= 1.0 else 1.0)
		result.append(OFFER_BALANCE.base_weights[category] * base_card_weights[index] / sum_by_category[category] * factor)
	return result


static func category_of(card: int) -> int:
	if card in OFFENSIVE:
		return Category.OFFENSIVE
	if card in HERO_SUPPORT or card == Card.TOWER_RESTORATION:
		return Category.SUPPORT
	if card == Card.SACRED_REPAIRS or card >= Card.FORTIFICATION:
		return Category.TOWER
	if PASSIVES.has(card):
		return Category.HERO_PASSIVE
	if RECRUIT_CLASSES.has(card):
		return Category.RECRUIT
	return Category.CONTRACT


static func radius(card: int) -> float:
	var rule := active_effect(card)
	return rule.radius if rule != null else 0.0
