extends "res://tools/playtest_p04.gd"

const Book := SoulContractProfile.Bestiary
const LightweightEnemy := preload("res://scripts/combat/lightweight_enemy.gd")
const TARGET := "mushroom_monster"
var _failed := false
var _blocked := true


func _open_slice() -> void:
	super()
	if _screen == null:
		return
	if not _check(_profile.bestiary.totals.get(TARGET) == 4999 and _profile.buy(0), "fixture próxima ao marco"):
		quit(1)
		return
	_check_rewards()
	_prepare_team()
	_battle()
	var combat := _arena.combat
	combat.set_physics_process(false)
	var species: EnemySpecies = Book.CATALOG.lightweight_pool.filter(
		func(item: EnemySpecies) -> bool: return item.id == TARGET)[0]
	var base_hp := _arena.tower.health.maximum
	var enemy := _spawn(combat, species, 0)
	enemy.take_damage(100.0)
	enemy.take_damage(100.0)
	_check(combat.progress.species_kill_snapshot() == {&"mushroom_monster": 1}
		and _profile.bestiary.unlocked.is_empty() and _arena.tower.health.maximum == base_hp, "baixa única e snapshot")
	_journey.depth_index = 2
	combat.enemy_ai = false
	combat.hero_ai = false
	combat.tower_attack = false
	combat.advance(240.0)
	combat.advance(2.0)
	if _check(combat._bosses.size() == 1, "chefe oficial"):
		combat._bosses[0].health.take_damage(1000.0)
		combat.advance(0.0)
		_check(combat.progress.species_kill_snapshot().size() == 2, "histórico separado do chefe")
	_arena.tower.health.take_damage(1000.0)
	_profile._writer = _writer
	_check(not _finish_profile() and _profile.bestiary.totals[TARGET] == 4999
		and _profile.bestiary.unlocked.is_empty(), "rollback de baixa e marco")
	_blocked = false
	_check(_finish_profile() and not _finish_profile() and _profile.bestiary.totals[TARGET] == 5000
		and _profile.bestiary.unlocked == [TARGET], "terminal de derrota idempotente")
	_return_to_shop()
	var fresh := SoulContractProfile.new()
	_check(fresh.open("bestiary") and fresh.bestiary.snapshot() == _profile.bestiary.snapshot(), "recarga")
	_profile = fresh
	_check(_profile.buy(0), "reserva")
	_prepare_team()
	_battle()
	_check(is_equal_approx(_arena.tower.health.maximum, base_hp * 1.02)
		and is_equal_approx(_arena.tower.health.current, _arena.tower.health.maximum), "bônus na preparação seguinte")
	_compare_ticks(species)
	_return_to_shop()
	await _check_view()
	if not _failed:
		print("GODOT_BESTIARY_OK 39/30/6 EN/PT-BR")
	quit(1 if _failed else 0)


func _check_rewards() -> void:
	var full := Book.new()
	var batch := {}
	for species in Book.CATALOG.lightweight_pool:
		_check(Book.REWARDS.has(String(species.id)), "vínculo oficial")
		batch[String(species.id)] = 5002
	_check(full.consolidate(batch) and full.unlocked.size() == 30
		and Book.CATALOG.planned_bosses.size() == 9, "catálogo e marcos em lote")
	var bonuses := Book.bonuses_for(full.unlocked + [TARGET])
	_check(bonuses.size() == 6, "seis famílias")
	for family in bonuses:
		_check(is_equal_approx(bonuses[family], 0.05 if family == &"hero_vitality" else 0.10), "soma sem duplicação")
	_check_composition(full.unlocked)
	var old := Book.new()
	_check(old.restore({"version": 1, "totals": {TARGET: 5011}, "unlocked": []}), "histórico anterior")
	old.reconcile()
	_check(old.unlocked == [TARGET] and old.consolidate({TARGET: 1}) and old.totals[TARGET] == 5012
		and old.unlocked == [TARGET], "reconciliação e contador contínuo")


