extends RefCounted

const R := preload("res://scripts/combat/attribute_resolver.gd")

# ID → classe, etapa, custo e título oficial.
const NODES := {
	&"hero.knight.iron_constitution": [&"knight", 1, 2, "Iron Constitution"],
	&"hero.knight.sword_mastery": [&"knight", 2, 3, "Sword Mastery"],
	&"hero.knight.wide_slash": [&"knight", 3, 5, "Wide Slash"],
	&"hero.knight.cleave_mastery": [&"knight", 4, 7, "Cleave Mastery"],
	&"hero.knight.iron_resolve": [&"knight", 5, 10, "Iron Resolve"],
	&"hero.archer.eagle_eye": [&"archer", 1, 2, "Eagle Eye"],
	&"hero.archer.swift_arrows": [&"archer", 2, 3, "Swift Arrows"],
	&"hero.archer.rapid_fire": [&"archer", 3, 5, "Rapid Fire"],
	&"hero.archer.deadly_precision": [&"archer", 4, 7, "Deadly Precision"],
	&"hero.archer.master_marksman": [&"archer", 5, 10, "Master Marksman"],
	&"hero.mage.arcane_knowledge": [&"mage", 1, 2, "Arcane Knowledge"],
	&"hero.mage.mana_flow": [&"mage", 2, 3, "Mana Flow"],
	&"hero.mage.lingering_magic": [&"mage", 3, 5, "Arcane Reach"],
	&"hero.mage.arcane_empowerment": [&"mage", 4, 7, "Arcane Empowerment"],
	&"hero.mage.arcane_ascension": [&"mage", 5, 10, "Arcane Ascension"],
	&"hero.assassin.shadow_step": [&"assassin", 1, 2, "Shadow Step"],
	&"hero.assassin.quick_hands": [&"assassin", 2, 3, "Quick Hands"],
	&"hero.assassin.sharpened_daggers": [&"assassin", 3, 5, "Sharpened Daggers"],
	&"hero.assassin.relentless_assassin": [&"assassin", 4, 7, "Relentless Assassin"],
	&"hero.assassin.lethal_blades": [&"assassin", 5, 10, "Lethal Blades"],
	&"hero.guardian.heavy_armor": [&"guardian", 1, 3, "Heavy Armor"],
	&"hero.guardian.heavy_impact": [&"guardian", 2, 5, "Heavy Impact"],
	&"hero.guardian.shield_expansion": [&"guardian", 3, 7, "Shield Expansion"],
	&"hero.guardian.reinforced_shield": [&"guardian", 4, 10, "Reinforced Shield"],
	&"hero.guardian.unbreakable_guard": [&"guardian", 5, 14, "Unbreakable Guard"],
	&"hero.barbarian.brute_strength": [&"barbarian", 1, 3, "Brute Strength"],
	&"hero.barbarian.blood_rush": [&"barbarian", 2, 5, "Blood Rush"],
	&"hero.barbarian.expanded_whirlwind": [&"barbarian", 3, 7, "Expanded Whirlwind"],
	&"hero.barbarian.furious_cleave": [&"barbarian", 4, 10, "Furious Cleave"],
	&"hero.barbarian.relentless_fury": [&"barbarian", 5, 14, "Relentless Fury"],
	&"hero.cleric.sacred_protection": [&"cleric", 1, 3, "Sacred Protection"],
	&"hero.cleric.greater_blessing": [&"cleric", 2, 5, "Greater Blessing"],
	&"hero.cleric.divine_reach": [&"cleric", 3, 7, "Divine Reach"],
	&"hero.cleric.holy_empowerment": [&"cleric", 4, 10, "Holy Empowerment"],
	&"hero.cleric.divine_devotion": [&"cleric", 5, 14, "Divine Devotion"],
	&"hero.firemage.flame_mastery": [&"firemage", 1, 3, "Flame Mastery"],
	&"hero.firemage.burning_embers": [&"firemage", 2, 5, "Burning Embers"],
	&"hero.firemage.greater_explosion": [&"firemage", 3, 7, "Greater Explosion"],
	&"hero.firemage.infernal_blast": [&"firemage", 4, 10, "Infernal Blast"],
	&"hero.firemage.fire_lord": [&"firemage", 5, 14, "Fire Lord"],
	&"hero.bard.resonance": [&"bard", 1, 3, "Resonance"],
	&"hero.bard.echoing_anthem": [&"bard", 2, 5, "Echoing Anthem"],
	&"hero.bard.lasting_melody": [&"bard", 3, 7, "Lasting Melody"],
	&"hero.bard.song_of_war": [&"bard", 4, 10, "Song of War"],
	&"hero.bard.eternal_symphony": [&"bard", 5, 14, "Eternal Symphony"],
	&"hero.paladin.divine_armor": [&"paladin", 1, 4, "Divine Armor"],
	&"hero.paladin.sacred_blade": [&"paladin", 2, 6, "Sacred Blade"],
	&"hero.paladin.radiant_judgment": [&"paladin", 3, 9, "Radiant Judgment"],
	&"hero.paladin.divine_aegis": [&"paladin", 4, 13, "Divine Aegis"],
	&"hero.paladin.sacred_resolve": [&"paladin", 5, 18, "Sacred Resolve"],
	&"hero.lancer.swift_advance": [&"lancer", 1, 4, "Swift Advance"],
	&"hero.lancer.piercing_spear": [&"lancer", 2, 6, "Piercing Spear"],
	&"hero.lancer.wide_thrust": [&"lancer", 3, 9, "Wide Thrust"],
	&"hero.lancer.lance_mastery": [&"lancer", 4, 13, "Lance Mastery"],
	&"hero.lancer.spear_supremacy": [&"lancer", 5, 18, "Spear Supremacy"],
	&"hero.druid.natural_vitality": [&"druid", 1, 4, "Natural Vitality"],
	&"hero.druid.thorn_expansion": [&"druid", 2, 6, "Thorn Expansion"],
	&"hero.druid.grasp_of_nature": [&"druid", 3, 9, "Grasp of Nature"],
	&"hero.druid.ancient_roots": [&"druid", 4, 13, "Ancient Roots"],
	&"hero.druid.ancient_grove": [&"druid", 5, 18, "Ancient Grove"],
	&"hero.necromancer.shadow_power": [&"necromancer", 1, 4, "Shadow Power"],
	&"hero.necromancer.dark_reach": [&"necromancer", 2, 6, "Dark Reach"],
	&"hero.necromancer.reinforced_bones": [&"necromancer", 3, 9, "Reinforced Bones"],
	&"hero.necromancer.undead_mastery": [&"necromancer", 4, 13, "Undead Mastery"],
	&"hero.necromancer.restless_dead": [&"necromancer", 5, 18, "Restless Dead"],
	&"hero.alchemist.light_equipment": [&"alchemist", 1, 4, "Light Equipment"],
	&"hero.alchemist.volatile_mixture": [&"alchemist", 2, 6, "Volatile Mixture"],
	&"hero.alchemist.concentrated_acid": [&"alchemist", 3, 9, "Concentrated Acid"],
	&"hero.alchemist.advanced_corrosion": [&"alchemist", 4, 13, "Advanced Corrosion"],
	&"hero.alchemist.perfect_formula": [&"alchemist", 5, 18, "Perfect Formula"],
}

