extends "res://tests/soul_choices.gd"

const Relics := preload("res://scripts/session/relic_catalog.gd")
const VETERAN := [&"soulbound_ring", &"soul_of_the_ancients", &"black_iron_idol", &"heart_of_the_phoenix"]
const ARCANE := [&"ancient_grimoire", &"astral_prism", &"echo_of_eternity", &"ashen_lantern"]
const SANCTUARY := [&"crown_of_the_fallen", &"sanctuary_stone", &"eternal_ember", &"last_bastion"]
const HUNTERS := [&"demon_hunters_sigil", &"blade_of_the_fallen", &"runic_talisman", &"heart_of_the_phoenix"]

var _mastery: MasteryProgress
var _combat: ArenaCombat
var _choices: SoulChoices
var _tower: CombatTower


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("test"):
		quit(1)
		return
	_mastery = profile.mastery
	var covered: Array[StringName] = []
	for id in Relics.ids():
		_run([id])
		match id:
			&"soulbound_ring", &"soul_of_the_ancients", &"black_iron_idol", &"heart_of_the_phoenix":
				_veteran([id])
			&"ancient_grimoire", &"astral_prism", &"echo_of_eternity", &"ashen_lantern":
				_arcane([id])
			&"crown_of_the_fallen", &"sanctuary_stone", &"eternal_ember", &"last_bastion":
				_sanctuary([id])
			&"demon_hunters_sigil", &"blade_of_the_fallen", &"runic_talisman":
				_hunters([id])
			_:
				_remaining(id)
		covered.append(id)
		_combat.arena.free()
	for ids in [VETERAN, ARCANE, SANCTUARY, HUNTERS]:
		_run(ids)
		match ids:
			VETERAN: _veteran(ids)
			ARCANE: _arcane(ids)
			SANCTUARY: _sanctuary(ids)
			HUNTERS: _hunters(ids)
		_combat.arena.free()
	_check_lab_parity()
	_expect(covered.size() == 20, "cobertura individual dos 20 IDs")
	if not _failed:
		print("GODOT_RELIC_EFFECTS_OK 20/20 4/4")
	quit(1 if _failed else 0)


func _run(ids: Array) -> void:
	_expect(_mastery.restore_isolated([], [&"spell_power", &"spell_power_2", &"expanded_magic",
		&"soul_attunement", &"soul_attunement_2", &"soul_wisdom", &"arcane_knowledge", &"heroes_atk",
		&"drag_1", &"drag_2", &"drag_3", &"drag_4"]), "maestrias carregadas pelo caminho normal")
	var arena: AshenArena = JOURNEY.ARENA.instantiate()
	var journey := JOURNEY.prepare(arena)
	root.add_child(arena)
	_combat = arena.combat
	_tower = arena.tower
	_combat.starting_team = []
	_combat.enemy_ai = false
	_combat.hero_ai = false
	_combat.tower_attack = false
	_combat.reposition_interval = _mastery.resolve_reposition(5.0).values[&"ATTRIBUTE.reposition_interval"]
	_choices = SoulChoices.new(_mastery, 704, 10, 10, ids)
	_combat.soul_choices = _choices
	_combat.enable_hero_progression()
	_combat.start(ArenaCombat.Context.DIAGNOSTIC)
	_combat.set_physics_process(false)
	journey.begin()


func _recruit(id := &"knight") -> CombatHero:
	var setup := SoulRecruitment.new().loadout_for(id)
	return _combat.add_hero(_mastery.effective_hero(setup), Vector2(650, 340))


