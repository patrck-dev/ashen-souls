extends "res://tools/playtest_p04.gd"

const Catalog := SoulContractProfile.Relics.Catalog
const Slots := SoulContractProfile.GlobalTree.RELIC_SLOTS
const Crown := &"crown_of_the_fallen"
const State := CombatJourney.State

var _failed := false
var _block_write := false


func _open_slice() -> void:
	super()
	if not is_instance_valid(_screen):
		return
	_profile._writer = _store
	if not _check(_profile.ashes == 1950, "fixture descartável P11.3 com 1950 Ashes"):
		quit(1)
		return
	_check_slots()
	await _check_rewards()
	await _check_interface()
	if not _failed:
		print("GODOT_RELIC_INTEGRATION_OK 42/9905 SLOTS 1-4 EN/PT-BR 1280x720 1600x900")
	quit(1 if _failed else 0)


func _check_slots() -> void:
	var original := _profile.snapshot()
	_check(_profile.relic_capacity() == 1 and not _profile.buy_upgrade(Slots[1])
		and not _profile.buy_upgrade(Slots[2]), "cadeia e slot inicial")
	_block_write = true
	_check(not _profile.buy_upgrade(Slots[0]) and _profile.snapshot() == original, "rollback da compra")
	_block_write = false
	_open_metaprogression(false)
	var tree := _interface_layer.get_child(-1) as MetaView
	tree._canvas._select(Slots[0])
	var balance := 1950
	for index in Slots.size():
		balance -= [250, 600, 1100][index]
		var buttons := tree._details.get_children().filter(func(child: Node) -> bool: return child is Button)
		var buy := buttons.front() as Button if not buttons.is_empty() else null
		if not _check(buy != null and not buy.disabled, "próximo slot aparece comprável"):
			tree.closed.emit()
			return
		buy.pressed.emit()
		_check(tree._dialog.visible and _profile.relic_capacity() == index + 1, "seleção exige confirmação")
		tree._dialog.confirmed.emit()
		tree._dialog.hide()
		_check(_profile.ashes == balance and _profile.relic_capacity() == index + 2
			and tree._balance.text == tr("P05_BALANCE").format({"amount": balance}) and not _profile.buy_upgrade(Slots[index]),
			"preço, saldo exibido, capacidade e unicidade")
	tree.closed.emit()
	var total := 0
	for row: Array in SoulContractProfile.GlobalTree.NODES.values():
		total += row[0]
	_check(SoulContractProfile.GlobalTree.NODES.size() == 42 and total == 9905, "catálogo 42/9905")
	_check(_profile.relic_collection().is_empty() and not _profile.set_relic_equipment([Crown]), "slot não concede relíquia")


func _check_rewards() -> void:
	if not _check(_profile.buy(0) and _profile.prepare(_seed_for_crown()), "preparação com contrato pago"):
		return
	_start_battle()
	var combat := _arena.combat
	var choices := combat.soul_choices
	var base_hp := _arena.tower.health.maximum
	_check(_profile.prepared_relics().is_empty(), "snapshot inicial sem relíquias")
	_force_boss(1)
	_check(choices.chest_relic.is_empty() and choices.chest_tier(_journey) == 1, "Lesser sem descoberta")
	# Abandono do encontro anterior mantém reservas e o seed para o Greater.
	_return_to_shop()
	_start_battle()
	combat = _arena.combat
	choices = combat.soul_choices
	if not _force_boss(3):
		_return_to_shop()
		return
	_check(choices.chest_relic == Crown and choices.chest_tier(_journey) == 2
		and combat.living_heroes()[0].run_xp == 10.0, "Greater fixa relíquia depois do XP")
	_refresh()
	_check(_encounter.summary.text.contains(Catalog.localized(Crown, "name")), "baú apresenta descoberta pendente")
	var before := _profile.snapshot()
	var count := combat.living_heroes().size()
	_proceed()
	_check(choices.confirmed_relic == Crown and choices.total_ashes == 10 and choices.total_hero_souls == 10
		and choices.offer.size() == 3 and combat.living_heroes().size() == count + 1
		and _profile.snapshot() == before, "confirmação única, garantidos, recrutamento e fila")
	var recruit := combat.living_heroes().back() as CombatHero
	_check(recruit.loadout.hero_class.tier == 2 and recruit.run_xp == 0.0
		and not choices.claim_boss_chest(combat) and is_equal_approx(_arena.tower.health.maximum, base_hp),
		"Rare garantido, sem duplicação nem efeito na mesma jornada")
	var pre_terminal := SoulContractProfile.new()
	_check(pre_terminal.open("relic-playtest") and pre_terminal.snapshot() == before, "crash pré-terminal descarta descoberta")
	_return_to_shop()
	_check(_profile.snapshot() == before, "abandono descarta descoberta")
	_start_battle()
	combat = _arena.combat
	choices = combat.soul_choices
	if not _force_boss(3):
		_return_to_shop()
		return
	_check(choices.chest_relic == Crown, "retomada com seed e identidade fixos")
	_proceed()
	_arena.tower.health.take_damage(1000.0)
	_block_write = true
	await _arena.tower.destruction_display.timeout
	_refresh()
	_check(not _settled and _profile.snapshot() == before
		and not _results.discoveries.text.contains(Catalog.localized(Crown, "name")), "derrota com falha não anuncia como consolidado")
	_block_write = false
	_check(_finish_profile(), "retry consolida a derrota normal")
	_settled = true
	_refresh()
	_check(_results.discoveries.text.contains(Catalog.localized(Crown, "name")) and _profile.relic_collection() == [Crown]
		and _profile.ashes == 10 and _profile.hero_souls == 10 and not _finish_profile(), "resultado e terminal idempotentes")
	_return_to_shop()

	var reloaded := SoulContractProfile.new()
	_check(reloaded.open("relic-playtest", _store) and reloaded.snapshot() == _profile.snapshot()
		and reloaded.relic_capacity() == 4, "recarga de slots, coleção e recursos")
	_profile = reloaded
	_block_write = true
	_check(not _profile.set_relic_equipment([Crown]) and _profile.equipped_relics().is_empty(), "rollback ao equipar")
	_block_write = false
	_check(_profile.set_relic_equipment([Crown]) and not _profile.set_relic_equipment([Crown, Crown]), "equipamento e rejeição de duplicata")
	_check(_profile.buy(0), "reserva próxima jornada")
	_start_battle()
	_check(_profile.prepared_relics() == [Crown] and _profile.prepared_relics().is_read_only()
		and not _profile.set_relic_equipment([]) and is_equal_approx(_arena.tower.health.maximum, base_hp * 1.30)
		and is_equal_approx(_arena.tower.health.current, _arena.tower.health.maximum),
		"snapshot aplica somente na próxima jornada")
	_return_to_shop()


