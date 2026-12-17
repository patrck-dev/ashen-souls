extends "res://scripts/session/ashen_game.gd"

const Card := SoulChoices.Card
const Phase := SoulChoiceOverlay.Phase
const ENEMIES := preload("res://data/enemies/species_catalog.tres")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var fixture := OS.get_environment("ASHEN_FIXTURE_ROOT").replace("\\", "/").simplify_path()
	if not fixture.is_absolute_path() or not ProjectSettings.globalize_path("user://").begins_with(fixture.trim_suffix("/") + "/"):
		push_error("Soul cards require a disposable profile.")
		quit(1)
		return
	await preload("res://tests/sanctuary_test_entry.gd").play(self)
	for frame in 4:
		await process_frame
	if not is_instance_valid(_home):
		quit(1)
		return
	TranslationServer.set_locale("pt_BR")
	_resize(Vector2i(1280, 720))
	if "--offensive-only" in OS.get_cmdline_user_args():
		await _test_offensive_vfx()
		if not _failed:
			print("GODOT_OFFENSIVE_CARD_VFX_OK")
		quit(int(_failed))
		return
	if "--run-only" not in OS.get_cmdline_user_args():
		await _test_lab()
		TranslationServer.set_locale("en")
		_resize(Vector2i(960, 540))
	await _test_run()
	if not _failed:
		print("GODOT_SOUL_CARD_PRESENTATION_OK")
	quit(int(_failed))


func _test_offensive_vfx() -> void:
	_home.actions[&"P092_LAB"].pressed.emit()
	var lab := _flow_host.get_child(-1) as HeroLab
	lab.set_paused(true)
	for card: int in SoulCardContent.OFFENSIVE_KEYS:
		if "--control-only" in OS.get_cmdline_user_args() and card not in [
				Card.DIVINE_JUDGMENT, Card.ABYSSAL_RIFT, Card.TIME_DISTORTION]:
			continue
		lab.reset()
		var combat := lab.combat
		combat.hero_ai = false
		combat.enemy_ai = false
		var center := lab.arena.tower.global_position + Vector2(120, 50)
		_spawn_card_targets(combat, center)
		lab._card_geometry.button_pressed = true
		lab._active_cards.select(lab._active_cards.get_item_index(card))
		lab._refresh_card_parameters()
		lab._activate_lab_card()
		combat.advance(0.0)
		var rule := SoulChoices.active_effect(card)
		var capture_at := maxf(0.18, rule.sprite.event_delay() + 0.07)
		if card == Card.THUNDERSTRIKE:
			capture_at = rule.sprite.event_delay() + 0.01
		if card == Card.ABYSSAL_RIFT:
			capture_at = 0.48
		if card == Card.TIME_DISTORTION:
			combat.advance(rule.sprite.event_delay() - 0.15)
			await _capture("control-time-clock")
			capture_at = 0.22
		combat.advance(capture_at)
		var visible := false
		for item in combat.visuals.card_effects._sprites:
			if item.config == rule.sprite and item.image.visible:
				visible = true
		_expect(visible, "Sprite ativo no Lab: " + SoulCardContent.title_for(card))
		await _capture("offensive-" + SoulCardContent.OFFENSIVE_KEYS[card].to_lower())
		if card == Card.TIME_DISTORTION:
			combat.advance(combat.time_distortion_remaining + 0.20)
			_expect(combat.visuals.card_effects._sprites.is_empty() and combat._time_distortion_visual._weight > 0.0,
				"Time Distortion encerra com fade e sem relógio")
			await _capture("control-time-fade-out")
	lab.closed.emit()
	await process_frame


