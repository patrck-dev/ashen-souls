extends SceneTree

const ARENA := preload("res://scenes/arena.tscn")
const ARENA_HUD := preload("res://scenes/ui/arena_run_hud.tscn")
const CATALOG := preload("res://data/enemies/species_catalog.tres")
const DEPTH_PROFILES: Array[JourneyDepth] = [
	preload("res://data/journey/depth_1.tres"),
	preload("res://data/journey/depth_2.tres"),
	preload("res://data/journey/depth_3.tres"),
	preload("res://data/journey/depth_4.tres"),
	preload("res://data/journey/depth_5.tres"),
]
const PHASE_KEYS: Array[StringName] = [
	&"JOURNEY_PREPARATION", &"JOURNEY_HORDE", &"JOURNEY_BOSS",
	&"JOURNEY_REWARD", &"JOURNEY_TRANSITION", &"JOURNEY_ENDED",
	&"P084_REWARD_CHOICES",
]
const DEPTH_LABELS := ["I", "II", "III", "IV", "V"]

var _journey: CombatJourney
var _hud: VBoxContainer
var _hud_arena: AshenArena
var _status: Label
var _continue: Button
var _pause: Button
var _boss_hp: ProgressBar
var _has_terminal_action := false
var _run_hud: ArenaRunHUD
var _hud_sample_due := 0
var _hud_flags := -1
static func prepare(arena: AshenArena, start_depth := 1) -> CombatJourney:
	var slice := CombatJourney.new()
	slice.depth_index = clampi(start_depth, 1, CombatJourney.DEPTH_COUNT) - 1
	var combat := arena.get_node(^"Combat") as ArenaCombat
	for index in DEPTH_PROFILES.size():
		var depth := DEPTH_PROFILES[index].duplicate() as JourneyDepth
		depth.lower_new_level = 2 * index + 1
		depth.common_capacity = combat.common_enemy_limit
		depth.pool = []
		var oldest := maxi(1, depth.lower_new_level - 2)
		for species in CATALOG.lightweight_pool:
			if species.catalog_level >= oldest and species.catalog_level <= depth.lower_new_level + 1:
				depth.pool.append(species)
		slice.depths.append(depth)
	arena.auto_start = false
	combat.journey = slice
	return slice


func _attach_journey_hud(arena: AshenArena, cinematic := false) -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 5
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	arena.add_child(overlay)
	_hud_arena = arena
	if cinematic:
		_run_hud = ARENA_HUD.instantiate() as ArenaRunHUD
		overlay.add_child(_run_hud)
		_run_hud.bind_combat(arena)
		_hud = _run_hud.context
		_status = _run_hud.status
		_continue = _run_hud.proceed
		_pause = _run_hud.pause_button
		_boss_hp = _run_hud.boss_hp
		_hud_flags = -1
		_hud_sample_due = 0
		_wire_journey_hud(overlay, _tick_cinematic_hud)
		return
	_hud = VBoxContainer.new()
	if arena.combat.soul_choices == null:
		_hud.position = Vector2(224, 16)
		overlay.add_child(_hud)
	else:
		var plate := PanelContainer.new()
		plate.theme = preload("res://data/ui/sanctuary_theme.tres")
		plate.position = Vector2(16, 16)
		plate.custom_minimum_size.x = 345
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(plate)
		plate.add_child(_hud)
		_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status = Label.new()
	if arena.combat.soul_choices == null:
		_status.add_theme_constant_override(&"outline_size", 5)
	else:
		_status.custom_minimum_size.x = 315
		_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.add_child(_status)
	_boss_hp = ProgressBar.new()
	_boss_hp.custom_minimum_size = Vector2(280, 12)
	_boss_hp.show_percentage = false
	if arena.combat.soul_choices == null:
		var hp_fill := StyleBoxFlat.new()
		hp_fill.bg_color = Color("#d36a56")
		var hp_track := StyleBoxFlat.new()
		hp_track.bg_color = Color("#432c2b")
		_boss_hp.add_theme_stylebox_override(&"fill", hp_fill)
		_boss_hp.add_theme_stylebox_override(&"background", hp_track)
	_hud.add_child(_boss_hp)
	_continue = Button.new()
	if arena.combat.soul_choices != null:
		_continue.theme_type_variation = &"PrimaryButton"
	_hud.add_child(_continue)
	_pause = Button.new()
	_hud.add_child(_pause)
	_wire_journey_hud(overlay, _refresh)


func _wire_journey_hud(overlay: CanvasLayer, update: Callable) -> void:
	_continue.pressed.connect(_proceed)
	_pause.pressed.connect(_toggle_pause)
	process_frame.connect(update)
	overlay.tree_exiting.connect(func() -> void: process_frame.disconnect(update), CONNECT_ONE_SHOT)
	_refresh()


