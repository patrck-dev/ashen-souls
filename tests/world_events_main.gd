extends "res://scripts/session/ashen_game.gd"

const Events := ArenaCombat.WorldEvents

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var fixture := OS.get_environment("ASHEN_FIXTURE_ROOT").replace("\\", "/").simplify_path()
	if not fixture.is_absolute_path() or not ProjectSettings.globalize_path("user://").begins_with(fixture.trim_suffix("/") + "/"):
		push_error("World Events: execute com perfil descartável.")
		quit(1)
		return
	await preload("res://tests/sanctuary_test_entry.gd").play(self)
	for frame in 4:
		await process_frame
	_expect(is_instance_valid(_home) and _home.visible, "cena principal do F5")
	if _failed:
		quit(1)
		return
	var focused := "--ui-r05" in OS.get_cmdline_user_args()
	if focused:
		TranslationServer.set_locale("pt_BR")
		if DisplayServer.get_name() != "headless":
			root.mode = Window.MODE_WINDOWED
			root.borderless = true
		root.size = Vector2i(1920, 1080)
	else:
		var before := _profile.snapshot()
		_home.actions[&"P092_LAB"].pressed.emit()
		var lab := _flow_host.get_child(-1) as HeroLab
		lab._add_heroes()
		await process_frame
		var event_tab := lab._tabs.get_node(NodePath(tr("WORLD_EVENTS_LAB")))
		var controls := event_tab.get_child(0)
		_expect(lab._diagnostic_cards.item_count == 48 and controls.get_child_count() == 5,
			"48 cartas e quatro ações de evento em aba própria")
		_expect(SoulChoices.BASE_WEIGHTS == [20.0, 15.0, 10.0, 10.0, 15.0, 25.0], "pesos relativos preservados")
		var director := lab.combat.world_events
		_expect(not lab.combat.allows_profile_progress(), "diagnóstico com perfil isolado")
		for index in Events.EVENTS.size():
			var button := controls.get_child(index) as Button
			button.pressed.emit()
			_expect(director.state == Events.State.ACTIVE and director.event_id == Events.EVENTS.keys()[index],
				"acionar evento pelo botão " + button.text)
			var x := (lab.arena.get_canvas_transform() * director.center).x
			_expect(x > lab._inspection_panel.get_global_rect().end.x and x < lab._setup_sidebar.get_global_rect().position.x,
				"objetivo acessível entre os painéis do Lab")
			(controls.get_child(-1) as Button).pressed.emit()
			_expect(director.state == Events.State.CANCELLED, "cancelar pelo botão")
		lab.closed.emit()
		await process_frame
		_expect(_profile.snapshot() == before, "eventos do Lab preservam o perfil")

	_home.offer_selected.emit(0)
	_home.acquire.pressed.emit()
	_home.actions[&"SANCTUARY_BATTLE"].pressed.emit()
	if not is_instance_valid(_arena):
		_expect(false, "arena preparada por meio do Santuário")
		quit(1)
		return
	_battle()
	var combat := _arena.combat
	combat.set_physics_process(false)
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.tower_attack = false
	var director := combat.world_events
	_expect(combat.session_context() == ArenaCombat.Context.RUN and director != null
		and not director.activate_lab(Events.ALTAR), "run normal aceita somente ocorrência natural")
	director.first_depth_window = Vector2(120, 120)
	director.natural_chances[0] = 1.0
	var rng := RandomNumberGenerator.new()
	for seed_value in 100:
		rng.seed = seed_value
		rng.randf()
		if rng.randi_range(0, Events.EVENTS.size() - 1) == 0:
			director._natural_rng.seed = seed_value
			break
	combat.advance(119.5)
	_expect(director.serial == 0 and _journey.has_emitted_horde, "aquecimento após o primeiro spawn")
	combat.advance(0.5)
	await process_frame
	var hud := director.get_child(0)
	_expect(director.state == Events.State.ACTIVE and director.event_id == Events.ALTAR
		and hud.panel.visible and hud.progress.visible and not _journey.paused
		and combat.soul_choices.offer.is_empty(), "Notificação independente, com corrida ativa e sem carta.")
	if focused:
		await _capture("world-event-active")
	if director.altar != null:
		var choices := combat.soul_choices
		choices.absorb(5)
		combat.skills.damage(director.altar, 20, 0)
		combat.advance(0.01)
		_expect(director.state == Events.State.SUCCESS and choices.total_ashes == 10
			and choices.total_hero_souls == 3 and choices.offer.size() == 3 and _journey.choice_blocked,
			"recompensa única abre uma oferta normal da Soul Bar")
		combat.advance(0.01)
		_expect(choices.total_ashes == 10 and choices.total_hero_souls == 3, "sem crédito duplicado")
		for frame in 3:
			await process_frame
		_expect(not hud.panel.visible and director.notice_remaining > 0.0,
			"A oferta tem prioridade visual e conserva o aviso do evento.")
		if choices.offer.is_empty() or not choices.select(combat, choices.offer[0], choices.offer_id):
			_expect(false, "Escolha normal encerra a oferta.")
		else:
			for frame in 3:
				await process_frame
			_expect(hud.panel.visible and not hud.progress.visible
				and hud.state_label.text.contains(tr(&"ARENA_EVENT_SUCCESS")), "Conclusão do evento reaparece depois da oferta.")
			if focused:
				await _capture("world-event-success")
	if not _failed:
		print("GODOT_WORLD_EVENTS_MAIN_OK")
	quit(int(_failed))


func _capture(name: String) -> void:
	var output := OS.get_environment("ASHEN_BATTLE_PREVIEW_DIR")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))


func _expect(condition: bool, context: String) -> void:
	if not condition:
		_failed = true
		push_error(context)
