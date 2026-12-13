extends Control

const CARD: PackedScene = preload("res://scenes/pack_card.tscn")
const OVERLAY := preload("res://scenes/ui/run_overlay.tscn")
const PIXEL_CURSOR := preload("res://scripts/ui/pixel_cursor.gd")
const SHOP_VIEW := preload("res://scripts/ui/iron_shop.gd")
const PAUSE_VIEW := preload("res://scripts/ui/run_pause.gd")
const SETTINGS_VIEW := preload("res://scripts/ui/settings_screen.gd")

@export var anticipation: float = 0.10
@export var opening: float = 0.25
@export var reveal: float = 0.15
@export var presentation: float = 0.30

@onready var session: GameSession = $"../.."
@onready var menu: SHOP_VIEW = $"../Menu"
@onready var pause_menu: PAUSE_VIEW = $"../Pause"
@onready var settings: SETTINGS_VIEW = $"../Settings"

var overlay: Control
var packs: HFlowContainer
var fight: Button
var _last_phase: int = -1
var _queue_active := false
var _hero_visible := false


func _ready() -> void:
	PIXEL_CURSOR.apply()
	overlay = OVERLAY.instantiate()
	add_child(overlay)
	var recruitment: CenterContainer = overlay.get_node("Recruitment")
	resized.connect(_fit_recruitment)
	recruitment.minimum_size_changed.connect(_fit_recruitment)
	packs = overlay.get_node("%Flow")
	fight = overlay.get_node("%Fight")
	menu.bind_session(session)
	menu.begin.pressed.connect(session.start_preparation)
	menu.settings_requested.connect(_open_menu_settings)
	pause_menu.settings_requested.connect(_open_pause_settings)
	settings.closed.connect(_return_from_settings)
	fight.pressed.connect(_fight)
	overlay.get_node("%OpenAll").pressed.connect(_open_all)
	overlay.get_node("%Return").pressed.connect(_return)
	overlay.get_node("%Back").pressed.connect(session.return_to_menu)
	session.changed.connect(_render)
	var manager: AshenSettings = $"/root/SettingsManager"
	manager.locale_changed.connect(_render)
	_render()


func _open_menu_settings() -> void:
	menu.hide()
	settings.open(false)


func _open_pause_settings() -> void:
	pause_menu.set_settings_open(true)
	settings.open(true)


func _return_from_settings() -> void:
	if session.phase == GameSession.Phase.MENU:
		menu.show()
		menu.focus_options()
	elif pause_menu.visible:
		pause_menu.set_settings_open(false)


func _fit_recruitment() -> void:
	var recruitment: CenterContainer = overlay.get_node("Recruitment")
	var available := size.y * (recruitment.anchor_bottom - recruitment.anchor_top)
	recruitment.offset_top = minf(0.0, available - recruitment.get_combined_minimum_size().y)


func _exit_tree() -> void:
	PIXEL_CURSOR.restore()


func _return() -> void:
	if not _queue_active:
		session.return_to_menu()


func _fight() -> void:
	if not _queue_active:
		session.launch_combat()


func _on_pack_pressed(index: int) -> void:
	if _queue_active:
		return
	if await _animate_pack(index):
		_focus_recruitment()


func _open_all() -> void:
	if _queue_active or session.opening_index != -1:
		return
	_queue_active = true
	_render_preparation()
	for index in session.prepared_pack_count():
		if session.revealed_pack(index) == null and not await _animate_pack(index):
			break
	_queue_active = false
	_render_preparation()
	_focus_recruitment()


func _animate_pack(index: int) -> bool:
	_hero_visible = false
	if not session.open_pack(index, true):
		return false
	var card: RunPackCard = packs.get_child(index)
	var rest := card.portrait.position
	var tween := create_tween()
	tween.tween_property(card.portrait, "position", rest + Vector2(0, 4), maxf(0.001, anticipation))
	tween.tween_property(card.portrait, "position", rest - Vector2(0, 7), maxf(0.001, opening))
	await tween.finished
	_hero_visible = true
	_render_preparation()
	tween = create_tween()
	tween.tween_property(card.portrait, "position", rest, maxf(0.001, reveal))
	tween.tween_interval(maxf(0.001, presentation))
	await tween.finished
	session.finish_opening(index)
	return true


func _focus_recruitment() -> void:
	for card: RunPackCard in packs.get_children():
		if not card.disabled:
			card.grab_focus()
			return
	if not fight.disabled:
		fight.grab_focus()