func _seed_for_crown() -> int:
	# Primeiro spawn é o chefe neste tick acelerado. Fixar a fixture pela identidade real desse baú.
	for seed_value in range(1, 1024):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, _profile.cycle, 1, "relic"])
		if Catalog.ids()[rng.randi_range(0, Catalog.ids().size() - 1)] == Crown:
			return seed_value
	return 1


func _start_battle() -> void:
	_prepare_team()
	_battle()
	_arena.combat.set_physics_process(false)
	_arena.combat.tower_attack = false
	_arena.combat.enemy_ai = false
	_arena.combat.hero_ai = false


func _force_boss(depth: int) -> bool:
	var combat := _arena.combat
	_journey.depth_index = depth - 1
	combat.advance(240.0)
	combat.advance(2.0)
	if not _check(combat._bosses.size() == 1, "chefe real na fixture acelerada"):
		return false
	combat._bosses[0].health.take_damage(1000.0)
	combat.advance(0.0)
	return _check(_journey.state == State.REWARD, "estado do baú após baixa lógica")


func _check_interface() -> void:
	var before := _profile.snapshot()
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = _profile.mastery
	root.add_child(lab)
	_check(lab.set_diagnostic_relics([&"ashen_chalice"]) and _profile.snapshot() == before, "Hero Lab isolado")
	lab.free()

	for mode in [["pt_BR", Vector2i(1280, 720)], ["en", Vector2i(1600, 900)], ["en", Vector2i(1280, 720)]]:
		TranslationServer.set_locale(mode[0])
		root.size = mode[1]
		_open_relics()
		var view := _interface_layer.get_child(-1) as RelicView
		view._select(Crown)
		await process_frame
		await process_frame
		_check(view.size.is_equal_approx(root.get_visible_rect().size) and view._tiles.size() == 20 and view._slots.size() == 4
			and view._count.text.ends_with("1/20") and view._title.text == Catalog.localized(Crown, "name")
			and view.get_global_rect().encloses(view._action.get_global_rect()),
			"layout, contador e idioma %s %s (%s / %s)" % [mode[0], mode[1], view.size, root.get_visible_rect().size])
		var unseen := &"ashen_chalice"
		view._select(unseen)
		_check(view._effect.text.is_empty() and not view._action.visible
			and not view._tiles[unseen].text.contains(Catalog.localized(unseen, "name")), "coleção desconhecida sem revelar nome ou efeito")
		view._select(Crown)
		view._action.pressed.emit()
		_check(_profile.equipped_relics().is_empty(), "Remover pela interface")
		view._action.pressed.emit()
		_check(_profile.equipped_relics() == [Crown], "Equipar pela interface")
		var output := OS.get_environment("ASHEN_RELIC_PREVIEW_DIR")
		if not output.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("relics-%s-%d.png" % [mode[0], mode[1].x]))
		if mode[1].x == 1600:
			root.size = Vector2i(1280, 720)
			await process_frame
			await process_frame
			_check(view.size.is_equal_approx(root.get_visible_rect().size)
				and view.get_global_rect().encloses(view._action.get_global_rect()),
				"redimensionar com a tela aberta preserva ação e seleção")
		view.closed.emit()
		await process_frame


func _store(path: String, candidate: Dictionary, validate: Callable) -> void:
	if not _block_write:
		ProgressSave.store(path, candidate, true, validate)


func _check(value: bool, message: String) -> bool:
	if not value:
		push_error("P11.3: " + message)
		_failed = true
	return value
