extends "res://tests/soul_choices.gd"

const NODES := MasteryProgress.HeroTree.NODES
const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
var fail_write := false


func _write(path: String, payload: Dictionary, validate: Callable) -> void:
	if not fail_write:
		ProgressSave.store(path, payload, true, validate)


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("hero-souls", _write):
		quit(1)
		return
	var snapshot := profile.snapshot()
	var dormant := snapshot.duplicate(true)
	dormant.awakened = []
	dormant.acquired = ["hero.knight.cleave_mastery"]
	_expect(profile._restore(dormant) and not profile.buy_hero_upgrade(&"hero.knight.iron_constitution")
		and profile.mastery.effective_hero(profile.recruitment.loadout_for(&"knight")).effective_skill.limit == 4,
		"direito legado fora de ordem em classe adormecida")
	dormant.awakened = [&"knight"]
	_expect(profile._restore(dormant) and not profile.buy_hero_upgrade(&"hero.knight.iron_resolve"),
		"etapa IV legada não preenche as lacunas")
	_expect(profile._restore(snapshot), "fixture original")
	fail_write = true
	_expect(not profile.buy_hero_upgrade(&"hero.knight.iron_constitution") and profile.snapshot() == snapshot,
		"reverte compra e saldo")
	fail_write = false
	profile.hero_souls = 1
	_expect(not profile.buy_hero_upgrade(&"hero.knight.iron_constitution"), "saldo insuficiente")
	profile.hero_souls = 553
	var mapped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/p09-1-mapa-migracao.json"))
	var ids: Array = []
	for row: Array in mapped.classes:
		var id := StringName(row[1])
		ids.append(id)
		_expect(NODES.has(id) and NODES[id][1] == row[2] and NODES[id][2] == row[5], String(id))
		if row[2] > 1:
			_expect(not profile.buy_hero_upgrade(id), "cadeia " + id)
	for id: StringName in ids:
		_expect(profile.buy_hero_upgrade(id) and not profile.buy_hero_upgrade(id), "compra única " + id)
	_expect(ids.size() == 70 and NODES.size() == 70 and profile.hero_souls == 0, "70 por 553")
	var reload := SoulContractProfile.new()
	_expect(reload.open("hero-souls") and reload.snapshot() == profile.snapshot(), "recarga")
	_expect(_effects(reload) == 14, "14 efeitos executados")
	if not _failed:
		print("GODOT_HERO_SOUL_MASTERY_OK 70/553 14/14")
	quit(1 if _failed else 0)


