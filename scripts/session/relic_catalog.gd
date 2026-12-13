extends RefCounted

## Metadados e parâmetros de efeito das relíquias.
const ENTRIES := {
	&"demon_hunters_sigil": {"specialty": &"war", "name": {"en": "Demon Hunter's Sigil", "pt_BR": "Sigilo do Caçador de Demônios"},
		"description": {"en": "+20% hero damage against bosses.", "pt_BR": "+20% dano causado por heróis contra chefes."},
		"effect": {"scope": "hero_vs_boss", "damage": 0.2}},
	&"blade_of_the_fallen": {"specialty": &"war", "name": {"en": "Blade of the Fallen", "pt_BR": "Lâmina dos Caídos"},
		"description": {"en": "+20% melee hero basic attack damage.", "pt_BR": "+20% dano de ataques básicos de heróis melee."},
		"effect": {"scope": "melee_basic", "damage": 0.2}},
	&"eye_of_the_hunt": {"specialty": &"war", "name": {"en": "Eye of the Hunt", "pt_BR": "Olho da Caçada"},
		"description": {"en": "+15% ranged hero basic attack frequency and reach.", "pt_BR": "+15% frequência e +15% alcance de ataques básicos de heróis ranged."},
		"effect": {"scope": "ranged_basic", "frequency": 0.15, "reach": 0.15}},
	&"bloodstained_banner": {"specialty": &"war", "name": {"en": "Bloodstained Banner", "pt_BR": "Estandarte Ensanguentado"},
		"description": {"en": "+35% hero ATK while below 40% maximum HP.", "pt_BR": "+35% ATK enquanto o herói vivo estiver abaixo de 40% do HP máximo."},
		"effect": {"scope": "hero", "attack": 0.35, "hp_below": 0.4}},
	&"ashen_chalice": {"specialty": &"protection", "name": {"en": "Ashen Chalice", "pt_BR": "Cálice das Cinzas"},
		"description": {"en": "+25% healing received by heroes, excluding full healing on level up.", "pt_BR": "+25% cura recebida pelos heróis, exceto restauração integral por level up."},
		"effect": {"scope": "hero", "heal_received": 0.25, "exclude_level_up": true}},
	&"heart_of_the_phoenix": {"specialty": &"protection", "name": {"en": "Heart of the Phoenix", "pt_BR": "Coração da Fênix"},
		"description": {"en": "Prevent the first hero death each run and restore that hero to 30% maximum HP.", "pt_BR": "Intercepta a primeira morte de um herói da run e restaura 30% do HP máximo; uma ativação global por partida."},
		"effect": {"scope": "hero_fatal_damage", "heal_to": 0.3, "charges_per_run": 1}},
	&"black_iron_idol": {"specialty": &"protection", "name": {"en": "Black Iron Idol", "pt_BR": "Ídolo de Ferro Negro"},
		"description": {"en": "15% damage reduction for level 5 heroes.", "pt_BR": "15% de redução de dano recebido por heróis no nível 5."},
		"effect": {"scope": "hero", "damage_reduction": 0.15, "level": 5}},
	&"forgotten_hourglass": {"specialty": &"protection", "name": {"en": "Forgotten Hourglass", "pt_BR": "Ampulheta Esquecida"},
		"description": {"en": "−20% global hero reposition cooldown.", "pt_BR": "Reduz em 20% o cooldown global de reposicionamento dos heróis."},
		"effect": {"scope": "reposition", "cooldown_reduction": 0.2}},
	&"crown_of_the_fallen": {"specialty": &"sanctuary", "name": {"en": "Crown of the Fallen", "pt_BR": "Coroa dos Caídos"},
		"description": {"en": "+30% initial tower maximum HP.", "pt_BR": "+30% HP máximo inicial da torre."},
		"effect": {"scope": "tower", "initial_max_hp": 0.3}},
	&"eternal_ember": {"specialty": &"sanctuary", "name": {"en": "Eternal Ember", "pt_BR": "Brasa Eterna"},
		"description": {"en": "+30% tower damage while below 50% maximum HP.", "pt_BR": "+30% dano da torre enquanto estiver abaixo de 50% do HP máximo."},
		"effect": {"scope": "tower", "attack": 0.3, "hp_below": 0.5}},
	&"sanctuary_stone": {"specialty": &"sanctuary", "name": {"en": "Sanctuary Stone", "pt_BR": "Pedra do Santuário"},
		"description": {"en": "On boss defeat, heal the living tower for 15% maximum HP.", "pt_BR": "Ao derrotar um chefe, restaura 15% do HP máximo da torre viva."},
		"effect": {"scope": "living_tower_on_boss_defeat", "heal_max_hp_fraction": 0.15}},
	&"last_bastion": {"specialty": &"sanctuary", "name": {"en": "Last Bastion", "pt_BR": "Último Bastião"},
		"description": {"en": "+50% tower attack frequency while no recruited hero is alive.", "pt_BR": "+50% frequência de ataque da torre enquanto não houver herói recrutado vivo."},
		"effect": {"scope": "tower", "frequency": 0.5, "living_recruited_heroes": 0}},
	&"ancient_grimoire": {"specialty": &"arcane", "name": {"en": "Ancient Grimoire", "pt_BR": "Grimório Ancestral"},
		"description": {"en": "+25% damage from active offensive cards, including impacts and pulses.", "pt_BR": "+25% dano de cartas Active Offensive, impactos e pulsos."},
		"effect": {"scope": "active_offensive_card", "damage": 0.25}},
	&"astral_prism": {"specialty": &"arcane", "name": {"en": "Astral Prism", "pt_BR": "Prisma Astral"},
		"description": {"en": "+20% radius of targeted active area cards.", "pt_BR": "+20% raio de cartas ativas direcionadas por área."},
		"effect": {"scope": "targeted_active_card", "radius": 0.2}},
	&"runic_talisman": {"specialty": &"arcane", "name": {"en": "Runic Talisman", "pt_BR": "Talismã Rúnico"},
		"description": {"en": "+10 percentage points of hero skill cooldown reduction.", "pt_BR": "+10 pontos percentuais de Skill CDR de todos os heróis."},
		"effect": {"scope": "hero_skill", "cooldown_reduction_pp": 0.1}},
	&"echo_of_eternity": {"specialty": &"arcane", "name": {"en": "Echo of Eternity", "pt_BR": "Eco da Eternidade"},
		"description": {"en": "+25% duration of persistent areas and temporary buffs from active cards.", "pt_BR": "+25% duração de áreas persistentes e buffs temporários de cartas ativas."},
		"effect": {"scope": "active_card_area_and_buff", "duration": 0.25}},
	&"soulbound_ring": {"specialty": &"soul", "name": {"en": "Soulbound Ring", "pt_BR": "Anel das Almas Vinculadas"},
		"description": {"en": "+25% shared hero XP.", "pt_BR": "+25% XP coletiva recebida pelos heróis."},
		"effect": {"scope": "collective_hero_xp", "multiplier_bonus": 0.25}},
	&"ashen_lantern": {"specialty": &"soul", "name": {"en": "Ashen Lantern", "pt_BR": "Lanterna das Cinzas"},
		"description": {"en": "−10% of each Soul Bar threshold. Ashes gained remain the same.", "pt_BR": "−10% capacidade necessária de cada Soul Bar, sem modificar Ashes obtidas."},
		"effect": {"scope": "soul_bar", "threshold_reduction": 0.1}},
	&"pact_of_rebirth": {"specialty": &"soul", "name": {"en": "Pact of Rebirth", "pt_BR": "Pacto do Renascimento"},
		"description": {"en": "+40% weight for Hero Recruitment and Soul Contract cards.", "pt_BR": "+40% peso das categorias Hero Recruitment e Soul Contract."},
		"effect": {"scope": "recruitment_and_contract_cards", "weight_bonus": 0.4}},
	&"soul_of_the_ancients": {"specialty": &"soul", "name": {"en": "Soul of the Ancients", "pt_BR": "Alma dos Ancestrais"},
		"description": {"en": "+15% ATK for living level 5 heroes.", "pt_BR": "+15% ATK adicional dos heróis vivos no nível 5."},
		"effect": {"scope": "living_hero", "attack": 0.15, "level": 5}},
}


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(ENTRIES.keys())
	return result


static func localized(id: StringName, field: String) -> String:
	var translations: Dictionary = ENTRIES[id][field]
	var language := "pt_BR" if TranslationServer.get_locale().begins_with("pt") else "en"
	return translations.get(language, translations.get("en", ""))


static func metadata(id: StringName) -> Dictionary:
	var item: Dictionary = ENTRIES.get(id, {})
	return item.duplicate(true)