func _veteran(ids: Array) -> void:
	var hero := _recruit()
	var other := _recruit()
	var power := hero.effective_attack()
	_choices.stacks[Card.SOUL_GROWTH] = 3
	_choices.stacks[Card.WARRIORS_MIGHT] = 3
	_combat.apply_run_passives(_choices)
	var expected_xp := 2.0 if &"soulbound_ring" in ids else 1.75
	_combat.grant_event_xp(1.0)
	_near(hero.run_xp, expected_xp, "XP coletiva do comum")
	_combat.grant_event_xp(10.0)
	_near(other.run_xp, expected_xp * 11.0, "XP coletiva do chefe e duplicata")
	_near(hero.health.passive_reduction, 0.0, "Ídolo inativo antes de nível 5")
	_combat.hero_progression.grant(hero, _combat.hero_progression.thresholds[-1])
	_near(hero.effective_attack(), power * (1.85 if &"soul_of_the_ancients" in ids else 1.70),
		"Ancestrais aditivo com nível e três Warrior's Might")
	if &"soul_of_the_ancients" in ids:
		_near(hero.effective_attack(), 5.55, "referência Knight 2 + 1")
	var idol := 0.15 if &"black_iron_idol" in ids else 0.0
	_near(hero.health.passive_reduction, idol, "Ídolo no nível 5")
	hero.set_status(&"guardian_blessing", SkillStatus.new(8.0, 0, 0.58))
	var hp := hero.health.current
	hero.health.take_damage(1.0)
	_near(hp - hero.health.current, 1.0 - minf(0.60, 0.58 + idol), "cap combinado de redução")
	if &"heart_of_the_phoenix" in ids:
		hero.special_remaining = 3.0
		hero.health.take_damage(1000.0)
		other.health.take_damage(1000.0)
		_near(hero.health.current, hero.health.maximum * 0.3, "Fênix restaura exatamente 30%")
		_expect(hero.special_remaining == 3.0 and hero.run_level == 5 and hero.statuses.has(&"guardian_blessing")
			and not other.is_targetable() and _combat._hero_deaths == 1, "carga compartilhada sem limpar estado")
		var newcomer := _recruit()
		newcomer.health.take_damage(1000.0)
		_expect(not newcomer.is_targetable(), "recruta não restaura carga")


func _arcane(ids: Array) -> void:
	var echo := &"echo_of_eternity" in ids
	var grimoire := &"ancient_grimoire" in ids
	var prism := &"astral_prism" in ids
	var lantern := &"ashen_lantern" in ids
	var center := Vector2(650, 350)
	_combat.add_boss(center + Vector2.RIGHT * (125.0 if prism else 105.0))
	_near(_choices.effective_damage(Card.METEOR), 7.25 if grimoire else 6.0, "Meteor combina dano")
	_near(_choices.effective_radius(Card.METEOR), 130.0 if prism else 110.0, "raio por impacto")
	_choices._casting.activate(_combat, Card.INFERNO, _choices)
	var area := _combat.skills.persistent_areas.active[0]
	_near(area.duration, 6.25 if echo else 5.0, "duração do Fire Tornado")
	var count := [0]
	var pulse := func(_area: PersistentDamageAreas.Area, _amount: float, _periodic: bool) -> void: count[0] += 1
	_combat.skills.persistent_areas.advance(0.0, pulse)
	_expect(count[0] == 0, "sem pulso em t=0")
	_combat.skills.persistent_areas.advance(8.0, pulse)
	_expect(count[0] == (15 if echo else 12), "somente pulsos completos")
	var hero := _recruit()
	_choices._casting.activate(_combat, Card.BATTLE_FURY, _choices)
	_near(hero.statuses[&"battle_fury"].remaining, 12.5 if echo else 10.0, "duração do buff de carta")
	var threshold := 8.0 if lantern else 9.0
	_near(_choices.threshold, threshold, "limiar inicial com Attunement")
	_choices.absorb(60)
	_expect(_choices.total_ashes == 60, "Lanterna não altera Ashes")
	for index in range(2):
		_choices.offer_if_ready(_combat)
		var offer := _choices.offer.duplicate()
		_expect(not offer.is_empty(), "oferta por limiar")
		if offer.is_empty():
			return
		_choices.select(_combat, offer[0], _choices.offer_id)
		_near(_choices.threshold, threshold * float(index + 2), "próximo limiar aditivo")


