class_name SoulChoiceOverlay
extends Node2D

enum Phase { CLOSED, PRESENTING, REVEALING, WAITING, SELECTING, BURNING, CLOSING }

const THEME := preload("res://data/ui/sanctuary_home_theme.tres")
const STYLE := preload("res://data/ui/soul_card_style.tres")

signal diagnostic_resolved(applied: bool)

var combat: ArenaCombat
var toggle_pause: Callable
var settings_open: Callable
var diagnostic := false
var show_legacy_meter := true
var phase := Phase.CLOSED
var _choices: SoulChoices
var _last_locale := ""
var _bar: ProgressBar
var _run_total: Label
var _pending_recruits: Label
var _cards: Control
var _scrim: ColorRect
var _stage: Node2D
var _close_preview: Button
var _captions: Array[Label] = []
var _sound: AudioStreamPlayer
var _views: Array[SoulCardView] = []
var _slots: Array[Node2D] = []
var _anchors: Array[Vector2] = []
var _hover: Dictionary[SoulCardView, Tween] = {}
var _highlighted: SoulCardView
var _motion: Tween
var _float: Tween
var _displayed := 0
var _preview_only := false
var _selected: SoulCardView
var _shown_total := -1
var _shown_hero_souls := -1
var _shown_pending_recruits := 0
static var _default_sound: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20
	var layer := CanvasLayer.new()
	layer.layer = 11 if diagnostic or combat.lab_card_battle else 7
	add_child(layer)
	if not diagnostic and show_legacy_meter:
		var plate := PanelContainer.new()
		plate.theme = preload("res://data/ui/sanctuary_theme.tres")
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(plate)
		if combat.lab_card_battle:
			plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
			plate.offset_left = -130
			plate.offset_right = 130
		else:
			plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			plate.offset_left = 16
			plate.offset_right = 276
		plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
		plate.offset_top = -16
		plate.offset_bottom = -16
		var sidebar := VBoxContainer.new()
		sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(sidebar)
		var title := Label.new()
		title.text = tr("P05_SOUL_BAR")
		title.theme_type_variation = &"Heading"
		sidebar.add_child(title)
		_bar = ProgressBar.new()
		_bar.max_value = 1.0
		_bar.step = 0.0
		_bar.show_percentage = false
		_bar.custom_minimum_size.y = 12
		sidebar.add_child(_bar)
		_run_total = Label.new()
		sidebar.add_child(_run_total)
		_pending_recruits = Label.new()
		_pending_recruits.hide()
		sidebar.add_child(_pending_recruits)

	_cards = Control.new()
	_cards.theme = THEME
	layer.add_child(_cards)
	_cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cards.resized.connect(_layout)
	_cards.hide()
	_scrim = ColorRect.new()
	_scrim.color = Color(0.023, 0.018, 0.023, 0.0)
	_cards.add_child(_scrim)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage = Node2D.new()
	_cards.add_child(_stage)
	if not diagnostic and not show_legacy_meter:
		_add_caption(&"ARENA_CHOOSE_CARD", &"SectionTitle", Control.PRESET_CENTER_TOP, STYLE.prompt_top)
		_add_caption(&"ARENA_CARD_KEYS", &"Footnote", Control.PRESET_CENTER_BOTTOM, -30.0)

	_close_preview = Button.new()
	_close_preview.text = &"CARD_LAB_CLOSE"
	_close_preview.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_preview.pressed.connect(_close)
	_cards.add_child(_close_preview)
	_close_preview.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_close_preview.offset_top = -50
	_close_preview.offset_bottom = -16
	_close_preview.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_close_preview.hide()

	_sound = AudioStreamPlayer.new()
	_sound.stream = STYLE.selection_sound if STYLE.selection_sound != null else _selection_chime()
	_sound.volume_db = STYLE.sound_volume_db
	add_child(_sound)


func _process(delta: float) -> void:
	var language := TranslationServer.get_locale()
	var locale_changed := language != _last_locale
	_last_locale = language
	if not diagnostic:
		var choices := combat.soul_choices
		if show_legacy_meter:
			_update_hud(choices, delta, locale_changed)
		if not choices.offer.is_empty() and (phase == Phase.CLOSED or _displayed != choices.offer_id):
			_displayed = choices.offer_id
			_present(choices.offer, choices)
		elif choices.offer.is_empty() and phase not in [Phase.CLOSING, Phase.CLOSED]:
			_close(true)
	if locale_changed and phase != Phase.BURNING:
		for view in _views:
			view.refresh(_choices)