func _render() -> void:
	var phase := session.phase
	var entering := phase != _last_phase
	visible = phase == GameSession.Phase.PREPARATION or phase == GameSession.Phase.RESULTS
	overlay.visible = visible
	menu.visible = phase == GameSession.Phase.MENU and not settings.visible
	overlay.get_node("Recruitment").visible = phase == GameSession.Phase.PREPARATION
	overlay.get_node("Results").visible = phase == GameSession.Phase.RESULTS
	match phase:
		GameSession.Phase.MENU:
			if entering and _last_phase != GameSession.Phase.PREPARATION:
				menu._show_mastery()
			menu.render()
			if entering:
				menu.focus_action()
		GameSession.Phase.PREPARATION:
			_render_preparation()
			if entering:
				_focus_recruitment()
		GameSession.Phase.RESULTS:
			_render_result(session.result)
			if entering:
				overlay.get_node("%Back").grab_focus()
	_last_phase = phase


func _render_preparation() -> void:
	var count := session.prepared_pack_count()
	var animating := session.opening_index != -1
	var busy := animating or _queue_active
	var shown := session.opened_count - int(animating and not _hero_visible)
	var notice: Label = overlay.get_node("%Notice")
	notice.text = session.save_notice
	notice.visible = not notice.text.is_empty()
	overlay.get_node("%Count").text = tr("UI_PACKS_OPENED").format({"opened": shown, "total": count})
	overlay.get_node("%OpenAll").disabled = busy or shown == count
	overlay.get_node("%Return").disabled = busy
	fight.disabled = busy or shown != count
	var scroll: ScrollContainer = overlay.get_node("%Scroll")
	scroll.custom_minimum_size.x = maxf(415.0, mini(count, 5) * 130.0)
	while packs.get_child_count() > count:
		var surplus := packs.get_child(-1)
		packs.remove_child(surplus)
		surplus.queue_free()
	for index in range(packs.get_child_count(), count):
		var card: RunPackCard = CARD.instantiate()
		card.pressed.connect(_on_pack_pressed.bind(index))
		packs.add_child(card)
	var reservations := session.shop.reservations()
	for index in count:
		var card: RunPackCard = packs.get_child(index)
		var setup := session.revealed_pack(index)
		if session.opening_index == index and not _hero_visible:
			setup = null
		var preview := session.mastery.effective_hero(setup) if setup != null else null
		card.show_pack(reservations[index], setup, int(preview.max_hp) if preview else 0,
			roundi(preview.attack_damage) if preview else 0)
		if session.opening_index == index and not _hero_visible:
			card.rank.text = "UI_PACK_OPENING"
		card.disabled = card.disabled or busy


func _render_result(snapshot: RunResult) -> void:
	var victory := snapshot.outcome == RunProgress.Outcome.VICTORY
	var headline: Label = overlay.get_node("%Headline")
	headline.text = "RESULT_VICTORY" if victory else "RESULT_DEFEAT"
	headline.modulate = Color("#ead0a0") if victory else Color("#e99587")
	overlay.get_node("%Summary").text = tr("RESULT_SUMMARY").format({
		"level": snapshot.level, "points": snapshot.mastery_awarded,
		"record": tr("RESULT_NEW_RECORD") if snapshot.new_record else "",
	})
	if session.has_pending_terminal_save():
		overlay.get_node("%Summary").text = session.save_notice
	var names := PackedStringArray()
	for key in snapshot.discoveries:
		var pair := key.split("/")
		names.append("%s (%s)" % [tr(HeroConfig.name_key(pair[0])), HeroLoadout.RARITY_NAMES[int(pair[1])]])
	overlay.get_node("%Discoveries").text = tr("RESULT_DISCOVERIES").format({"heroes": ", ".join(names)}) \
		if not names.is_empty() else tr("RESULT_NO_DISCOVERIES")
	var seconds := int(snapshot.elapsed_seconds)
	overlay.get_node("%Stats").text = tr("RESULT_STATS").format({
		"time": "%02d:%02d" % [floori(seconds / 60.0), seconds % 60],
		"enemies": snapshot.enemy_kills, "crystals": snapshot.crystals,
		"survivors": snapshot.hero_survivors, "losses": snapshot.hero_deaths, "tower_hp": snapshot.tower_hp,
		"boss": tr("RESULT_BOSS_DEFEATED") if snapshot.boss_defeated else tr("RESULT_BOSS_UNDEFEATED"),
		"balance": session.mastery_crystals,
	})
