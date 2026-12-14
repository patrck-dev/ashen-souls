class_name SoulChoiceOverlay
extends Node2D

const THEME := preload("res://data/ui/sanctuary_theme.tres")
const CARD_ICONS := preload("res://scripts/ui/battle_card_icons.gd")
const EVENT_ICONS := preload("res://scripts/ui/world_event_icons.gd")
const CARD_KEYS := ["P05_METEOR", "P05_INFERNO", "P05_DIVINE", "P05_RESTORATION", "P05_REPAIRS",
	"P05_KNIGHT", "P05_COMMON", "P05_RARE", "P05_EPIC", "P071_THUNDERSTRIKE", "P071_JUDGMENT",
	"P071_RIFT", "P071_ARROW_RAIN", "P071_SACRED_GROUND", "P071_BATTLE_FURY", "P071_GUARDIAN",
	"P071_RENEWAL"]
const CATEGORY_ICONS: Array[Texture2D] = [
	preload("res://data/mastery/icons/heroes_atk.tres"),
	preload("res://data/mastery/icons/heroes_hp.tres"),
	preload("res://data/mastery/icons/tower_hp.tres"),
	preload("res://assets/runtime/ui/roguelike-rpg-pack/heroes.png"),
	preload("res://assets/runtime/ui/roguelike-rpg-pack/common.png"),
	preload("res://data/mastery/icons/heroes_hp.tres"),
	preload("res://assets/runtime/ui/roguelike-rpg-pack/common.png"),
]

var combat: ArenaCombat
var toggle_pause: Callable
var settings_open: Callable
var _last_locale := ""
var _bar: ProgressBar
var _run_total: Label
var _pending_recruits: Label
var _cards: PanelContainer
var _scrim: ColorRect
var _rows: VBoxContainer
var _aim: Label
var _displayed := 0
var _aim_pointer := Vector2.ZERO
var _shown_total := -1
var _shown_hero_souls := -1
var _shown_pending_recruits := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	var plate := PanelContainer.new()
	plate.theme = THEME
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(plate)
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

	_scrim = ColorRect.new()
	_scrim.color = Color(0.04, 0.04, 0.045, 0.63)
	layer.add_child(_scrim)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.theme = THEME
	layer.add_child(center)
	_cards = PanelContainer.new()
	_cards.custom_minimum_size.x = 560
	center.add_child(_cards)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 10)
	_cards.add_child(_rows)
	_cards.hide()

	_aim = Label.new()
	_aim.text = tr("P05_AIM")
	_aim.theme = THEME
	_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim.add_theme_stylebox_override(&"normal", THEME.get_stylebox(&"panel", &"PanelContainer"))
	layer.add_child(_aim)
	_aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_aim.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aim.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_aim.offset_top = -16
	_aim.offset_bottom = -16
	_aim.hide()


func _process(delta: float) -> void:
	var choices := combat.soul_choices
	_bar.value = move_toward(_bar.value, choices.fill(), delta * 3.0)
	var language := TranslationServer.get_locale()
	var locale_changed := language != _last_locale
	_last_locale = language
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
	if locale_changed or choices.offer_id != _displayed:
		_displayed = choices.offer_id
		_render_offer(choices)
	var show_cards := not choices.offer.is_empty() and choices.aiming == -1
	if show_cards and not _cards.visible and _rows.get_child_count() > 1:
		_cards.show()
		_rows.get_child(1).grab_focus()
	_cards.visible = show_cards
	_scrim.visible = show_cards
	var show_aim := choices.aiming != -1
	if show_aim or _aim.visible:
		queue_redraw()
	_aim.visible = show_aim


func _render_offer(choices: SoulChoices) -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = tr("P05_CHOOSE")
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", 24)
	_rows.add_child(title)
	for card in choices.offer:
		var entry := Button.new()
		var description := description_for(card, choices)
		var adjusted := _effective_details(card, choices)
		if not adjusted.is_empty():
			description += "\n" + tr("P132_EFFECTIVE").format({"details": adjusted})
		entry.text = "%s  ·  %s\n%s" % [
			title_for(card), tr(SoulChoices.CATEGORY_KEYS[SoulChoices.category_of(card)]), description]
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.theme_type_variation = &"PackCard"
		entry.icon = CARD_ICONS.get_icon(card)
		if entry.icon == null:
			entry.icon = CATEGORY_ICONS[SoulChoices.category_of(card)]
		if SoulChoices.EVENT_CARDS.has(card):
			var event_icon := EVENT_ICONS.get_icon(SoulChoices.EVENT_CARDS[card])
			if event_icon != null:
				entry.icon = event_icon
		entry.expand_icon = true
		entry.add_theme_constant_override(&"icon_max_width", 28)
		entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entry.pressed.connect(_select.bind(card, _displayed))
		_rows.add_child(entry)
	if _rows.get_child_count() > 1:
		_cards.show()
		_rows.get_child(1).grab_focus()