func _update_hud(choices: SoulChoices, delta: float, locale_changed: bool) -> void:
	_bar.value = move_toward(_bar.value, choices.fill(), delta * 3.0)
	if locale_changed or _shown_total != choices.total_ashes or _shown_hero_souls != choices.total_hero_souls:
		_shown_total = choices.total_ashes
		_shown_hero_souls = choices.total_hero_souls
		_run_total.text = tr("P05_RUN_TOTAL").format({"amount": _shown_total})
		if combat.journey.use_boss_chests:
			_run_total.text += "\n" + tr("P084_RUN_SOULS").format({"amount": _shown_hero_souls})
	var pending_count := choices.pending_recruit_count()
	if locale_changed or _shown_pending_recruits != pending_count:
		_shown_pending_recruits = pending_count
		_pending_recruits.visible = pending_count > 0
		if pending_count > 0:
			_pending_recruits.text = tr("P084_PENDING_RECRUITS") % pending_count


func busy() -> bool:
	return phase != Phase.CLOSED


func show_diagnostic(ids: Array[int], choices: SoulChoices, preview_only := false) -> void:
	if not diagnostic or busy():
		return
	_preview_only = preview_only
	_present(ids, choices)


func _present(ids: Array[int], choices: SoulChoices) -> void:
	phase = Phase.PRESENTING
	_clear()
	_choices = choices
	_cards.show()
	_scrim.color.a = 0.0
	_close_preview.hide()
	for caption in _captions:
		caption.show()
	var face := STYLE.face_size()
	for index in ids.size():
		var slot := Node2D.new()
		_stage.add_child(slot)
		_slots.append(slot)
		var anchor := Vector2((index - (ids.size() - 1) * 0.5) * (face.x + STYLE.spacing), 0.0)
		_anchors.append(anchor)
		slot.position = anchor + Vector2(0, 48)
		var view := SoulCardView.new()
		slot.add_child(view)
		view.setup(ids[index], choices, STYLE)
		view.position = -face * 0.5
		view.scale = Vector2.ONE * 0.87
		view.modulate.a = 0.0
		view.pressed.connect(_select.bind(view))
		view.mouse_entered.connect(_hover_card.bind(view, true))
		view.mouse_exited.connect(_hover_card.bind(view, false))
		view.focus_entered.connect(_focus_card.bind(view, true))
		view.focus_exited.connect(_focus_card.bind(view, false))
		_views.append(view)
	_layout()

	_motion = _tween(STYLE.entry_curve as Tween.TransitionType).set_parallel()
	_motion.tween_property(_scrim, "color:a", STYLE.overlay_opacity, STYLE.entry_duration)
	for index in _views.size():
		var delay := index * STYLE.entry_stagger
		_motion.tween_property(_slots[index], "position", _anchors[index], STYLE.entry_duration).set_delay(delay)
		_motion.tween_property(_views[index], "scale", Vector2.ONE, STYLE.entry_duration).set_delay(delay)
		_motion.tween_property(_views[index], "modulate:a", 1.0, STYLE.entry_duration).set_delay(delay)
	_motion.chain().tween_callback(_reveal)


func _layout() -> void:
	if _views.is_empty():
		return
	var face := STYLE.face_size()
	var row_width := face.x * _views.size() + STYLE.spacing * (_views.size() - 1)
	var available := _cards.size - STYLE.viewport_margin * 2.0
	var stage_offset := 0.0
	if not diagnostic and not show_legacy_meter:
		available.y -= STYLE.prompt_clearance
		stage_offset = STYLE.combat_stage_offset
	var zoom := minf(1.0, minf(available.x / (row_width + face.x * (STYLE.hover_scale - 1.0)),
		available.y / (face.y * STYLE.selection_scale)))
	_stage.position = _cards.size * 0.5 + Vector2(0.0, stage_offset)
	_stage.scale = Vector2.ONE * maxf(0.05, zoom)


func _add_caption(key: StringName, variant: StringName, preset: Control.LayoutPreset, y: float) -> void:
	var caption := Label.new()
	caption.text = key
	caption.theme_type_variation = variant
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_child(caption)
	caption.set_anchors_and_offsets_preset(preset)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.offset_top = y
	caption.offset_bottom = y
	_captions.append(caption)


