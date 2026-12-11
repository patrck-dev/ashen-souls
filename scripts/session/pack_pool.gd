class_name PackPool
extends Resource

@export var classes: Array[HeroConfig]


func find_class(id: StringName) -> HeroConfig:
	for config in classes:
		if config.id == id:
			return config
	return null


func draw_for_packs(seed_value: int, packs: Array[PackDefinition],
		tier_bonuses: Dictionary[PackDefinition.Type, int] = {},
		rng: RandomNumberGenerator = null) -> Array[HeroLoadout]:
	var by_id: Dictionary[StringName, HeroConfig] = {}
	for config in classes:
		if not config or config.id.is_empty() or by_id.has(config.id) or not config.texture:
			return []
		if config.tier < 1 or config.tier > HeroConfig.TIER_HP.size():
			return []
		by_id[config.id] = config

	var groups: Dictionary[PackDefinition, Array] = {}
	var weights_by_pack: Dictionary[PackDefinition, PackedFloat32Array] = {}
	var definitions: Dictionary[PackDefinition.Type, PackDefinition] = {}
	for pack in packs:
		if not pack or (definitions.has(pack.type) and definitions[pack.type] != pack):
			return []
		if groups.has(pack):
			continue
		if not pack.is_valid() or pack.eligibility.is_empty():
			return []
		var tiers: Array[Array] = [[], [], []]
		for id in pack.eligibility:
			var mask: int = pack.eligibility[id]
			if not by_id.has(id) or mask < 1 or mask > 7:
				return []
			var config := by_id[id]
			tiers[config.tier - 1].append(config)
		for index in tiers.size():
			if pack.tier_weights[index] > 0.0 and tiers[index].is_empty():
				return []
		groups[pack] = tiers
		var highest := -1
		for index in tiers.size():
			if not tiers[index].is_empty():
				highest = index
		weights_by_pack[pack] = pack.adjusted_weights(highest, tier_bonuses.get(pack.type, 0))
		definitions[pack.type] = pack

	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = seed_value
	var result: Array[HeroLoadout] = []
	for pack in packs:
		var tier := rng.rand_weighted(weights_by_pack[pack])
		if tier < 0:
			return []
		var candidates: Array = groups[pack][tier]
		if candidates.is_empty():
			return []
		var config: HeroConfig = candidates[rng.randi_range(0, candidates.size() - 1)]
		var rarities: Array[HeroLoadout.Rarity] = []
		for rarity in [HeroLoadout.Rarity.COMMON, HeroLoadout.Rarity.RARE, HeroLoadout.Rarity.EPIC]:
			if pack.allows(config.id, rarity):
				rarities.append(rarity)
		var setup := HeroLoadout.new()
		setup.hero_class = config
		setup.rarity = rarities[rng.randi_range(0, rarities.size() - 1)]
		result.append(setup)
	return result
