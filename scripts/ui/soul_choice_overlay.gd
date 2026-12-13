class_name SoulChoiceOverlay
extends Node2D

const THEME := preload("res://data/ui/b01_iron.tres")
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
var _bar: ProgressBar
var _run_total: Label
var _pending_recruits: Label
var _cards: PanelContainer
var _rows: VBoxContainer
var _aim: Label
var _displayed := 0
var _shown_total := -1
var _shown_hero_souls := -1
var _shown_pending_recruits := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	var sidebar := VBoxContainer.new()
	sidebar.position = Vector2(16, 100)
	sidebar.custom_minimum_size.x = 195
	sidebar.theme = THEME
	layer.add_child(sidebar)
	var title := Label.new()
	title.text = tr("P05_SOUL_BAR")
	sidebar.add_child(title)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color("#de8655")
	_bar.add_theme_stylebox_override(&"fill", fill_style)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#412e29")
	_bar.add_theme_stylebox_override(&"background", track)
	sidebar.add_child(_bar)
	_run_total = Label.new()
	sidebar.add_child(_run_total)
	_pending_recruits = Label.new()
	_pending_recruits.hide()
	sidebar.add_child(_pending_recruits)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.theme = THEME
	layer.add_child(center)
	_cards = PanelContainer.new()
	_cards.custom_minimum_size.x = 480
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#272125")
	panel.set_content_margin_all(18.0)
	_cards.add_theme_stylebox_override(&"panel", panel)
	center.add_child(_cards)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 10)
	_cards.add_child(_rows)
	_cards.hide()

	_aim = Label.new()
	_aim.text = tr("P05_AIM")
	_aim.position = Vector2(224, 105)
	_aim.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(_aim)
	_aim.hide()


func _process(delta: float) -> void:
	var choices := combat.soul_choices
	_bar.value = move_toward(_bar.value, choices.fill(), delta * 3.0)
	if _shown_total != choices.total_ashes or _shown_hero_souls != choices.total_hero_souls:
		_shown_total = choices.total_ashes
		_shown_hero_souls = choices.total_hero_souls
		_run_total.text = tr("P05_RUN_TOTAL") % _shown_total
		if combat.journey.use_boss_chests:
			_run_total.text += "\n" + tr("P084_RUN_SOULS") % _shown_hero_souls
	var pending_count := choices.pending_recruit_count()
	if _shown_pending_recruits != pending_count:
		_shown_pending_recruits = pending_count
		_pending_recruits.visible = pending_count > 0
		if pending_count > 0:
			_pending_recruits.text = tr("P084_PENDING_RECRUITS") % pending_count
	if choices.offer_id != _displayed:
		_displayed = choices.offer_id
		_render_offer(choices)
	var show_cards := not choices.offer.is_empty() and choices.aiming == -1
	if show_cards and not _cards.visible and _rows.get_child_count() > 1:
		_cards.show()
		_rows.get_child(1).grab_focus()
	_cards.visible = show_cards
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
	_rows.add_child(title)
	for card in choices.offer:
		var entry := Button.new()
		var description := description_for(card, choices)
		entry.text = "%s  ·  %s\n%s" % [
			title_for(card), tr(SoulChoices.CATEGORY_KEYS[SoulChoices.category_of(card)]), description]
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	combat.soul_choices.select(combat, card, displayed_offer)


func _input(event: InputEvent) -> void:
	var choices := combat.soul_choices
	if choices.aiming == -1:
		if not choices.offer.is_empty() and event is InputEventMouseButton and event.double_click:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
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
	var point := get_global_mouse_position()
	var radius := choices.effective_radius(choices.aiming)
	var color := Color("#ffb16e") if choices.valid_target(combat, point) else Color("#ea6a63")
	draw_circle(to_local(point), radius, Color(color, 0.15))
	draw_arc(to_local(point), radius, 0.0, TAU, 72, color, 2.0, true)