func _effects(profile: SoulContractProfile) -> int:
	var arena := _make_arena(profile.mastery)
	var combat := arena.combat
	combat.lightweight_enemies.common_collisions = false
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = profile.mastery
	root.add_child(lab)
	var executed := 0
	for id: StringName in MasteryProgress.HeroTree.STAGE_V:
		var class_id: StringName = NODES[id][0]
		var setup := profile.recruitment.loadout_for(class_id)
		var position := Vector2(500, 320)
		var hero := combat.add_hero(profile.mastery.effective_hero(setup), position)
		var lab_hero := lab.combat.add_hero(lab._loadout(setup.hero_class), position)
		var duplicate := profile.recruitment.spawn_loadout(combat, setup, Vector2(680, 480), profile.mastery)
		_expect(duplicate != null and duplicate != hero, "recruta independente " + id)
		if duplicate != null:
			_expect(hero.loadout.resolved_profile().attributes.values == duplicate.loadout.resolved_profile().attributes.values,
				"efeitos no recruta " + id)
			combat.remove_hero(duplicate)
		_expect(hero.loadout.resolved_profile().attributes.values == lab_hero.loadout.resolved_profile().attributes.values,
			"paridade " + id)
		var legacy_ids: Array[StringName] = []
		for node in profile.mastery.catalog.upgrades:
			if node.hero_id == class_id:
				legacy_ids.append(node.id)
		var legacy := profile.mastery.apply_individual(setup, legacy_ids)
		var skill := legacy.effective_skill
		_near(hero.loadout.attack_damage, legacy.attack_damage, "ATK independente " + id)
		match class_id:
			&"knight", &"guardian", &"paladin":
				var hp := hero.health.current
				hero.health.shield = 0.5
				hero.health.take_damage(1.5)
				_near(hp - hero.health.current, 0.95 if class_id == &"knight" else 0.92, "redução após escudo")
			&"archer", &"assassin":
				var target := _enemy_at(combat, position + Vector2(40, 0))
				combat.skills.basic_attack(hero, combat, target, true)
				if hero.action_execution != null:
					combat.advance(hero.action_execution.end_time)
				if class_id == &"archer":
					var flight := combat.projectiles_layer.get_child(-1) as CombatProjectile
					_near(flight.damage, legacy.attack_damage * 1.1, "dano básico no projétil")
					flight.free()
				else:
					_near(target.current_hp(), 50.0 - legacy.attack_damage * 1.1, "dano básico melee")
				_near(hero.skill.damage, skill.damage, "skill preservada")
			&"mage", &"cleric", &"bard":
				_near(hero.skill_cooldown(), skill.cooldown * (1.0 - legacy.mastery_cdr - 0.05), "CDR")
				_near(hero.attack_rate_multiplier(), 1.0, "frequência preservada")
			&"barbarian":
				_near(hero.attack_rate_multiplier(), 1.1, "frequência")
				_near(hero.skill_cooldown(), skill.cooldown, "skill preservada")
			&"lancer":
				_near(hero.effective_reach(), legacy.resolved_profile().basic_reach * 1.1, "alcance básico")
				_near(hero.skill_reach(), legacy.resolved_profile().skill_reach, "alcance skill")
			&"firemage":
				var primary := _enemy_at(combat, position + Vector2(40, 0))
				var secondary := _enemy_at(combat, position + Vector2(45, 0))
				_expect(combat.skills.cast(hero, combat, true), "Fire Nova")
				combat.advance(hero.time_to_action_hit())
				var nova_damage: float = hero.skill.damage + 2 * hero.skill.secondary * hero.skill.pulse_secondary_scale
				combat.skills.advance_damage_areas([primary, secondary], 1.5)
				_near(50.0 - primary.current_hp(), legacy.attack_damage * nova_damage, "Fire Nova")
				_near(primary.current_hp(), secondary.current_hp(), "Fire Nova em área")
			&"druid":
				var target := _enemy_at(combat, position + Vector2(40, 0))
				_expect(combat.skills.cast(hero, combat, true), "Nature's Grasp")
				combat.advance(hero.time_to_action_hit())
				var hp := target.current_hp()
				combat.skills.advance_damage_areas([target], 3.0)
				_near(hp - target.current_hp(), 3.0 * legacy.attack_damage * skill.secondary, "três pulsos")
				_near(hero.skill.damage, skill.damage, "impacto preservado")
				_expect(hero.skill.hits == 3, "três pulsos por círculo")
			&"necromancer":
				_expect(combat.skills.cast(hero, combat, true), "invoca esqueleto")
				combat.advance(hero.time_to_action_hit())
				var summon := combat._heroes.back() as CombatHero
				_expect(summon.summoner_id == hero.spawn_id, "dono")
				_near(summon.basic_interval(), summon.loadout.hero_class.attack_interval / 1.1, "frequência da invocação")
				_near(summon.health.maximum, hero.health.maximum * skill.magnitude, "snapshot HP")
				_near(summon.effective_attack(), hero.effective_attack() * skill.damage, "snapshot ATK")
				_near(summon.life_remaining, skill.duration, "vida útil")
			&"alchemist":
				var targets: Array[CombatTarget] = []
				var center := position + Vector2(40, 0)
				for index in 11:
					targets.append(_enemy_at(combat, center + Vector2(0, index)))
				_expect(combat.skills.cast(hero, combat, true), "Poison Flask")
				combat.advance(hero.time_to_action_hit())
				var flask := combat.projectiles_layer.get_child(-1) as CombatProjectile
				flask.advance(1.0)
				var before: Array[float] = []
				for target in targets:
					before.append(target.current_hp())
				_expect(before.count(50.0) == 3, "oito alvos no impacto")
				combat.skills.advance_damage_areas(targets, 1.0)
				var hits := 0
				for index in targets.size():
					hits += int(targets[index].current_hp() < before[index])
				_expect(hits == 10, "dez alvos no pulso")
		combat.remove_hero(hero)
		lab.combat.remove_hero(lab_hero)
		for target in combat.lightweight_enemies.live_targets().duplicate():
			target.take_damage(target.current_hp())
		executed += 1
	lab.free()
	arena.free()
	return executed


func _enemy_at(combat: ArenaCombat, position: Vector2) -> LightweightEnemy:
	var stats := EnemyStats.new()
	stats.max_hp = 50
	return combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], position, 1, stats)
