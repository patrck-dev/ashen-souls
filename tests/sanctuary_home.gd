extends "res://scripts/session/ashen_game.gd"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check(SoulContractProfile.has_isolated_root() and _profile.open("stock"), "Perfil isolado obrigatório"):
		quit(1)
		return
	_profile_ready = true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	while not is_instance_valid(_home) or _launching:
		await process_frame
	var battle: Button = _home.actions[&"SANCTUARY_BATTLE"]
	await _settle()
	_check((_home.offers.get_child(0) as Control).size.x <= 154.0, "Card compacto mesmo com estoque inicial reduzido")
	_check(battle.disabled and _home.offers.get_child_count() == 2, "Loja inicial real e equipe vazia")
	for index in range(1, 9):
		_check(_profile.buy_upgrade(StringName("offer_%d" % index)), "Desbloqueio de oferta")
	for index in range(1, 8):
		_check(_profile.buy_upgrade(StringName("capacity_%d" % index)), "Desbloqueio de Coins")
	_check(_profile.buy_upgrade(&"relic_slot_2"), "Desbloqueio do segundo slot de relíquia")
	_refresh_home()
	if _failed:
		quit(1)
		return
	var desired: Array[StringName] = [&"knight", &"archer", &"cleric", &"mage", &"assassin"]
	for hero_id in desired:
		var config := SoulRecruitment.CATALOG.find_class(hero_id)
		for candidate in SoulRecruitment.CATALOG.classes:
			_profile.recruitment.class_weights[candidate.id] = 1.0 if candidate.id == hero_id else 0.0
		var slot := _find_available(config.tier)
		if not _check(slot >= 0 and is_instance_valid(_home.purchase_button(slot)), "Oferta da classe na primeira página"):
			quit(1)
			return
		_home.purchase_button(slot).pressed.emit()
		var lineup := _profile.team()
		if not _check(lineup.size() == desired.find(hero_id) + 1 and lineup.back().hero_class.id == hero_id,
				"Compra revela a classe na hora"):
			quit(1)
			return
		var formation: Control = _home.get_node("%Formation")
		_check(formation.get_child_count() == lineup.size(), "Formação reflete cada compra")
		await create_timer(0.85).timeout
		_check(_home.purchase_button(slot) == null, "Oferta comprada desaparece")
		_check(_home.offers.get_child_count() == mini(8, _profile.shop.offer_count() - lineup.size()), "Estoque restante compactado")
	_check(not battle.disabled and not _profile.buy(7), "Equipe válida e limite de cinco")
	var puppet: HeroAnimationPlayer = _home.get_node("%Formation").get_child(0).puppet
	var idle_frame := puppet.frame_index
	await create_timer(0.29).timeout
	_check(puppet.pose == HeroAnimation.Pose.IDLE and puppet.frame_index != idle_frame, "Idle oficial avança no Lobby")
	_check_legacy_reveal()
	var bought := _profile.shop.purchased_slots()
	var types := []
	for slot in bought:
		types.append(_profile.shop.offer(slot).type)
	var balance := _profile.shop.coins
	_home.get_node("%Reroll").pressed.emit()
	_check(_profile.rerolls_remaining() == 0 and not _profile.reroll(), "Um reroll por ciclo")
	_check(_profile.shop.coins == balance and _profile.shop.purchased_slots() == bought, "Reroll gratuito preserva compras")
	for index in bought.size():
		_check(_profile.shop.offer(bought[index]).type == types[index], "Tipo do contrato comprado preservado")
	var reloaded := SoulContractProfile.new()
	_check(reloaded.open("stock") and reloaded.snapshot() == _profile.snapshot(), "Reroll e equipe persistem")
	_check(_home.offers.get_child_count() == 5 and not _home.get_node("%Paging").visible, "Cinco ofertas restantes sem paginação")

	var relics := {"version": 1, "owned": [&"ashen_chalice"],
		"equipped": [&"ashen_chalice"], "misses": 0, "receipt": {}}
	_check(_profile._relics.restore(relics, _profile.relic_capacity(), _profile.cycle, true), "Relíquia oficial equipada")
	_refresh_home()
	var stable := _profile.snapshot()
	_home.get_node("%OpenRelics").pressed.emit()
	await create_timer(0.29).timeout
	_check(_tab_id == &"P112_RELIC_TAB", "Atalho de relíquias")
	_switch_tab(&"P094_ROOT", false)
	_check(_profile.snapshot() == stable, "Troca de abas preserva o perfil")

	await create_timer(0.48).timeout
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.borderless = true
		root.position = Vector2i.ZERO
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await _settle()
		var shop := _home.get_node("Shop") as Control
		var footer := _home.get_node("Footer") as Control
		_check(root.get_visible_rect().encloses(shop.get_global_rect())
			and root.get_visible_rect().encloses(footer.get_global_rect())
			and shop.get_global_rect().encloses((_home.offers.get_child(0) as Control).get_global_rect()), "Limites em " + str(resolution))
		_check(await _capture(resolution), "Captura real em " + str(resolution))

	var manager := root.get_node("SettingsManager") as AshenSettings
	manager.preview_locale("pt_BR")
	_refresh_home()
	var reroll: Button = _home.get_node("%Reroll")
	_check(reroll.text.contains("Renovar") and TranslationServer.translate(&"SANCTUARY_RECRUIT_LEVEL") == "Nv. 1", "PT-BR")
	battle.pressed.emit()
	_check(_screen.visible and not _arena.combat.running, "Preparação ainda exige confirmação")
	_screen.back_button.pressed.emit()
	_check(_home.visible and _profile.snapshot() == stable, "Cancelamento preserva a formação")
	battle.pressed.emit()
	_screen.fight_button.pressed.emit()
	await process_frame
	_check(not is_instance_valid(_home) and _arena.combat.running, "Batalha descarrega o Lobby")
	var deployed: Array[StringName] = []
	for setup in _arena.combat.starting_team:
		deployed.append(setup.hero_class.id)
	_check(deployed == desired, "Arena recebe as mesmas classes e ordem do Lobby")
	_return_to_shop()
	while not is_instance_valid(_home) or _launching:
		await process_frame
	_check(_profile.snapshot() == stable and _home.get_node("%Formation").get_child_count() == 5,
		"Retorno à loja preserva equipe paga e reroll")
	if not _failed:
		print("GODOT_SANCTUARY_HOME_OK")
	quit(1 if _failed else 0)


