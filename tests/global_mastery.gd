extends "res://tests/soul_choices.gd"

const NODES := MasteryProgress.GlobalTree.NODES
var reject_write := false


func _write(path: String, payload: Dictionary, validate: Callable) -> void:
	if not reject_write:
		ProgressSave.store(path, payload, true, validate)


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("global", _write):
		quit(1)
		return
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/p09-1-mapa-migracao.json"))
	_expect(profile.buy(1) and profile.prepare(704), "reserva antes de ampliar estoque")
	var balance := profile.ashes
	profile.ashes = 4
	_expect(not profile.buy_upgrade(&"capacity_1") and profile.ashes == 4, "saldo insuficiente")
	profile.ashes = balance
	profile.in_combat = true
	_expect(not profile.buy_upgrade(&"capacity_1"), "compra bloqueada em combate")
	profile.in_combat = false
	var frozen := profile.snapshot()
	reject_write = true
	_expect(not profile.buy_upgrade(&"offer_1") and profile.snapshot() == frozen
		and profile.shop.offer_count() == 2, "rollback integral")
	reject_write = false
	_expect(not profile.buy_upgrade(&"invalid"), "ID desconhecido")
	for row: Array in map.globais:
		var id := StringName(row[1])
		_expect(NODES[id][0] == row[5] and String(NODES[id][1]) == str(row[8] if row[8] != null else ""), "catálogo " + id)
		if row[8] != null:
			_expect(not profile.buy_upgrade(id), "cadeia fechada " + id)
	var purchased := 0
	var total := 0
	for id: StringName in NODES:
		var before := profile.ashes
		if id in MasteryProgress.GlobalTree.RELIC_SLOTS:
			# A cadeia de slots tem orçamento e teste transacional próprios na P11.3.
			continue
		_expect(profile.buy_upgrade(id) and not profile.buy_upgrade(id), "compra única " + id)
		_expect(profile.ashes == before - NODES[id][0], "preço " + id)
		total += before - profile.ashes
		purchased += 1
		_observe(profile, id)
	_expect(purchased == 39 and total == 7955 and profile.ashes == 0, "39 compras")
	var reload := SoulContractProfile.new()
	_expect(reload.open("global") and reload.snapshot() == profile.snapshot()
		and reload.snapshot().draw_state == frozen.draw_state and reload.snapshot().prepared == frozen.prepared
		and reload.shop.purchased_slots() == [1] and reload.shop.coins == 17, "recarga e reserva")
	_check_composition(reload)
	_check_compatibility()
	if not _failed:
		print("GODOT_GLOBAL_MASTERY_OK 39/39 7955")
	quit(1 if _failed else 0)


func _observe(profile: SoulContractProfile, id: StringName) -> void:
	var index := int(String(id).get_slice("_", 1))
	if id.begins_with("capacity_"):
		_expect(profile.shop.max_coins == [7,9,11,13,15,17,20][index - 1] and profile.shop.coins == profile.shop.max_coins - 3, id)
	elif id.begins_with("offer_"):
		_expect(profile.shop.offer_count() == index + 2 and profile.shop.offer(index + 1).type == [1,0,1,2,1,0,1,2][index - 1], id)
	elif id.begins_with("drag_"):
		_near(profile.mastery.resolve_reposition(5.0).values[&"ATTRIBUTE.reposition_interval"], 5.0 - index * 0.3, id)
	elif id.begins_with("tower_") or id.begins_with("spell_power") or id.begins_with("soul_attunement"):
		var arena := _make_arena(profile.mastery)
		var tower := arena.tower
		var choices := arena.combat.soul_choices
		var steps := 2 if id.ends_with("_2") else 1
		if id.begins_with("tower_hp"):
			_near(tower.health.maximum, 120.0 * (1.0 + 0.15 * steps), id)
		elif id.begins_with("tower_atk_spd"):
			_near(tower.attack_interval, 0.6 / (1.0 + 0.1 * steps), id)
		elif id.begins_with("tower_atk"):
			_near(tower.effective_attack_damage(), 3.0 * (1.0 + 0.1 * steps), id)
		elif id.begins_with("soul_attunement"):
			_near(choices.threshold, 10.0 - 0.5 * steps, id)
			choices.absorb(11)
			choices.offer_if_ready(arena.combat)
			choices.offer.assign([Card.SACRED_REPAIRS])
			_expect(choices.select(arena.combat, Card.SACRED_REPAIRS, choices.offer_id), id)
			_near(choices.threshold, 20.0 - steps, id)
			_near(choices.bar_ashes, 1.0 + 0.5 * steps, id)
		else:
			_meteor(arena, 5.0 + steps * 0.5, 0.0)
		arena.free()


func _meteor(arena: AshenArena, damage: float, offset: float) -> void:
	var combat := arena.combat
	var choices := combat.soul_choices
	var rng := RandomNumberGenerator.new()
	rng.state = choices._casting._rng.state
	var effect := SoulChoices.active_effect(Card.METEOR)
	var point := SoulCardTargeting.resolve(combat, effect.target,
		choices.effective_radius(Card.METEOR), rng).center
	var stats := EnemyStats.new()
	stats.max_hp = 50
	var enemy := combat.lightweight_enemies.spawn(CATALOG.lightweight_pool[0], point + Vector2(offset, 0), 1, stats)
	_pick(combat, Card.METEOR, Vector2.ZERO)
	_near(enemy.current_hp(), 50.0, "Meteor aguarda o impacto")
	combat.advance(effect.sprite.event_delay())
	_near(enemy.current_hp(), 50.0 - damage, "dano do primeiro Meteor com maestria")