func _reveal() -> void:
	phase = Phase.REVEALING
	_motion = _tween(STYLE.flip_curve as Tween.TransitionType).set_parallel()
	var half := STYLE.flip_duration * 0.5
	for index in _views.size():
		var view := _views[index]
		var delay := index * STYLE.entry_stagger
		_motion.tween_property(view, "scale:x", 0.0, half).set_delay(delay)
		_motion.tween_callback(view.show_front.bind(true)).set_delay(delay + half)
		_motion.tween_property(view, "scale:x", 1.0, half).set_delay(delay + half)
		_motion.tween_callback(_enable_card.bind(view)).set_delay(delay + STYLE.flip_duration)
	_motion.chain().tween_callback(_wait_for_choice)


func _wait_for_choice() -> void:
	phase = Phase.WAITING
	if diagnostic:
		_close_preview.show()
	if _preview_only:
		_close_preview.grab_focus()
	else:
		for index in _views.size():
			var view := _views[index]
			view.focus_neighbor_left = view.get_path_to(_views[posmod(index - 1, _views.size())])
			view.focus_neighbor_right = view.get_path_to(_views[(index + 1) % _views.size()])
	_float = _tween(Tween.TRANS_LINEAR).set_loops()
	_float.tween_method(_float_cards, 0.0, TAU, STYLE.floating_period)


func _enable_card(view: SoulCardView) -> void:
	if _preview_only:
		return
	view.set_interactive(true)
	if Rect2(Vector2.ZERO, view.size).has_point(view.get_local_mouse_position()):
		_hover_card(view, true)


func _float_cards(angle: float) -> void:
	for index in _slots.size():
		var offset := sin(angle + TAU * index / _slots.size())
		_slots[index].position = _anchors[index] + Vector2(0, offset * STYLE.floating_amplitude)
		_slots[index].rotation = deg_to_rad(offset * STYLE.floating_rotation)


func _focus_card(view: SoulCardView, focused: bool) -> void:
	# Pointer hover and keyboard focus share the same visual treatment.
	if not view.get_global_rect().has_point(view.get_global_mouse_position()):
		_hover_card(view, focused)


func _hover_card(view: SoulCardView, hovered: bool) -> void:
	if phase not in [Phase.REVEALING, Phase.WAITING] or _preview_only or view.disabled:
		return
	if hovered and _highlighted != null and _highlighted != view:
		_hover_card(_highlighted, false)
	if hovered:
		_highlighted = view
	elif _highlighted == view:
		_highlighted = null
	if _hover.has(view):
		_hover[view].kill()
	var slot := view.get_parent() as Node2D
	slot.z_index = 1 if hovered else 0
	var tween := _tween(STYLE.interaction_curve as Tween.TransitionType).set_parallel()
	_hover[view] = tween
	tween.tween_property(view, "scale", Vector2.ONE * (STYLE.hover_scale if hovered else 1.0), STYLE.hover_duration)
	tween.tween_property(view, "position:y",
		-view.pivot_offset.y - (STYLE.hover_lift if hovered else 0.0), STYLE.hover_duration)
	tween.tween_property(view, "glow", 1.0 if hovered else 0.0, STYLE.hover_duration)


func _select(view: SoulCardView) -> void:
	if phase not in [Phase.REVEALING, Phase.WAITING] or _preview_only or view.disabled:
		return
	if phase == Phase.REVEALING:
		_motion.kill()
	phase = Phase.SELECTING
	_close_preview.hide()
	for caption in _captions:
		caption.hide()
	_selected = view
	_stop_idle()
	if DisplayServer.get_name() != "headless":
		_sound.play()
	_motion = _tween(STYLE.interaction_curve as Tween.TransitionType).set_parallel()
	for index in _views.size():
		var other := _views[index]
		var slot := _slots[index]
		if other == view:
			slot.z_index = 2
			_motion.tween_property(slot, "position", Vector2.ZERO, STYLE.selection_duration)
			_motion.tween_property(slot, "rotation", 0.0, STYLE.selection_duration)
			_motion.tween_property(view, "position", -view.pivot_offset, STYLE.selection_duration)
			_motion.tween_property(view, "scale", Vector2.ONE * STYLE.selection_scale, STYLE.selection_duration)
			_motion.tween_property(view, "glow", 1.0, STYLE.selection_duration)
		else:
			var exit := _cards.size.y / (2.0 * _stage.scale.y) + other.size.y
			_motion.tween_property(slot, "position:y", exit, STYLE.rejected_exit).set_trans(STYLE.exit_curve as Tween.TransitionType).set_ease(Tween.EASE_IN)
			_motion.tween_property(other, "modulate:a", 0.0, STYLE.rejected_exit)
	_motion.chain().tween_callback(_start_burn)