func _sanctuary(ids: Array) -> void:
	var crown := &"crown_of_the_fallen" in ids
	var ember := &"eternal_ember" in ids
	var bastion := &"last_bastion" in ids
	var stone := &"sanctuary_stone" in ids
	var health := _tower.health
	var base := _tower.attribute_reference()
	_near(health.maximum, base.max_hp * (1.3 if crown else 1.0), "Coroa desde a preparação")
	_near(health.current, health.maximum, "torre inicialmente cheia")
	_near(_tower.attack_interval, base.attack_interval / (1.5 if bastion else 1.0), "bastião sem recrutas")
	var hero := _recruit()
	_near(_tower.attack_interval, base.attack_interval, "herói recrutado desativa Bastião")
	hero.health.take_damage(1000.0)
	_near(_tower.attack_interval, base.attack_interval / (1.5 if bastion else 1.0), "morte ativa Bastião")
	health.take_damage(health.maximum * 0.5)
	_near(_tower.effective_attack_damage(), base.attack_damage, "Ember estritamente abaixo de 50%")
	health.take_damage(0.1)
	_near(_tower.effective_attack_damage(), base.attack_damage * (1.3 if ember else 1.0), "Ember ativo")
	var before := health.current
	var boss := _combat.add_boss(Vector2(650, 350))
	boss.health.take_damage(1000.0)
	boss.health.take_damage(1000.0)
	_combat.advance(0.0)
	_near(health.current, before + (health.maximum * 0.15 if stone else 0.0), "cura única por baixa lógica")
	boss = _combat.add_boss(Vector2(650, 350))
	boss.health.take_damage(1000.0)
	health.take_damage(1000.0)
	_combat.advance(0.0)
	_expect(health.current == 0.0 and _combat.progress.outcome == RunProgress.Outcome.DEFEAT, "derrota simultânea prevalece")


func _hunters(ids: Array) -> void:
	var hero := _recruit()
	var scale := 1.20 if &"demon_hunters_sigil" in ids else 1.0
	var blade := 1.20 if &"blade_of_the_fallen" in ids else 1.0
	var boss := _combat.add_boss(Vector2(660, 350))
	var archer := _recruit(&"archer")
	var shot := archer.effective_attack() * archer.basic.damage * scale
	_combat.skills.basic_attack(archer, _combat, boss, true)
	archer.set_status(&"blessing", SkillStatus.new(5.0, 0, 0.75))
	var projectile := _combat.projectiles_layer.get_child(-1) as CombatProjectile
	var before_shot := boss.health.current
	projectile.advance(100.0)
	_near(before_shot - boss.health.current, shot, "snapshot do projétil preserva ATK e escopo do Sigilo")
	var before := boss.health.current
	boss.global_position = hero.global_position + Vector2(20, 0)
	_combat.skills.basic_attack(hero, _combat, boss, true)
	_combat.advance(hero.time_to_action_hit())
	_near(before - boss.health.current, hero.effective_attack() * scale * blade, "básico melee e bônus de chefe")
	var cdr := 0.15 if &"runic_talisman" in ids else 0.05
	_near(hero.skill_cdr, cdr, "Runic Talisman soma pontos de CDR")
	var basic_interval := hero.basic_interval()
	hero.set_skill_cdr(0.25)
	_choices.stacks[Card.ARCANE_MASTERY] = 3
	_combat.apply_run_passives(_choices)
	_near(hero.skill_cdr, 0.50 if &"runic_talisman" in ids else 0.45, "limite de CDR total")
	_near(hero.basic_interval(), basic_interval, "cadência básica independente de CDR")
	var mage_loadout := SoulRecruitment.new().loadout_for(&"mage")
	_mastery.hero_purchases.assign([&"hero.mage.arcane_ascension"])
	var mage := _combat.add_hero(_mastery.effective_hero(mage_loadout), Vector2(700, 360))
	_mastery.hero_purchases.clear()
	_expect(mage.run_level == 1 and mage.run_xp == 0.0, "recruta posterior começa no nível 1")
	_near(mage.skill_cdr, 0.25 + (0.10 if &"runic_talisman" in ids else 0.0),
		"Talisman com Hero Soul Mastery V, árvore global e carta")
	var summon_setup := SoulRecruitment.new().loadout_for(&"knight")
	var summon := _combat.add_hero(summon_setup, Vector2(670, 340), hero.spawn_id)
	_near(summon.boss_damage_scale(), 1.0, "sigilo não é aplicado diretamente às invocações")
	if &"heart_of_the_phoenix" in ids:
		summon.health.take_damage(1000.0)
		hero.health.take_damage(1000.0)
		_expect(not summon.is_targetable() and hero.is_targetable(), "invocação não consome Fênix")