func _check_composition(unlocked: Array) -> void:
	var arena: AshenArena = ARENA.instantiate()
	var journey := prepare(arena)
	root.add_child(arena)
	var combat := arena.combat
	var mastery := MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	mastery.restore_isolated([], [&"tower_hp", &"tower_atk", &"tower_atk_spd"])
	combat.starting_team = [SoulRecruitment.new().loadout_for(&"knight")]
	var choices := SoulChoices.new(mastery, 704, 10, 10, [&"crown_of_the_fallen"], unlocked)
	choices.stacks[SoulChoices.Card.FORTIFICATION] = 1
	choices.stacks[SoulChoices.Card.REINFORCED_WALLS] = 1
	combat.soul_choices = choices
	combat.start(ArenaCombat.Context.DIAGNOSTIC)
	journey.begin()
	var tower := arena.tower
	var base := tower.attribute_reference()
	var hero := combat.living_heroes()[0]
	var expected_hp := 1.40 + mastery.global_tree.tower_bonus(&"tower_hp", base.max_hp, 0.15, 5.0) \
		+ choices.amount(SoulChoices.Card.FORTIFICATION)
	var expected_damage := 1.10 + mastery.global_tree.tower_bonus(&"tower_atk", base.attack_damage, 0.10, 1.0)
	_check(is_equal_approx(tower.health.maximum, base.max_hp * expected_hp)
		and is_equal_approx(tower.effective_attack_damage(), base.attack_damage * expected_damage)
		and is_equal_approx(tower.attack_interval, base.attack_interval / 1.20)
		and is_equal_approx(tower.attack_radius, base.attack_reach * 1.10)
		and is_equal_approx(tower.health.passive_reduction, 0.10 + choices.amount(SoulChoices.Card.REINFORCED_WALLS))
		and is_equal_approx(hero.health.maximum, hero.loadout.max_hp * 1.05),
		"seis efeitos no resolver com maestrias, cartas e relíquia")
	arena.free()


func _spawn(combat: ArenaCombat, species: EnemySpecies, index: int) -> LightweightEnemy:
	var point := Vector2(360 + (index % 20) * 32, 240 + (index / 20.0) * 22)
	return combat.lightweight_enemies.spawn(species, point, species.catalog_level, species.catalog_stats,
		combat._next_spawn_id)


func _compare_ticks(species: EnemySpecies) -> void:
	var samples := [[], []]
	for trial in 9:
		for index in 2:
			var counting := (trial + index) % 2
			var arena: AshenArena = ARENA.instantiate()
			var journey := prepare(arena)
			root.add_child(arena)
			var combat := arena.combat
			combat.spawn_seed = 704
			combat.starting_team = _profile.team()
			combat.capture_isolated_bestiary = counting == 1
			combat.soul_choices = SoulChoices.new(_profile.mastery, 704)
			combat.start(ArenaCombat.Context.DIAGNOSTIC)
			combat.set_physics_process(false)
			journey.begin()
			journey._remaining = 1.0
			for enemy_index in 100:
				_spawn(combat, species, enemy_index)
			var start := Time.get_ticks_usec()
			combat.advance(1.0 / 60.0)
			combat.lightweight_enemies.damage_all(100.0)
			var elapsed := Time.get_ticks_usec() - start
			if trial > 0:
				samples[counting].append(elapsed)
			arena.free()
	for series in samples:
		series.sort()
	print("BESTIARY_E11 100 comuns, 8 pares, tick + baixas em lote, mediana usa índices centrais: off %.1f us, on %.1f us · %s" %
		[(samples[0][3] + samples[0][4]) / 2.0, (samples[1][3] + samples[1][4]) / 2.0, OS.get_processor_name()])


func _check_view() -> void:
	for mode in [["pt_BR", Vector2i(1280, 720)], ["en", Vector2i(1600, 900)]]:
		TranslationServer.set_locale(mode[0])
		root.size = mode[1]
		_open_bestiary()
		var view := _interface_layer.get_child(-1) as BestiaryView
		view._category(false)
		await process_frame
		await process_frame
		_check(view._list.item_count == 30 and view.size.is_equal_approx(root.get_visible_rect().size), "layout e comuns")
		for index in view._entries.size():
			if view._entries[index].id == TARGET:
				view._list.select(index)
				view._list.ensure_current_is_visible()
				view._show(index)
				break
		var output := OS.get_environment("ASHEN_BESTIARY_PREVIEW_DIR")
		if not output.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("bestiary-%s.png" % mode[0]))
		view._category(true)
		_check(view._list.item_count == 9, "chefes")
		root.size = Vector2i(1280, 720)
		await process_frame
		await process_frame
		_check(view.size.is_equal_approx(root.get_visible_rect().size), "redimensionamento aberto")
		view.closed.emit()
		await process_frame
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _profile.mastery
	lab._diagnostic_monster_masteries.assign([TARGET])
	var before := _profile.snapshot()
	root.add_child(lab)
	_check(is_equal_approx(lab.arena.tower.health.maximum, lab.arena.tower.attribute_reference().max_hp * 1.02)
		and _profile.snapshot() == before and not lab.combat.capture_isolated_bestiary, "paridade e isolamento Lab")
	lab.free()


func _writer(path: String, snapshot: Dictionary, validate: Callable) -> void:
	if not _blocked:
		ProgressSave.store(path, snapshot, true, validate)


func _check(value: bool, detail: String) -> bool:
	if not value:
		push_error(detail)
		_failed = true
	return value