func _test_lab() -> void:
	var profile_before := _profile.snapshot()
	_home.actions[&"P092_LAB"].pressed.emit()
	var lab := _flow_host.get_child(-1) as HeroLab
	lab._add_heroes()
	var choices := lab._lab_run_choices()
	TranslationServer.set_locale("de")
	_expect(SoulCardContent.description_for(Card.TOWER_RESTORATION, choices, Color.GOLD).begins_with("Instantly"),
		"Untranslated card copy falls back to English")
	TranslationServer.set_locale("pt_BR")
	# All individual recruitment cards use the catalog tier in both localized strings.
	for language in ["en", "pt_BR"]:
		TranslationServer.set_locale(language)
		var seen_tiers := {}
		for recruit_card: int in SoulChoices.RECRUIT_CLASSES:
			var config := SoulRecruitment.CATALOG.find_class(SoulChoices.RECRUIT_CLASSES[recruit_card])
			var class_name_text := TranslationServer.translate(HeroConfig.name_key(config.id))
			var expected_color := Color.WHITE if config.tier == 1 else config.tier_color()
			var expected_markup := "[color=#%s]%s[/color]" % [expected_color.to_html(false), class_name_text]
			var title_markup := SoulCardContent.title_markup_for(recruit_card)
			var description_markup := SoulCardContent.description_for(recruit_card, choices, Color.GOLD)
			_expect(title_markup.count("[color=") == 1 and expected_markup in title_markup
				and title_markup.replace(expected_markup, class_name_text) == SoulCardContent.title_for(recruit_card),
				"Only the translated class name is tier-colored in the title")
			_expect(description_markup.count("[color=") == 1 and expected_markup in description_markup
				and description_markup.replace(expected_markup, class_name_text) ==
					TranslationServer.translate(&"CARD_DESC_RECRUIT").format({"hero": class_name_text}),
				"Only the translated class name is tier-colored in the description")
			seen_tiers[config.tier] = true
		_expect(seen_tiers.size() == 3, "Recruitment colors cover all three tiers")
		_expect(SoulCardContent.title_markup_for(Card.COMMON) == SoulCardContent.title_for(Card.COMMON)
			and SoulCardContent.title_markup_for(Card.METEOR) == SoulCardContent.title_for(Card.METEOR),
			"Non-recruitment titles stay unchanged")
	TranslationServer.set_locale("pt_BR")
	var atlas_regions := {}
	for index in lab._diagnostic_cards.item_count:
		var card := lab._diagnostic_cards.get_item_id(index)
		var art := SoulCardContent.art_for(card)
		var description := SoulCardContent.description_for(card, choices, Color.GOLD)
		_expect(art != null and not description.begins_with("CARD_DESC_") and not "{" in description,
			"Localized card and illustration %s" % card)
		if SoulChoices.radius(card) > 0.0:
			_expect(SoulCardContent.detail_for(card, choices).is_empty(), "Targeted cards omit radius")
		if index < 31 and art is AtlasTexture:
			var region: Rect2 = art.region
			_expect(art.atlas == SoulCardContent.ATLAS and region.position == Vector2(index % 4, index >> 2) * 64
				and region.size == Vector2(64, 64), "Atlas cell %s" % index)
			atlas_regions[region] = true
	_expect(atlas_regions.size() == 31 and lab._diagnostic_cards.item_count == 48, "Complete catalog")
	var contract_paths := {
		Card.COMMON: "res://assets/runtime/ui/contracts/common.png",
		Card.RARE: "res://assets/runtime/ui/contracts/rare.png",
		Card.EPIC: "res://assets/runtime/ui/contracts/epic.png",
	}
	for contract: int in contract_paths:
		var contract_art := SoulCardContent.art_for(contract)
		_expect(contract_art != null and contract_art.resource_path == contract_paths[contract],
			"Full-color contract illustration for card %s" % contract)
		_expect(contract_art != SoulCardContent.TAG_ICONS[SoulChoices.Category.CONTRACT],
			"Contract illustration is separate from category icon")

	lab._diagnostic_cards.select(lab._diagnostic_cards.get_item_index(Card.COMMON))
	lab._show_diagnostic_cards(1, true)
	var overlay := lab._card_overlay
	if await _phase(overlay, Phase.WAITING):
		await _capture("lab-contract")
		_key(KEY_ESCAPE)
	await _phase(overlay, Phase.CLOSED)
	lab._diagnostic_cards.select(lab._diagnostic_cards.get_item_index(Card.NECROMANCER))
	lab._show_diagnostic_cards(1, true)
	if await _phase(overlay, Phase.WAITING):
		_expect(overlay._views[0]._title.get_content_height() <= overlay._views[0]._title.size.y
			and overlay._views[0]._description.get_content_height() <= overlay._views[0]._description.size.y,
			"Long recruitment title and description fit")
		var recruit_view := overlay._views[0]
		_expect(recruit_view._title.get_parsed_text() == SoulCardContent.title_for(Card.NECROMANCER),
			"Title markup renders as plain visible text")
		var light := recruit_view._highlight.get_theme_stylebox(&"panel") as StyleBoxFlat
		_expect(light != null and light.draw_center and light.bg_color.a > 0.0
			and recruit_view._highlight.get_index() == 0 and recruit_view._highlight.size == recruit_view.size,
			"Filled full-card glow sits behind the front texture")
		await _capture("lab-recruitment")
		_key(KEY_ESCAPE)
	await _phase(overlay, Phase.CLOSED)
	lab._diagnostic_cards.select(lab._diagnostic_cards.get_item_index(Card.VITALITY))
	lab._show_diagnostic_cards(3, false)
	if await _phase(overlay, Phase.WAITING):
		await _capture("lab-passives")
		var first := overlay._views[0]
		_mouse(first.get_global_transform_with_canvas() * first.pivot_offset, MOUSE_BUTTON_LEFT)
		if await _phase(overlay, Phase.BURNING):
			_expect(choices.stacks.is_empty(), "Diagnostic waits for burn")
			await _capture("lab-ashen-burn", 12)
		await _phase(overlay, Phase.CLOSED)
		lab.combat.advance(0.0)
		_expect(choices.stacks.get(Card.VITALITY, 0) == 1, "Diagnostic uses the shared executor once")
	_expect(lab._active_cards.item_count == 13, "Lab exposes all thirteen automatic effects")
	lab._tabs.current_tab = lab._active_cards.get_parent().get_parent().get_index()
	var group_center := lab.arena.tower.global_position + Vector2(148, 73)
	_spawn_card_targets(lab.combat, group_center)
	lab._active_cards.select(lab._active_cards.get_item_index(Card.INFERNO))
	lab._card_geometry.button_pressed = false
	lab.set_paused(true)
	lab._activate_lab_card()
	_expect(choices.queued_count() == 1 and lab.combat.skills.persistent_areas.active.is_empty(),
		"Direct activation obeys the lab pause")
	lab.combat.advance(0.0)
	_expect(lab.combat.skills.persistent_areas.active.size() == 1 and not lab.combat.visuals.card_effects.enabled,
		"Automatic effect remains functional with VFX hidden")
	lab._card_geometry.button_pressed = true
	lab.combat.advance(1.0)
	await _capture("lab-inferno")
	lab._active_cards.select(lab._active_cards.get_item_index(Card.THUNDERSTRIKE))
	lab._refresh_card_parameters()
	lab._activate_lab_card()
	lab.combat.advance(0.0)
	await _capture("lab-thunderstrike")
	lab._active_cards.select(lab._active_cards.get_item_index(Card.GUARDIAN_BLESSING))
	lab._refresh_card_parameters()
	lab._activate_lab_card()
	lab.combat.advance(0.0)
	await _capture("lab-guardian")
	lab._active_cards.select(lab._active_cards.get_item_index(Card.ABYSSAL_RIFT))
	lab._refresh_card_parameters()
	lab._activate_lab_card()
	lab.combat.advance(0.5)
	await _capture("lab-black-hole")
	lab._active_cards.select(lab._active_cards.get_item_index(Card.DIVINE_JUDGMENT))
	lab._refresh_card_parameters()
	lab._activate_lab_card()
	lab.combat.advance(0.15)
	await _capture("lab-freeze")
	lab._active_cards.select(lab._active_cards.get_item_index(Card.TIME_DISTORTION))
	lab._refresh_card_parameters()
	lab._activate_lab_card()
	lab.combat.advance(0.35)
	await _capture("lab-time-distortion")
	lab._time_chromatic.button_pressed = true
	lab.combat.advance(0.01)
	await _capture("lab-time-distortion-chromatic")

	lab._card_battle_enemies.value = 16
	lab._card_battle_heroes.value = 8
	lab._tower_safe.button_pressed = true
	lab._start_card_battle()
	var battle := lab.combat
	_expect(battle.enemy_targets().size() == 16 and battle.living_heroes().size() == 8,
		"Card battle starts the requested population and starting team")
	_expect(not battle.arena.tower.health.damage_enabled and not battle.allows_profile_progress(),
		"Card battle honors tower invulnerability and uses a disposable context")
	battle.hero_ai = false
	battle.enemy_ai = false
	for enemy in battle.enemy_targets().duplicate().slice(0, 10):
		enemy.receive_damage(10000.0)
	for frame in 240:
		battle.advance(1.0 / 60.0)
		if not battle.soul_choices.offer.is_empty():
			break
	_expect(battle.enemy_targets().size() == 16 and battle.soul_choices.total_ashes == 10
		and battle.soul_choices.offer.size() == 3 and not battle.journey.active(),
		"Natural kills replenish enemies and open one three-card offer")
	var battle_overlay: SoulChoiceOverlay
	for child in lab.arena.get_children():
		if child is SoulChoiceOverlay:
			battle_overlay = child
	if await _phase(battle_overlay, Phase.WAITING):
		await _capture("lab-card-battle")
		_key(KEY_RIGHT)
		_key(KEY_ENTER)
		await _phase(battle_overlay, Phase.CLOSED)
		_expect(battle.soul_choices.threshold == 18.0 and battle.journey.active(),
			"Selecting a natural offer consumes it and resumes the lab fight")
	var ashes_before := battle.soul_choices.bar_ashes
	lab.set_paused(true)
	lab._active_cards.select(lab._active_cards.get_item_index(Card.DIVINE_JUDGMENT))
	lab._activate_lab_card()
	_expect(battle.soul_choices.queued_count() == 1, "Specific cards can be queued during the respawning battle")
	battle.advance(0.0)
	_expect(battle.soul_choices.queued_count() == 0 and battle.soul_choices.bar_ashes == ashes_before,
		"Direct activation leaves Soul Bar progress intact")

	lab._diagnostic_cards.select(lab._diagnostic_cards.get_item_index(Card.VITALITY))
	var previous_stacks := battle.soul_choices.acquired_count(Card.VITALITY)
	lab._show_diagnostic_cards(1, false)
	if await _phase(lab._card_overlay, Phase.WAITING):
		_key(KEY_RIGHT)
		_key(KEY_ENTER)
		await _phase(lab._card_overlay, Phase.CLOSED)
		battle.advance(0.0)
		_expect(battle.soul_choices.acquired_count(Card.VITALITY) == previous_stacks + 1,
			"Cards tab applies the selected passive during the respawning battle")

	var run := HeroSkills.Execution.new()
	var ally := battle.living_heroes()[0]
	run.skill = HeroSkill.for_class(&"alchemist")
	run.target = battle.enemy_targets()[0]
	run.point = run.target.global_position
	run.target.queue_free()
	await process_frame
	_expect(not is_instance_valid(run.target), "Original flask target freed during windup")
	battle.skills._launch(ally, battle, run, run.point, 1.0, &"skill_damage")
	var flask := battle.projectiles_layer.get_child(-1) as CombatProjectile
	_expect(is_instance_valid(flask) and flask.fixed and flask.target == null
		and flask.destination == run.point + run.skill.projectile_landing_offset,
		"Flask still launches toward the saved ground destination")
	lab.closed.emit()
	await process_frame
	_expect(_profile.snapshot() == profile_before, "Diagnostic profile isolation")


