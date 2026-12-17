extends RefCounted

## Metadados e parâmetros de efeito das relíquias.
const ENTRIES := {
	&"demon_hunters_sigil": {"specialty": &"war", "name": {"en": "Demon Hunter's Sigil", "pt_BR": "Sigilo do Caçador de Demônios"},
		"description": {"en": "Heroes deal 20% more damage to bosses.", "pt_BR": "Heróis causam 20% a mais de dano contra chefes."},
		"effect": {"scope": "hero_vs_boss", "damage": 0.2}},
	&"blade_of_the_fallen": {"specialty": &"war", "name": {"en": "Blade of the Fallen", "pt_BR": "Lâmina dos Caídos"},
		"description": {"en": "Melee heroes deal 20% more basic attack damage.", "pt_BR": "Heróis corpo a corpo causam 20% a mais de dano em ataques básicos."},
		"effect": {"scope": "melee_basic", "damage": 0.2}},
	&"eye_of_the_hunt": {"specialty": &"war", "name": {"en": "Eye of the Hunt", "pt_BR": "Olho da Caçada"},
		"description": {"en": "Ranged heroes gain 15% basic attack speed and range.", "pt_BR": "Heróis de combate a distância ganham 15% de velocidade e alcance dos ataques básicos."},
		"effect": {"scope": "ranged_basic", "frequency": 0.15, "reach": 0.15}},
	&"bloodstained_banner": {"specialty": &"war", "name": {"en": "Bloodstained Banner", "pt_BR": "Estandarte Ensanguentado"},
		"description": {"en": "Heroes gain 35% Attack while below 40% health.", "pt_BR": "Heróis ganham 35% de Ataque enquanto estiverem com menos de 40% de vida."},
		"effect": {"scope": "hero", "attack": 0.35, "hp_below": 0.4}},
	&"ashen_chalice": {"specialty": &"protection", "name": {"en": "Ashen Chalice", "pt_BR": "Cálice das Cinzas"},
		"description": {"en": "Heroes receive 25% more healing, excluding level-up healing.", "pt_BR": "Heróis recebem 25% a mais de cura, exceto ao subir de nível."},
		"effect": {"scope": "hero", "heal_received": 0.25, "exclude_level_up": true}},
	&"heart_of_the_phoenix": {"specialty": &"protection", "name": {"en": "Heart of the Phoenix", "pt_BR": "Coração da Fênix"},
		"description": {"en": "Prevents the first hero death per battle, restoring 30% of their maximum health.", "pt_BR": "Evita a primeira morte de um herói por batalha, restaurando sua vida para 30% do máximo."},
		"effect": {"scope": "hero_fatal_damage", "heal_to": 0.3, "charges_per_run": 1}},
	&"black_iron_idol": {"specialty": &"protection", "name": {"en": "Black Iron Idol", "pt_BR": "Ídolo de Ferro Negro"},
		"description": {"en": "Level 5 heroes take 15% less damage.", "pt_BR": "Heróis de nível 5 recebem 15% a menos de dano."},
		"effect": {"scope": "hero", "damage_reduction": 0.15, "level": 5}},
	&"forgotten_hourglass": {"specialty": &"protection", "name": {"en": "Forgotten Hourglass", "pt_BR": "Ampulheta Esquecida"},
		"description": {"en": "Reduces hero reposition cooldown by 20%, down to 2 seconds.", "pt_BR": "Reduz em 20% o tempo de espera entre reposicionamentos, respeitando o mínimo de 2 segundos."},
		"effect": {"scope": "reposition", "cooldown_reduction": 0.2}},
	&"crown_of_the_fallen": {"specialty": &"sanctuary", "name": {"en": "Crown of the Fallen", "pt_BR": "Coroa dos Caídos"},
		"description": {"en": "The tower starts with 30% more maximum health.", "pt_BR": "A torre inicia a batalha com 30% a mais de vida máxima."},
		"effect": {"scope": "tower", "initial_max_hp": 0.3}},
	&"eternal_ember": {"specialty": &"sanctuary", "name": {"en": "Eternal Ember", "pt_BR": "Brasa Eterna"},
		"description": {"en": "The tower deals 30% more damage while below 50% health.", "pt_BR": "A torre causa 30% a mais de dano enquanto estiver com menos de 50% de vida."},
		"effect": {"scope": "tower", "attack": 0.3, "hp_below": 0.5}},
	&"sanctuary_stone": {"specialty": &"sanctuary", "name": {"en": "Sanctuary Stone", "pt_BR": "Pedra do Santuário"},
		"description": {"en": "The tower recovers 15% of its maximum health after each boss defeat.", "pt_BR": "A torre recupera 15% da vida máxima a cada chefe derrotado."},
		"effect": {"scope": "living_tower_on_boss_defeat", "heal_max_hp_fraction": 0.15}},
	&"last_bastion": {"specialty": &"sanctuary", "name": {"en": "Last Bastion", "pt_BR": "Último Bastião"},
		"description": {"en": "The tower attacks 50% faster while no recruited heroes are alive.", "pt_BR": "A torre ataca 50% mais rápido enquanto não houver heróis recrutados vivos."},
		"effect": {"scope": "tower", "frequency": 0.5, "living_recruited_heroes": 0}},
	&"ancient_grimoire": {"specialty": &"arcane", "name": {"en": "Ancient Grimoire", "pt_BR": "Grimório Ancestral"},
		"description": {"en": "Offensive active cards deal 25% more damage.", "pt_BR": "Cartas ativas ofensivas causam 25% a mais de dano."},
		"effect": {"scope": "active_offensive_card", "damage": 0.25}},
	&"astral_prism": {"specialty": &"arcane", "name": {"en": "Astral Prism", "pt_BR": "Prisma Astral"},
		"description": {"en": "Increases the effect radius of targeted active cards by 20%.", "pt_BR": "Aumenta em 20% o raio de efeito das cartas ativas direcionadas."},
		"effect": {"scope": "targeted_active_card", "radius": 0.2}},
	&"runic_talisman": {"specialty": &"arcane", "name": {"en": "Runic Talisman", "pt_BR": "Talismã Rúnico"},
		"description": {"en": "Grants heroes 10 additional percentage points of special ability cooldown reduction.", "pt_BR": "Concede aos heróis 10 pontos percentuais adicionais de redução da recarga das habilidades especiais."},
		"effect": {"scope": "hero_skill", "cooldown_reduction_pp": 0.1}},
	&"echo_of_eternity": {"specialty": &"arcane", "name": {"en": "Echo of Eternity", "pt_BR": "Eco da Eternidade"},
		"description": {"en": "Area effects and temporary bonuses from active cards last 25% longer.", "pt_BR": "Efeitos de área e bônus temporários de cartas ativas duram 25% a mais."},
		"effect": {"scope": "active_card_area_and_buff", "duration": 0.25}},
	&"soulbound_ring": {"specialty": &"soul", "name": {"en": "Soulbound Ring", "pt_BR": "Anel das Almas Vinculadas"},
		"description": {"en": "Heroes gain 25% more shared experience.", "pt_BR": "Heróis recebem 25% a mais de experiência compartilhada."},
		"effect": {"scope": "collective_hero_xp", "multiplier_bonus": 0.25}},
	&"ashen_lantern": {"specialty": &"soul", "name": {"en": "Ashen Lantern", "pt_BR": "Lanterna das Cinzas"},
		"description": {"en": "The Soul Bar requires 10% fewer Ashes to unlock card choices.", "pt_BR": "A Barra de Almas exige 10% menos Cinzas para liberar escolhas de cartas."},
		"effect": {"scope": "soul_bar", "threshold_reduction": 0.1}},
	&"pact_of_rebirth": {"specialty": &"soul", "name": {"en": "Pact of Rebirth", "pt_BR": "Pacto do Renascimento"},
		"description": {"en": "Increases the draw weight of Hero Recruitment and Soul Contract cards by 20%.", "pt_BR": "Aumenta em 20% o peso no sorteio de cartas de Recrutamento de Heróis e Contratos de Alma."},
		"effect": {"scope": "recruitment_and_contract_cards", "weight_bonus": 0.2}},
	&"soul_of_the_ancients": {"specialty": &"soul", "name": {"en": "Soul of the Ancients", "pt_BR": "Alma dos Ancestrais"},
		"description": {"en": "Level 5 heroes gain 15% more Attack.", "pt_BR": "Heróis de nível 5 ganham 15% a mais de Ataque."},
		"effect": {"scope": "living_hero", "attack": 0.15, "level": 5}},
}


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(ENTRIES.keys())
	return result


static func localized(id: StringName, field: String) -> String:
	return TranslationServer.translate("RELIC_" + id.to_upper() + "_" + field.to_upper())


static func metadata(id: StringName) -> Dictionary:
	var item: Dictionary = ENTRIES.get(id, {})
	return item.duplicate(true)