func _check_composition(profile: SoulContractProfile) -> void:
	var arena := _make_arena(profile.mastery, profile)
	var combat := arena.combat
	var choices := combat.soul_choices
	combat.enable_hero_progression()
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = profile.mastery
	root.add_child(lab)
	var base := profile.recruitment.loadout_for(&"archer")
	var archer := profile.mastery.effective_hero(base)
	_near(archer.max_hp, base.max_hp + 1, "HP")
	_near(archer.attack_damage, base.attack_damage + 1, "ATK")
	_near(archer.move_speed, base.move_speed + base.hero_class.move_speed * base.hero_class.percent_per_point, "MOVE")
	_near(archer.attack_reach, base.attack_reach + base.hero_class.attack_reach * base.hero_class.percent_per_point, "REACH")
	_near(archer.projectile_speed, base.projectile_speed * 1.1, "projétil")
	var setup := profile.recruitment.loadout_for(&"knight")
	var hero := combat.add_hero(profile.mastery.effective_hero(setup), Vector2(500, 320))
	var other := lab.combat.add_hero(lab._loadout(setup.hero_class), hero.global_position)
	_near(other.effective_attack(), hero.effective_attack(), "Lab ATK")
	_near(other.skill_cdr, 0.05, "CDR")
	_near(hero.skill_cdr, other.skill_cdr, "Lab CDR")
	_near(hero._basic_clock_rate, 1.1, "frequência")
	_near(other._basic_clock_rate, hero._basic_clock_rate, "Lab frequência")
	_near(lab.arena.tower.effective_attack_damage(), arena.tower.effective_attack_damage(), "Lab torre")
	_near(lab.combat.reposition_interval, 3.8, "Lab drag")
	choices.stacks[Card.SOUL_GROWTH] = 1
	choices.stacks[Card.WARRIORS_MIGHT] = 3
	combat.apply_run_passives(choices)
	combat._award_collective_xp(1, &"boss", EnemySpecies.Kind.BOSS, ArenaCombat.Context.DIAGNOSTIC)
	_near(hero.run_xp, 13.5, "XP coletiva")
	combat.hero_progression.grant(hero, combat.hero_progression.thresholds[-1])
	_near(hero.effective_attack(), 5.1, "Knight nível 5")
	_near(choices.effective_radius(Card.METEOR), 110, "mira")
	_meteor(arena, 6.0, 105.0)
	var health := arena.tower.health
	health.current = 1.0
	_pick(combat, Card.TOWER_RESTORATION, Vector2.ZERO)
	_near(health.current, 1.0 + health.maximum * 0.30 * 1.10, "cura da torre com maestria")
	hero.health.current = 1.0
	_pick(combat, Card.DIVINE_HEALING, Vector2.ZERO)
	_near(hero.health.current, 1.0, "Divine Healing aguarda o primeiro pulso")
	combat.advance(1.0)
	_near(hero.health.current, 1.0 + hero.health.maximum * 0.10 * 1.10, "pulso de cura com maestria")
	hero.health.current = 1.0
	_pick(combat, Card.SACRED_GROUND, Vector2.ZERO)
	_near(hero.health.current, hero.health.maximum, "Sacred Ground completa o HP imediatamente")
	choices.stacks[Card.ARCANE_MASTERY] = 3
	choices.stacks[Card.BATTLE_TEMPO] = 2
	choices.stacks[Card.TOWER_MIGHT] = 1
	combat.apply_run_passives(choices)
	_near(hero.skill_cdr, 0.20, "CDR aditivo")
	_near(hero.attack_rate_multiplier(), 1.30, "frequência aditiva")
	_near(arena.tower.effective_attack_damage(), 4.05, "torre e passiva somadas")
	_near(hero.basic_interval(), setup.attack_interval * 0.80, "redução direta aplicada uma vez")
	profile.mastery.global_tree.attunement_cap = 0.06
	_near(SoulChoices.new(profile.mastery, 704).threshold, 9.4, "cap configurável da barra")
	_near(profile.mastery.resolve_reposition(2.5).values[&"ATTRIBUTE.reposition_interval"], 2.0, "piso do drag")
	lab.free()
	arena.free()


func _check_compatibility() -> void:
	var progress := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	var rights := ["tower_hp", "tower_atk"]
	for upgrade in progress.catalog.upgrades:
		if not upgrade.hero_id.is_empty():
			rights.append(upgrade.id)
	for second in [false, true]:
		_expect(progress.restore_isolated(rights, ["tower_hp_2", "tower_atk_2"] if second else []), "direitos")
		var arena := _make_arena(progress)
		_near(arena.tower.health.maximum, 156.0 if second else 138.0, "compatibilidade HP")
		_near(arena.tower.effective_attack_damage(), 4.3 if second else 4.0, "compatibilidade ATK")
		_expect(progress.acquired().size() == 58 and not progress.global_tree.available(&"tower_atk"), "56 direitos")
		arena.free()