func _test_run() -> void:
	_home.offer_selected.emit(0)
	_home.acquire.pressed.emit()
	_home.actions[&"SANCTUARY_BATTLE"].pressed.emit()
	if not is_instance_valid(_arena):
		_expect(false, "Run opened from sanctuary")
		return
	var prepared_arena := _arena
	_expect(_screen.visible and not _arena.combat.running and _profile.team().size() == 1
		and _screen.get_node("%Lineup").get_child_count() == _profile.team().size(),
		"Prepared lineup comes from the resolved contract; arena waits for explicit confirmation")
	await _capture("uir04-preparation")
	_screen.fight_button.pressed.emit()
	var combat := _arena.combat
	combat.set_physics_process(false)
	_expect(_arena == prepared_arena and not _screen.visible and _journey.state == CombatJourney.State.HORDE,
		"Confirmation starts the same arena")
	await _test_hud(combat)
	_spawn_card_targets(combat, _arena.tower.global_position + Vector2(150, 90))
	var overlay: SoulChoiceOverlay
	for child in _arena.get_children():
		if child is SoulChoiceOverlay:
			overlay = child
	var choices := combat.soul_choices
	var cost := choices.threshold
	choices.absorb(ceili(cost * 2.0) + choices.increment + 3)
	_expect(choices.offer_if_ready(combat), "Soul Bar opens a real offer")
	choices.offer.assign([Card.DIVINE_HEALING, Card.VITALITY, Card.INFERNO])
	var serial := choices.offer_id
	var ashes := choices.bar_ashes
	if not await _phase(overlay, Phase.REVEALING):
		return
	for view in overlay._views:
		_expect(view._back.size == view._face.size and view._back.position == view._face.position,
			"Same face and reverse geometry")
	if not await _phase(overlay, Phase.WAITING):
		return
	_expect(not overlay._has_card_focus(), "Reveal leaves all cards unfocused")
	_expect_layout(overlay)
	var headline := overlay._captions[0].get_global_rect()
	var top := (_run_hud.get_node("%Top") as Control).get_global_rect()
	_expect(headline.position.y >= top.end.y and headline.end.y <= overlay._views[1].get_global_rect().position.y,
		"Offer heading fits between the HUD and the revealed cards")
	await _capture("run-offer")
	var original_offer := choices.offer.duplicate()
	_key(KEY_ESCAPE)
	_mouse(overlay._cards.size * 0.5, MOUSE_BUTTON_RIGHT)
	_expect(choices.offer_id == serial and choices.offer == original_offer and choices.queued_count() == 0
		and _journey.choice_blocked, "Esc and right-click neither spend nor reroll an automatic offer")
	if not OS.get_environment("ASHEN_BATTLE_PREVIEW_DIR").is_empty():
		for frame in 5:
			await _capture("run-float-%02d" % frame, 1)
	var second := overlay._views[1]
	var anchors := overlay._anchors.duplicate()
	_mouse(second.get_global_transform_with_canvas() * second.pivot_offset, MOUSE_BUTTON_NONE)
	for frame in 12:
		await process_frame
	_expect(second.scale.x > 1.0 and second.get_parent().z_index == 1
		and overlay._anchors == anchors, "Hover raises only the hovered card without reflow")
	var right := overlay._views[2]
	_mouse(right.get_global_transform_with_canvas() * right.pivot_offset, MOUSE_BUTTON_LEFT)
	_expect(overlay._selected == right and overlay._highlighted == null,
		"Rapid click selects the pointed card and clears the hover state")
	if not await _phase(overlay, Phase.BURNING):
		return
	_expect(not _journey.active() and choices.queued_count() == 0, "Burn precedes selection registration")
	if not await _phase(overlay, Phase.CLOSED):
		return
	combat.advance(1.0)
	_expect(combat.skills.persistent_areas.active.is_empty() and choices.offer_id == serial + 1
		and choices.queued_count() == 1 and _journey.choice_blocked
		and is_equal_approx(choices.bar_ashes, ashes - cost), "First effect waits for queued offer; surplus preserved")
	choices.offer.assign([Card.FORTIFICATION, Card.METEOR, Card.VITALITY])
	if not await _phase(overlay, Phase.WAITING):
		return
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	if not await _phase(overlay, Phase.BURNING):
		return
	_expect(choices.stacks.is_empty() and not _journey.active(), "Second selection also holds combat through burn")
	await _phase(overlay, Phase.CLOSED)
	_expect(choices.queued_count() == 2 and choices.stacks.is_empty(), "UI registers both choices before activation")
	combat.advance(0.0)
	_expect(choices.stacks.get(Card.FORTIFICATION, 0) == 1 and _journey.active()
		and choices.offer.is_empty() and overlay._stage.get_child_count() == 0, "Final choice resumes and resolves once")
	_expect(choices.queued_count() == 0 and combat.skills.persistent_areas.active.size() == 1
		and is_equal_approx(combat.skills.persistent_areas.active[0].elapsed, 0.0), "Automatic area activates on the first active tick")
	await _capture("run-inferno")
	if "--run-only" in OS.get_cmdline_user_args():
		await _crowd_smoke(combat)
		await _test_boss_hud(combat)