func _check_legacy_reveal() -> void:
	# Recreate a previous schema-compatible save with one of its two purchases unopened.
	var legacy := _profile.snapshot()
	legacy.bought.resize(2)
	legacy.prepared.resize(1)
	legacy.history = {String(legacy.prepared[0]): 1}
	legacy.coins = _profile.shop.max_coins
	for slot in legacy.bought:
		legacy.coins -= _profile.shop.price(slot)
	for key in ["rerolls_used", "reroll_seed", "rerolled_offers"]:
		legacy.erase(key)
	var path := SoulContractProfile.GAME_PATH
	_check(ProgressSave.store(path, legacy, false) == OK, "Cria save antigo descartável")
	var restored := SoulContractProfile.new()
	if not _check(restored.open_game() and restored.team().size() == 2, "Abre e revela reserva antiga"):
		return
	var again := SoulContractProfile.new()
	_check(restored.snapshot().prepared[0] == legacy.prepared[0] and again.open_game()
		and again.snapshot() == restored.snapshot(), "Preserva revelação legada e grava a nova uma só vez")


func _find_available(tier: int) -> int:
	for index in _profile.shop.offer_count():
		if _profile.shop.offer(index).type + 1 == tier and _profile.shop.state(index) == ShopStock.OfferState.AVAILABLE:
			return index
	return -1


func _settle() -> void:
	for frame in 4:
		await process_frame


func _capture(size: Vector2i) -> bool:
	var dir := OS.get_environment("ASHEN_SANCTUARY_PREVIEW_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "sanctuary-%dx%d.png" % [size.x, size.y]
	return image.get_size() == size and image.save_png(dir.path_join(file)) == OK


func _check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		_failed = true
	return ok