func _start_burn() -> void:
	phase = Phase.BURNING
	_cards.show()
	_selected.burn()
	_motion = _tween()
	_motion.tween_interval(STYLE.burn_duration)
	_motion.tween_callback(_resolve)


func _resolve() -> void:
	var card := _selected.card
	var applied: bool
	if diagnostic:
		applied = _choices.diagnose(combat, card)
		diagnostic_resolved.emit(applied)
	else:
		applied = _choices.select(combat, card, _displayed)
	if applied or diagnostic or _choices.offer.is_empty():
		_close(true)
	else:
		_present(_choices.offer, _choices)


func _input(event: InputEvent) -> void:
	if settings_open.is_valid() and settings_open.call():
		return
	if busy():
		if diagnostic and phase in [Phase.PRESENTING, Phase.REVEALING, Phase.WAITING] \
				and event.is_action_pressed(&"ui_cancel"):
			_close()
			get_viewport().set_input_as_handled()
		elif phase == Phase.WAITING and not _preview_only and not _has_card_focus() \
				and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")
				or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")):
			var backwards := event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev")
			_views[-1 if backwards else 0].grab_focus()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.double_click:
			get_viewport().set_input_as_handled()
	elif not diagnostic:
		var can_pause := combat.soul_choices.offer.is_empty() and combat.journey.state in [
			CombatJourney.State.HORDE, CombatJourney.State.BOSS, CombatJourney.State.TRANSITION]
		if can_pause and toggle_pause.is_valid() and event.is_action_pressed(&"ui_cancel"):
			toggle_pause.call()
			get_viewport().set_input_as_handled()


func _has_card_focus() -> bool:
	var focused := get_viewport().gui_get_focus_owner() as SoulCardView
	return focused != null and _views.has(focused)


func _stop_idle() -> void:
	if _float != null:
		_float.kill()
	for tween in _hover.values():
		tween.kill()
	_hover.clear()
	_highlighted = null
	for view in _views:
		view.set_interactive(false)


func _clear() -> void:
	if _motion != null:
		_motion.kill()
	_stop_idle()
	for slot in _slots:
		_stage.remove_child(slot)
		slot.queue_free()
	_slots.clear()
	_views.clear()
	_anchors.clear()
	_selected = null


func _close(immediate := false) -> void:
	phase = Phase.CLOSING
	_clear()
	_close_preview.hide()
	if immediate:
		_finish_close()
		return
	_motion = _tween()
	_motion.tween_property(_scrim, "color:a", 0.0, STYLE.hover_duration)
	_motion.tween_callback(_finish_close)


func _finish_close() -> void:
	_cards.hide()
	phase = Phase.CLOSED


func _tween(curve: Tween.TransitionType = Tween.TRANS_CUBIC) -> Tween:
	return create_tween().set_trans(curve).set_ease(Tween.EASE_OUT)


static func title_for(card: int) -> String:
	return SoulCardContent.title_for(card)


static func _selection_chime() -> AudioStreamWAV:
	if _default_sound != null:
		return _default_sound
	const RATE := 22050
	var samples := PackedByteArray()
	samples.resize(roundi(RATE * 0.26) * 2)
	for index in (samples.size() >> 1):
		var time := float(index) / RATE
		var strike := sin(TAU * 392.0 * time) * 0.54 + sin(TAU * 587.33 * time) * 0.28
		strike += sin(TAU * 1174.66 * time) * 0.18 * exp(-time * 26.0)
		var envelope := minf(time / 0.012, 1.0) * exp(-time * 16.0) * (1.0 - time / 0.26)
		samples.encode_s16(index * 2, roundi(strike * envelope * 24000.0))
	_default_sound = AudioStreamWAV.new()
	_default_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_default_sound.mix_rate = RATE
	_default_sound.data = samples
	return _default_sound