func _test_hud(combat: ArenaCombat) -> void:
	var initial := root.size
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1360, 900)]:
		_resize(resolution)
		for index in 4:
			await process_frame
		var primary := _run_hud.get_node("%Top") as Control
		var soul_bar := _run_hud.get_node("%SoulBar") as ProgressBar
		_expect(root.get_visible_rect().encloses(primary.get_global_rect())
			and root.get_visible_rect().encloses(soul_bar.get_global_rect())
			and not soul_bar.show_percentage, "Camera-independent HUD and graphical Soul Bar fit " + str(resolution))
		await _capture("uir04-hud-%dx%d" % [resolution.x, resolution.y])
	_resize(initial)
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	_refresh()
	var encounter := _run_hud.get_node("%Encounter") as Label
	_expect(encounter.text.begins_with("Next boss"), "English encounter readout")
	await _capture("uir04-hud-en")
	TranslationServer.set_locale(locale)
	_refresh()
	var event_panel := combat.world_events.get_node("WorldEventHUD").get_child(0) as Control
	_expect(event_panel.position.y >= (_run_hud.get_node("%Top") as Control).get_rect().end.y,
		"The separate World Event layer clears the combat HUD")
	var seconds := _journey.combat_seconds
	_key(KEY_ESCAPE)
	_expect(_journey.paused and _pause_settings.is_visible_in_tree(), "Esc pauses and exposes the existing settings action")
	combat.advance(0.2)
	_expect(_journey.combat_seconds == seconds, "Combat clock stays frozen during pause")
	_key(KEY_ESCAPE)
	combat.advance(0.1)
	_expect(not _journey.paused and _journey.combat_seconds > seconds, "Esc resumes the current fight")
	var health := _arena.tower.health
	health.take_damage(1.0)
	_expect((_run_hud.get_node("%TowerBar") as ProgressBar).value == health.current, "Tower HP follows the health signal")
	var hero := combat.living_heroes()[0]
	var start := hero.global_position
	var destination := start + Vector2(64, 40)
	var pick_point := hero.get_sprite_rect().get_center()
	var transform := combat.arena.get_canvas_transform()
	var drag := combat.arena.get_node("HeroDrag")
	_left_button(transform * (start + pick_point), true)
	_expect(drag.preview.visible, "Hero selection opens the existing world-space preview")
	_left_button(transform * (combat.arena.tower.get_footprint().get_center() + pick_point), false)
	_expect(not drag.preview.visible and hero.global_position == start and combat.reposition_remaining == 0.0,
		"Invalid drop leaves the hero and its cooldown intact")
	_left_button(transform * (start + pick_point), true)
	_mouse(transform * (destination + pick_point), MOUSE_BUTTON_NONE)
	_left_button(transform * (destination + pick_point), false)
	_expect(hero.global_position.is_equal_approx(destination) and combat.reposition_remaining == combat.reposition_interval,
		"Valid drop starts the existing reposition cooldown")


