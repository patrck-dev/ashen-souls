class_name SoulRecruitment
extends RefCounted

const CATALOG: PackPool = preload("res://data/packs/tier_pool.tres")

## Peso ausente vale 1. Zero exclui a classe, sem atravessar tiers.
var class_weights: Dictionary[StringName, float] = {}


func draw(tier: int, rng: RandomNumberGenerator) -> HeroLoadout:
	var eligible: Array[HeroConfig] = []
	var weights := PackedFloat32Array()
	for config in CATALOG.classes:
		if config.tier != tier:
			continue
		var weight: float = class_weights.get(config.id, 1.0)
		if is_finite(weight) and weight > 0.0:
			eligible.append(config)
			weights.append(weight)
	if eligible.is_empty():
		return null
	return loadout_for(eligible[rng.rand_weighted(weights)].id)


func loadout_for(class_id: StringName) -> HeroLoadout:
	var config := CATALOG.find_class(class_id)
	if config == null:
		return null
	var setup := HeroLoadout.new()
	setup.hero_class = config
	# LEGACY é o sentinela do resolver para ausência de bônus de raridade.
	return setup


## Entrada sem loja para futuros produtores de recrutamento em combate.
func recruit(combat: ArenaCombat, tier: int, position: Vector2,
		rng: RandomNumberGenerator, mastery: MasteryProgress) -> CombatHero:
	if combat.session_context() == ArenaCombat.Context.INACTIVE:
		return null
	var state := rng.state
	var setup := draw(tier, rng)
	if setup == null:
		return null
	var hero := spawn_loadout(combat, setup, position, mastery)
	if hero == null:
		rng.state = state
	return hero


func spawn_loadout(combat: ArenaCombat, setup: HeroLoadout, position: Vector2,
		mastery: MasteryProgress) -> CombatHero:
	if combat.session_context() == ArenaCombat.Context.INACTIVE or setup == null or not position.is_finite():
		return null
	return combat.add_hero(mastery.effective_hero(setup), position, 0, true, combat.session_context() == ArenaCombat.Context.RUN)