func _effective_details(card: int, choices: SoulChoices) -> String:
	var values := PackedStringArray()
	var reach := choices.effective_radius(card)
	if not is_equal_approx(reach, SoulChoices.radius(card)):
		values.append(tr("P132_RADIUS") % reach)
	if SoulChoices.DAMAGE_RULES.has(card):
		var rules: Vector3 = SoulChoices.DAMAGE_RULES[card]
		if not is_equal_approx(choices._damage_factor, 1.0):
			var key := "P132_PULSE_DAMAGE" if rules.z > 0.0 else "P132_DAMAGE"
			values.append(tr(key) % (rules.x * choices._damage_factor))
			if card == SoulChoices.Card.DIVINE_JUDGMENT:
				values.append(tr("P132_BOSS_DAMAGE") % (12.0 * choices._damage_factor))
		var duration := choices._card_duration(rules.z)
		if not is_equal_approx(duration, rules.z):
			values.append(tr("P132_DURATION") % duration)
	return " · ".join(values)


static func title_for(card: int) -> String:
	if SoulChoices.EVENT_CARDS.has(card):
		return TranslationServer.translate(_event_key(card))
	if SoulChoices.PASSIVES.has(card):
		return TranslationServer.translate("P072_" + SoulChoices.Card.keys()[card])
	if SoulChoices.RECRUIT_CLASSES.has(card):
		var key := HeroConfig.name_key(SoulChoices.RECRUIT_CLASSES[card])
		return TranslationServer.translate(&"P071_REINCARNATE") % TranslationServer.translate(key)
	return TranslationServer.translate(CARD_KEYS[card])


static func description_for(card: int, choices: SoulChoices = null) -> String:
	if SoulChoices.EVENT_CARDS.has(card):
		return TranslationServer.translate(_event_key(card) + "_DESC")
	if SoulChoices.PASSIVES.has(card):
		var description := TranslationServer.translate("P072_" + SoulChoices.Card.keys()[card] + "_DESC")
		var count: int = choices.stacks.get(card, 0) if choices != null else 0
		return description.strip_edges() + " · " + TranslationServer.translate(&"P072_STACKS") % [
			count, int(SoulChoices.PASSIVES[card][1])]
	if card == SoulChoices.Card.SACRED_REPAIRS:
		return TranslationServer.translate(&"P05_REPAIRS_DESC") % [
			choices.repairs if choices != null else 0, SoulChoices.REPAIR_CAP]
	if SoulChoices.RECRUIT_CLASSES.has(card):
		return TranslationServer.translate(&"P071_RECRUIT_DESC")
	return TranslationServer.translate(CARD_KEYS[card] + "_DESC")


static func _event_key(card: int) -> String:
	match card:
		SoulChoices.Card.CURSED_ALTAR: return "P101_ALTAR"
		SoulChoices.Card.FORGOTTEN_TREASURE: return "P101_TREASURE"
		SoulChoices.Card.TREASURE_GOBLIN: return "P102_GOBLIN"
		_: return "P102_PORTAL"


func _select(card: int, displayed_offer: int) -> void:
	_aim_pointer = get_viewport().get_mouse_position()
	combat.soul_choices.select(combat, card, displayed_offer)


func _input(event: InputEvent) -> void:
	if settings_open.is_valid() and settings_open.call():
		return
	var choices := combat.soul_choices
	if choices.aiming == -1:
		var can_pause := choices.offer.is_empty() and combat.journey.state in [CombatJourney.State.HORDE,
			CombatJourney.State.BOSS, CombatJourney.State.TRANSITION]
		if can_pause and toggle_pause.is_valid() and event.is_action_pressed(&"ui_cancel"):
			toggle_pause.call()
			get_viewport().set_input_as_handled()
		elif not choices.offer.is_empty() and event is InputEventMouseButton and event.double_click:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_aim_pointer = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		choices.cancel_target()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			choices.cancel_target()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not event.double_click:
			choices.confirm_target(combat, combat.arena.viewport_to_world(event.position))
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var choices := combat.soul_choices
	if choices.aiming == -1:
		return
	var point := combat.arena.viewport_to_world(_aim_pointer)
	var radius := choices.effective_radius(choices.aiming)
	var color := Color("#ffb16e") if choices.valid_target(combat, point) else Color("#ea6a63")
	draw_circle(to_local(point), radius, Color(color, 0.15))
	draw_arc(to_local(point), radius, 0.0, TAU, 72, color, 2.0, true)