func _tick_cinematic_hud() -> void:
	var flags := int(_journey.state) | (int(_journey.paused) << 3) | (int(_journey.choice_blocked) << 4)
	var now := Time.get_ticks_msec()
	if flags != _hud_flags or now >= _hud_sample_due:
		_hud_flags = flags
		_hud_sample_due = now + roundi(_run_hud.sample_interval * 1000.0)
		_refresh()


func _proceed() -> void:
	if _journey.state == CombatJourney.State.PREPARATION:
		_journey.begin()
	else:
		_journey.confirm_reward()
	_refresh()


func _toggle_pause() -> void:
	if _journey.choice_blocked:
		return
	_journey.paused = not _journey.paused
	_refresh()


func _refresh() -> void:
	if _hud_arena.tower.showing_destruction():
		_hud.hide()
		_continue.hide()
		_pause.hide()
		if is_instance_valid(_run_hud):
			_run_hud.hide()
		return
	_hud.show()
	if is_instance_valid(_run_hud):
		_run_hud.show()
	var phase := _journey.state
	var phase_key := PHASE_KEYS[phase]
	if phase == CombatJourney.State.ENDED and _journey.ending == CombatJourney.Ending.DEFEAT:
		phase_key = &"JOURNEY_DEFEAT"
	elif phase == CombatJourney.State.ENDED and _journey.ending == CombatJourney.Ending.VICTORY:
		phase_key = &"RESULT_VICTORY"
	elif phase == CombatJourney.State.TRANSITION and _journey.depth_index == CombatJourney.DEPTH_COUNT - 1:
		phase_key = &"JOURNEY_FINAL_TRANSITION"
	var status_text := tr(&"JOURNEY_HUD").format({
		"depth": DEPTH_LABELS[_journey.depth_index], "clock": _clock(_journey.combat_seconds), "phase": tr(phase_key)})
	if phase == CombatJourney.State.HORDE:
		status_text += "\n" + tr(&"JOURNEY_HORDE_CLOCK").format({"clock": _clock(ceilf(
			_journey.current_depth().horde_seconds - _journey.horde_seconds))})
	var boss_caption := _boss_caption() if phase == CombatJourney.State.BOSS else ""
	if is_instance_valid(_run_hud):
		var depth := "%s / %s" % [DEPTH_LABELS[_journey.depth_index], DEPTH_LABELS.back()]
		_run_hud.update_readouts(_hud_arena.combat, depth, phase_key, boss_caption)
	else:
		_boss_hp.hide()
	if phase == CombatJourney.State.BOSS and not is_instance_valid(_run_hud):
		var bosses := _hud_arena.combat._bosses
		if not boss_caption.is_empty():
			status_text += "\n" + boss_caption
		if not bosses.is_empty():
			var health := bosses[0].health
			_boss_hp.max_value = health.maximum
			_boss_hp.value = health.current
			_boss_hp.show()
	if _status.text != status_text:
		_status.text = status_text
	_continue.visible = phase in [CombatJourney.State.PREPARATION, CombatJourney.State.REWARD] \
		or (_has_terminal_action and phase == CombatJourney.State.ENDED)
	if phase != CombatJourney.State.ENDED:
		_continue.text = tr(&"JOURNEY_START" if phase == CombatJourney.State.PREPARATION else &"JOURNEY_CONFIRM")
	_pause.visible = not _journey.choice_blocked and phase in [
		CombatJourney.State.HORDE, CombatJourney.State.BOSS, CombatJourney.State.TRANSITION]
	_pause.text = tr(&"JOURNEY_RESUME" if _journey.paused else &"JOURNEY_PAUSE")
	paused = not _journey.active()


func _boss_caption() -> String:
	var boss_name := ""
	var rank := ""
	if _journey.lesser_index >= 0:
		boss_name = tr("P081_" + String(LesserBossSpec.IDS[_journey.lesser_index]).to_upper())
		rank = "☠ "
	elif _journey.greater_index >= 0:
		boss_name = tr("P082_" + String(GreaterBossSpec.IDS[_journey.greater_index]).to_upper())
		rank = "☠☠ "
	elif _journey.supreme_index >= 0:
		boss_name = tr("P083_" + String(SupremeBossSpec.IDS[_journey.supreme_index]).to_upper())
		rank = "☠☠☠ "
	elif _journey.is_final_encounter():
		boss_name = tr(&"P142_DEMON_LORD")
	if boss_name.is_empty():
		return tr(&"P081_PLACEHOLDER") if not _hud_arena.combat._bosses.is_empty() else ""
	return tr(&"P081_ARRIVAL") % boss_name if _hud_arena.combat._bosses.is_empty() else rank + boss_name


func _clock(seconds: float) -> String:
	return ArenaRunHUD.clock(seconds)