func _remaining(id: StringName) -> void:
	var hero := _recruit(&"archer" if id == &"eye_of_the_hunt" else &"knight")
	match id:
		&"eye_of_the_hunt":
			_near(hero.attack_rate_multiplier(), 1.15, "Olho frequência ranged")
			_near(hero.effective_reach(), hero.loadout.resolved_profile().basic_reach * 1.15, "Olho alcance básico")
			_near(hero.skill_reach(), hero.loadout.resolved_profile().skill_reach, "Olho exclui skill")
		&"bloodstained_banner":
			var normal := hero.effective_attack()
			hero.health.take_damage(hero.health.maximum * 0.60)
			_near(hero.effective_attack(), normal, "Banner estritamente abaixo de 40%")
			hero.health.take_damage(0.1)
			hero.set_status(&"battle_fury", SkillStatus.new(10.0, 0, 0.30))
			_near(hero.effective_attack(), normal * 1.65, "Banner soma com Battle Fury")
			hero.health.heal(1.0)
			_near(hero.effective_attack(), normal * 1.30, "cura desativa Banner")
		&"ashen_chalice":
			var cleric := _recruit(&"cleric")
			_choices.stacks[Card.SACRED_DEVOTION] = 1
			hero.health.take_damage(hero.health.maximum * 0.9)
			var hp := hero.health.current
			_combat.skills.cast(cleric, _combat, true)
			_combat.advance(cleric.time_to_action_hit())
			_near(hero.health.current - hp, hero.health.maximum * cleric.skill.magnitude *
				(1.0 + _choices.amount(Card.SACRED_DEVOTION)) * 1.25, "cura produzida e recebida compõem")
			_combat.hero_progression.grant(hero, 15.0)
			_near(hero.health.current, hero.health.maximum, "level up restaura integralmente")
		&"forgotten_hourglass":
			_near(_combat.reposition_interval, 3.04, "Ampulheta com Tactical Command IV")
			_near(_choices.relics.reposition_interval(2.1), 2.0, "piso de reposicionamento")
		&"pact_of_rebirth":
			var cards: Array[int] = [Card.KNIGHT, Card.COMMON, Card.METEOR]
			var base := SoulChoices.weights_for(cards, 0, 3, 0.8, 0.8)
			var weighted := SoulChoices.weights_for(cards, 0, 3, 0.8, 0.8,
				1.0 + _choices.relics.amount(id, "weight_bonus"))
			_near(weighted[0], base[0] * 1.2, "peso de reencarnação")
			_near(weighted[1], base[1] * 1.2, "peso de contrato")
			_near(weighted[2], base[2], "peso ofensivo preservado")
			var chance: float = SoulChoices.OFFER_BALANCE.recruitment_probability(3)
			var modified: float = SoulChoices.OFFER_BALANCE.recruitment_probability(3,
				1.0 + _choices.relics.amount(id, "weight_bonus"))
			_near(modified / (1.0 - modified), chance / (1.0 - chance) * 1.2,
				"Pact of Rebirth preserva multiplicador nas chances do grupo")


func _check_lab_parity() -> void:
	var input := HUNTERS.duplicate()
	_run(input)
	input.clear()
	var hero := _recruit()
	_near(hero.boss_damage_scale(), 1.20, "snapshot não compartilha vetor de equipamento")
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _mastery
	root.add_child(lab)
	var team: Array[HeroLoadout] = [hero.loadout]
	_expect(lab.set_diagnostic_relics(HUNTERS), "Lab aceita quatro relíquias")
	lab._mastery.button_pressed = true
	lab.reset(team)
	var lab_hero := lab.combat.living_heroes()[0]
	_near(lab_hero.skill_cdr, hero.skill_cdr, "paridade de CDR")
	_near(lab_hero.boss_damage_scale(), hero.boss_damage_scale(), "paridade no dano contra chefe")
	lab_hero.health.take_damage(1000.0)
	_near(lab_hero.health.current, lab_hero.health.maximum * 0.3, "Fênix via Lab")
	lab.reset(team)
	lab_hero = lab.combat.living_heroes()[0]
	lab_hero.health.take_damage(1000.0)
	_expect(lab_hero.is_targetable() and not lab.combat.allows_profile_progress(), "Lab reinicia carga sem progresso")
	lab.free()
	_combat.arena.free()