const STAGE_V := {
	&"hero.knight.iron_resolve": [[R.Scope.ATTRIBUTE, &"mastery_damage_reduction", R.Operation.ADD, 0.05]],
	&"hero.archer.master_marksman": [[R.Scope.ATTRIBUTE, &"mastery_basic_damage", R.Operation.ADD, 0.10]],
	&"hero.mage.arcane_ascension": [[R.Scope.ATTRIBUTE, &"mastery_skill_cdr_bonus", R.Operation.ADD, 0.05]],
	&"hero.assassin.lethal_blades": [[R.Scope.ATTRIBUTE, &"mastery_basic_damage", R.Operation.ADD, 0.10]],
	&"hero.guardian.unbreakable_guard": [[R.Scope.ATTRIBUTE, &"mastery_damage_reduction", R.Operation.ADD, 0.08]],
	&"hero.barbarian.relentless_fury": [[R.Scope.ATTRIBUTE, &"mastery_basic_frequency", R.Operation.ADD, 0.10]],
	&"hero.cleric.divine_devotion": [[R.Scope.ATTRIBUTE, &"mastery_skill_cdr_bonus", R.Operation.ADD, 0.05]],
	&"hero.firemage.fire_lord": [[R.Scope.SKILL, &"damage", R.Operation.ADD_PERCENT, 0.10], [R.Scope.SKILL, &"secondary", R.Operation.ADD_PERCENT, 0.10]],
	&"hero.bard.eternal_symphony": [[R.Scope.ATTRIBUTE, &"mastery_skill_cdr_bonus", R.Operation.ADD, 0.05]],
	&"hero.paladin.sacred_resolve": [[R.Scope.ATTRIBUTE, &"mastery_damage_reduction", R.Operation.ADD, 0.08]],
	&"hero.lancer.spear_supremacy": [[R.Scope.ATTRIBUTE, &"mastery_basic_reach", R.Operation.ADD, 0.10]],
	&"hero.druid.ancient_grove": [[R.Scope.SKILL, &"duration", R.Operation.ADD, 1.00], [R.Scope.SKILL, &"hits", R.Operation.ADD, 1.00]],
	&"hero.necromancer.restless_dead": [[R.Scope.ATTRIBUTE, &"mastery_summon_frequency", R.Operation.ADD, 0.10]],
	&"hero.alchemist.perfect_formula": [[R.Scope.SKILL, &"pulse_limit_bonus", R.Operation.ADD, 2.00]],
}


static func prerequisites_met(id: StringName, legacy: Array, purchases: Array) -> bool:
	var node: Array = NODES[id]
	for prerequisite: StringName in NODES:
		var earlier: Array = NODES[prerequisite]
		if earlier[0] == node[0] and earlier[1] < node[1] \
				and prerequisite not in legacy and prerequisite not in purchases:
			return false
	return true


static func modifiers(class_id: StringName, purchases: Array[StringName]) -> Array[R.Modifier]:
	var result: Array[R.Modifier] = []
	for id in purchases:
		if not STAGE_V.has(id) or NODES[id][0] != class_id:
			continue
		for row: Array in STAGE_V[id]:
			result.append(R.Modifier.new(id, row[0], row[1], row[2], row[3], R.Stage.SCOPED, &"", 5))
	return result
