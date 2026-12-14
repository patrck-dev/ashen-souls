extends "res://tools/playtest_p04.gd"

const Card := SoulChoices.Card
const State := CombatJourney.State
const Icons := preload("res://scripts/ui/battle_card_icons.gd")

var _failed := false
var _language := "pt_BR"


func _open_slice() -> void:
	super()
	if _screen == null:
		return
	for card in Icons.PATHS:
		var icon := Icons.get_icon(card)
		_check(icon != null and icon.get_size() == Vector2(32, 32), "ícone oficial %s" % card)
	_profile.buy_upgrade(&"expanded_magic")
	for mode in [["pt_BR", Vector2i(1280, 720)], ["en", Vector2i(1600, 900)]]:
		_language = mode[0]
		TranslationServer.set_locale(_language)
		root.size = mode[1]
		await _exercise_journey()
	if not _failed:
		print("GODOT_BATTLE_INTERFACE_OK 47 icons, Phoenix, aim, events, chests, EN/PT-BR")
	quit(1 if _failed else 0)


func _exercise_journey() -> void:
	if not _check(_profile.buy(0), "contrato reservado"):
		return
	_prepare_team()
	_check(_journey.state == State.PREPARATION and not _arena.combat.running, "início explícito")
	await _capture("preparation")
	_key(KEY_ENTER)
	if not _check(_arena.combat.running and _journey.state == State.HORDE, "Batalhar por teclado"):
		_return_to_shop()
		return
	var combat := _arena.combat
	combat.set_physics_process(false)
	combat.hero_ai = false
	combat.enemy_ai = false
	combat.tower_attack = false
	_journey.horde_seconds = 1.0
	var overlay: SoulChoiceOverlay
	for child in _arena.get_children():
		if child is SoulChoiceOverlay:
			overlay = child
	_check(not overlay._bar.show_percentage and overlay._bar.max_value == 1.0, "Soul Bar sem números")
	_key(KEY_ESCAPE)
	_check(_journey.paused and _abandon.visible, "pausa por teclado")
	await _capture("pause")
	_key(KEY_ESCAPE)
	_check(not _journey.paused, "retomada")
	var hero := combat.living_heroes()[0]
	hero.health.take_damage(1000.0)
	_check(hero.is_targetable() and _phoenix_until > combat.elapsed_seconds, "Phoenix visível ao interceptar")
	combat.visuals.queue_redraw()
	await _capture("phoenix")

	var choices := combat.soul_choices
	_offer(choices, [Card.INFERNO, Card.METEOR, Card.FORTIFICATION])
	await _capture("cards")
	_check(overlay._cards.visible and overlay._scrim.visible and not _pause.visible, "prioridade da escolha")
	var offered := choices.offer.duplicate()
	var serial := choices.offer_id
	_key(KEY_ENTER)
	_check(choices.aiming == Card.INFERNO, "primeira carta recebe foco")
	var point := _arena.tower.global_position + Vector2(165, 75)
	var pointer := _arena.get_canvas_transform() * point
	_mouse(pointer, MOUSE_BUTTON_NONE)
	await _capture("aim")
	if root.size.x == 1600:
		root.size = Vector2i(1280, 720)
		await process_frame
		await process_frame
		_check(overlay._aim.visible and choices.aiming == Card.INFERNO, "redimensionamento durante a mira")
		root.size = Vector2i(1600, 900)
		await process_frame
		await process_frame
		pointer = _arena.get_canvas_transform() * point
	var clock := _journey.combat_seconds
	combat.advance(0.5)
	_check(clock == _journey.combat_seconds and combat.check_drop(hero, point) != ArenaCombat.Drop.READY,
		"mira congela e bloqueia reposicionamento")
	_mouse(Vector2(-8, -8), MOUSE_BUTTON_LEFT)
	_check(choices.aiming == Card.INFERNO, "clique inválido não consome")
	_key(KEY_ESCAPE)
	_check(choices.aiming == -1 and choices.offer == offered and choices.offer_id == serial
		and not _journey.paused, "cancelamento sem reroll nem pausa")
	await process_frame
	await process_frame
	_key(KEY_ENTER)
	_check(choices.aiming == Card.INFERNO and choices.valid_target(combat, point), "mira reaberta com alvo válido")
	_mouse(pointer, MOUSE_BUTTON_LEFT)
	_check(combat.skills.persistent_areas.active.size() == 1, "mira confirma uma vez")
	if not combat.skills.persistent_areas.active.is_empty():
		var area := combat.skills.persistent_areas.active[0]
		_check(is_equal_approx(area.radius, choices.effective_radius(Card.INFERNO))
			and is_equal_approx(area.radius, SoulChoices.radius(Card.INFERNO) * 1.30)
			and is_equal_approx(area.duration, 7.5), "raio efetivo e área visível com Prism e Echo")
	_mouse(pointer, MOUSE_BUTTON_LEFT)
	_check(combat.skills.persistent_areas.active.size() == 1, "sem segundo cast")
	_arena.queue_redraw()
	await _capture("area")

	var events := combat.world_events
	_check(events.activate(events.TREASURE), "ativação real do evento")
	await _capture("event")
	events.cancel()
	_journey.horde_seconds = 239.0
	combat.advance(1.0)
	await _capture("arrival")
	combat.advance(2.0)
	if _check(combat._bosses.size() == 1, "chefe real"):
		choices.bar_ashes = choices.threshold - SoulChoices.CHEST_ASHES
		combat._bosses[0].health.take_damage(1000.0)
		combat.advance(0.0)
		await _capture("chest")
		_check(_chest_details.visible and _continue.has_focus(), "baú e ação principal")
		_key(KEY_ENTER)
		_check(choices.total_hero_souls == 10 and not choices.claim_boss_chest(combat), "confirmação única")
		_check(choices.offer.size() == 3 and _journey.state == State.REWARD_CHOICES, "baú abriu a fila de escolhas")
		if not choices.offer.is_empty():
			_offer(choices, [Card.FORTIFICATION, Card.METEOR, Card.INFERNO])
			choices.select(combat, Card.FORTIFICATION, choices.offer_id)
		_check(_journey.state == State.TRANSITION, "fila resolvida antes da transição")
		await _capture("transition")
	_arena.tower.health.take_damage(1000.0)
	_refresh()
	await _capture("results")
	_check(_settled and _continue.visible and not _pause.visible, "derrota e consolidação")
	_return_to_shop()


func _offer(choices: SoulChoices, ids: Array[int]) -> void:
	choices.offer.assign(ids)
	choices.offer_id += 1
	choices.bar_ashes = choices.threshold
	_journey.choice_blocked = true


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _mouse(point: Vector2, button: MouseButton) -> void:
	if button == MOUSE_BUTTON_NONE:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		root.push_input(motion, true)
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)


func _capture(name: String) -> void:
	await process_frame
	await process_frame
	var directory := OS.get_environment("ASHEN_BATTLE_PREVIEW_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("battle-%s-%s.png" % [_language, name]))


func _check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		_failed = true
	return condition