func _left_button(point: Vector2, down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.position = point
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = down
	root.push_input(button, true)


func _crowd_smoke(combat: ArenaCombat) -> void:
	var stats := EnemyStats.new()
	stats.max_hp = 150.0
	stats.move_speed = 32.0
	stats.attack_damage = 0.0
	var origin := combat.arena.combat_bounds.position + Vector2(84, 125)
	for index in 180:
		var position := origin + Vector2((index % 20) * 43, floori(index / 20.0) * 25)
		combat.lightweight_enemies.spawn(ENEMIES.lightweight_pool[0], position, 1, stats)
	combat.set_physics_process(true)
	for frame in 45:
		await process_frame
	_expect(combat.enemy_targets().size() >= 160 and _journey.active() and _run_hud.visible,
		"Representative E11 crowd renders with the combat HUD active")
	await _capture("uir04-e11")


func _test_boss_hud(combat: ArenaCombat) -> void:
	combat.set_physics_process(false)
	_journey.horde_seconds = _journey.current_depth().horde_seconds - 0.02
	combat.advance(0.03)
	_refresh()
	var boss_frame := _run_hud.get_node("%BossFrame") as Control
	_expect(_journey.state == CombatJourney.State.BOSS and _encounter.get_node("%Notice").visible
		and not boss_frame.visible and not _boss_hp.visible,
		"The boss warning replaces the countdown without displaying premature HP")
	combat.advance(_journey.boss_arrival_seconds + 0.02)
	_refresh()
	if combat._bosses.is_empty():
		_expect(false, "Encounter spawns the real boss")
		return
	var boss := combat._bosses[0]
	_expect(_boss_hp.is_visible_in_tree() and _boss_hp.max_value == boss.health.maximum,
		"The actual boss health is shown above the arena")
	boss.health.take_damage(1.0)
	_expect(_boss_hp.value == boss.health.current, "Boss HP follows the health signal")
	await _capture("uir04-boss")


func _spawn_card_targets(combat: ArenaCombat, center: Vector2) -> void:
	var stats := EnemyStats.new()
	stats.max_hp = 150
	stats.move_speed = 0.0
	stats.attack_damage = 0
	for offset in [Vector2.ZERO, Vector2(25, -9), Vector2(-22, 18)]:
		var enemy := combat.lightweight_enemies.spawn(ENEMIES.lightweight_pool[0], center + offset, 1, stats)
		_expect(enemy != null, "Fixture spawns a visible enemy group")


func _expect_layout(overlay: SoulChoiceOverlay) -> void:
	var previous := Rect2()
	for view in overlay._views:
		var rect := view.get_global_rect()
		_expect(not rect.intersects(previous) and overlay._cards.get_rect().encloses(rect), "Responsive layout fits")
		_expect(view._description.get_content_height() <= view._description.size.y, "Description fits")
		previous = rect


func _phase(overlay: SoulChoiceOverlay, desired: SoulChoiceOverlay.Phase) -> bool:
	for frame in 150:
		if is_instance_valid(overlay) and overlay.phase == desired:
			return true
		await process_frame
	_expect(false, "Expected %s, got %s" % [Phase.keys()[desired], Phase.keys()[overlay.phase]])
	return false


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _mouse(point: Vector2, button: MouseButton) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	if button == MOUSE_BUTTON_NONE:
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)


func _resize(resolution: Vector2i) -> void:
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
	root.size = resolution


func _capture(label: String, frames := 2) -> void:
	var directory := OS.get_environment("ASHEN_BATTLE_PREVIEW_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(label + ".png"))


func _expect(condition: bool, context: String) -> void:
	if not condition:
		_failed = true
		push_error(context)
