extends SceneTree

const ARENA := preload("res://scenes/arena.tscn")
const CATALOG := preload("res://data/enemies/species_catalog.tres")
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
var _sample_depth := -1
var _sample_phase := -1
var _next_sample := 60
var _common_kills: int
var _peak_commons: int


static func prepare(arena: AshenArena, start_depth := 1) -> CombatJourney:
	var slice := CombatJourney.new()
	slice.depth_index = clampi(start_depth, 1, CombatJourney.DEPTH_COUNT) - 1
	for index in CombatJourney.DEPTH_COUNT:
		var depth := JourneyDepth.new()
		depth.lower_new_level = 2 * index + 1
		depth.initial_budget = depth.lower_new_level
		depth.final_budget = depth.lower_new_level + 4 + index
		depth.common_capacity += index * 2
		var oldest := maxi(1, depth.lower_new_level - 2)
		for species in CATALOG.lightweight_pool:
			if species.catalog_level >= oldest and species.catalog_level <= depth.lower_new_level + 1:
				depth.pool.append(species)
		slice.depths.append(depth)
	arena.auto_start = false
	arena.get_node("Combat").journey = slice
	return slice


func _initialize() -> void:
	_open_slice.call_deferred()


func _open_slice() -> void:
	var arena: AshenArena = ARENA.instantiate()
	var start_depth := 1
	var arguments := OS.get_cmdline_user_args()
	for argument in arguments:
		if argument.begins_with("--depth="):
			var value := argument.trim_prefix("--depth=")
			if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > CombatJourney.DEPTH_COUNT:
				push_error("P03.2: --depth=1..5")
				arena.free()
				quit(1)
				return
			start_depth = value.to_int()
		elif argument.begins_with("--seed=") and argument.trim_prefix("--seed=").is_valid_int():
			arena.get_node("Combat").spawn_seed = argument.trim_prefix("--seed=").to_int()
	_journey = prepare(arena, start_depth)
	_journey.use_lesser_bosses = true
	root.add_child(arena)
	current_scene = arena
	arena.get_node("CombatFeedback/RunProgress").hide()
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	for argument in OS.get_cmdline_user_args():
		if argument in ["--locale=en", "--locale=pt_BR"]:
			TranslationServer.set_locale(argument.trim_prefix("--locale="))

	_attach_journey_hud(arena)
	if "--sample" in arguments:
		arena.combat.enemy_died.connect(_count_sample_kill)
		arena.combat.lightweight_enemies.enemy_added.connect(_track_sample_peak.bind(arena.combat))
		process_frame.connect(_sample.bind(arena.combat))


func _attach_journey_hud(arena: AshenArena) -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 5
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	arena.add_child(overlay)
	_hud_arena = arena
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
	_continue.pressed.connect(_proceed)
	_hud.add_child(_continue)
	_pause = Button.new()
	_pause.pressed.connect(_toggle_pause)
	_hud.add_child(_pause)
	process_frame.connect(_refresh)
	overlay.tree_exiting.connect(func() -> void: process_frame.disconnect(_refresh), CONNECT_ONE_SHOT)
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
	var phase := _journey.state
	var phase_key := PHASE_KEYS[phase]
	if phase == CombatJourney.State.ENDED and _journey.ending == CombatJourney.Ending.DEFEAT:
		phase_key = &"JOURNEY_DEFEAT"
	elif phase == CombatJourney.State.TRANSITION and _journey.depth_index == CombatJourney.DEPTH_COUNT - 1:
		phase_key = &"JOURNEY_FINAL_TRANSITION"
	var status_text := tr(&"JOURNEY_HUD").format({
		"depth": DEPTH_LABELS[_journey.depth_index], "clock": _clock(_journey.combat_seconds), "phase": tr(phase_key)})
	if phase == CombatJourney.State.HORDE:
		status_text += "\n" + tr(&"JOURNEY_HORDE_CLOCK").format({"clock": _clock(ceilf(
			_journey.current_depth().horde_seconds - _journey.horde_seconds))})
	_boss_hp.hide()
	if phase == CombatJourney.State.BOSS:
		var bosses := _hud_arena.combat._bosses
		if _journey.lesser_index >= 0:
			var boss_name := tr("P081_" + String(LesserBossSpec.IDS[_journey.lesser_index]).to_upper())
			status_text += "\n" + (tr("P081_ARRIVAL") % boss_name if bosses.is_empty() else "☠ " + boss_name)
		elif _journey.greater_index >= 0:
			var boss_name := tr("P082_" + String(GreaterBossSpec.IDS[_journey.greater_index]).to_upper())
			status_text += "\n" + (tr("P081_ARRIVAL") % boss_name if bosses.is_empty() else "☠☠ " + boss_name)
		elif _journey.supreme_index >= 0:
			var boss_name := tr("P083_" + String(SupremeBossSpec.IDS[_journey.supreme_index]).to_upper())
			status_text += "\n" + (tr("P081_ARRIVAL") % boss_name if bosses.is_empty() else "☠☠☠ " + boss_name)
		elif not bosses.is_empty():
			status_text += "\n" + tr("P081_PLACEHOLDER")
		if not bosses.is_empty():
			var health := bosses[0].health
			_boss_hp.max_value = health.maximum
			_boss_hp.value = health.current
			_boss_hp.show()
	if _status.text != status_text:
		_status.text = status_text
	_continue.visible = phase in [CombatJourney.State.PREPARATION, CombatJourney.State.REWARD]
	_continue.text = tr(&"JOURNEY_START" if phase == CombatJourney.State.PREPARATION else &"JOURNEY_CONFIRM")
	_pause.visible = not _journey.choice_blocked and phase in [
		CombatJourney.State.HORDE, CombatJourney.State.BOSS, CombatJourney.State.TRANSITION]
	_pause.text = tr(&"JOURNEY_RESUME" if _journey.paused else &"JOURNEY_PAUSE")
	paused = not _journey.active()


func _clock(seconds: float) -> String:
	var whole := floori(seconds)
	return "%02d:%02d" % [floori(seconds / 60.0), whole % 60]


func _count_sample_kill(_id: int, _species: StringName, kind: EnemySpecies.Kind,
		_context: ArenaCombat.Context) -> void:
	if kind == EnemySpecies.Kind.COMMON:
		_common_kills += 1


func _track_sample_peak(_enemy: Node, combat: ArenaCombat) -> void:
	_peak_commons = maxi(_peak_commons, combat.lightweight_enemies.count())


func _sample(combat: ArenaCombat) -> void:
	var current_count := combat.lightweight_enemies.count()
	if _sample_depth != _journey.depth_index:
		_sample_depth = _journey.depth_index
		_next_sample = 60
		_common_kills = 0
		_peak_commons = current_count
	var phase := _journey.state
	var reached_mark := _journey.horde_seconds >= _next_sample - 0.000001
	if reached_mark or phase != _sample_phase:
		var tower_hp := combat.arena.tower.health.current if is_instance_valid(combat.arena.tower) else 0.0
		print("P03_SAMPLE seed=%d depth=%d phase=%s horde=%.2f combat=%.2f alive=%d peak=%d kills=%d tower=%.2f hero_losses=%d" % [
			combat.spawn_seed, _sample_depth + 1, CombatJourney.State.keys()[phase],
			_journey.horde_seconds, _journey.combat_seconds, current_count, _peak_commons,
			_common_kills, tower_hp, combat._hero_deaths])
		if reached_mark:
			_next_sample += 60
	_sample_phase = phase
