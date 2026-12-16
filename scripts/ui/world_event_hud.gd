extends CanvasLayer

const THEME := preload("res://data/ui/sanctuary_home_theme.tres")
const ALTAR_ICON: Texture2D = preload("res://data/mastery/icons/tower_atk.tres")
const CHEST_ICON: Texture2D = preload("res://assets/runtime/ui/roguelike-rpg-pack/common.png")
const ICONS := preload("res://scripts/ui/world_event_icons.gd")
const KEYS := {
	&"cursed_altar": ["P101_ALTAR", "P101_BREAK", "P101_ALTAR_LOOT"],
	&"forgotten_treasure": ["P101_TREASURE", "P101_OPEN", "P101_TREASURE_LOOT"],
	&"treasure_goblin": ["P102_GOBLIN", "P102_STOP_GOBLIN", "P102_GOBLIN_LOOT"],
	&"abyssal_portal": ["P102_PORTAL", "P102_CLOSE_PORTAL", "P102_PORTAL_LOOT"],
}

var director: Node
var panel: PanelContainer
var title: Label
var state_label: Label
var icon: TextureRect
var detail: Label
var progress: ProgressBar
@export var width := 328.0
@export_range(0.0, 0.5, 0.01, "suffix:s") var reveal_duration := 0.18
var _seen_state := -1
var _seen_event: StringName
var _sample_due := 0
var _reveal: Tween


func _ready() -> void:
	name = &"WorldEventHUD"
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	panel.theme = THEME
	panel.theme_type_variation = &"Surface"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var lab_sidebar := 306 if director.combat.journey == null else 0
	panel.offset_left = -16.0 - width - lab_sidebar
	panel.offset_right = -16 - lab_sidebar
	panel.offset_top = 16
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(heading)
	icon = TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(icon)
	var caption := VBoxContainer.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.theme_type_variation = &"Stack"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(caption)
	state_label = Label.new()
	state_label.theme_type_variation = &"AccentText"
	caption.add_child(state_label)
	title = Label.new()
	title.theme_type_variation = &"OfferTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(title)
	body.add_child(HSeparator.new())
	detail = Label.new()
	detail.theme_type_variation = &"Secondary"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(detail)
	progress = ProgressBar.new()
	progress.max_value = 1.0
	progress.step = 0.0
	progress.show_percentage = false
	progress.custom_minimum_size.y = 8
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(progress)
	panel.hide()


func place_at(y: float) -> void:
	panel.position.y = y


func _process(_delta: float) -> void:
	var active: bool = director.state == director.State.ACTIVE
	var journey: CombatJourney = director.combat.journey
	panel.visible = (journey == null or (journey.state != CombatJourney.State.ENDED and not journey.choice_blocked)) \
		and (active or director.notice_remaining > 0.0)
	if not panel.visible:
		return
	var event: StringName = director.event_id
	var state: int = director.state
	var changed := state != _seen_state or event != _seen_event
	var now := Time.get_ticks_msec()
	if not changed and now < _sample_due:
		return
	_seen_state = state
	_seen_event = event
	_sample_due = now + 100
	var keys: Array = KEYS[event]
	title.text = tr(keys[0])
	state_label.text = tr(&"P101_CATEGORY") + "  ·  " + tr(_state_key(state))
	if changed:
		var texture := ICONS.get_icon(event)
		icon.texture = texture if texture != null else (CHEST_ICON if event == director.TREASURE else ALTAR_ICON)
		if _reveal != null:
			_reveal.kill()
		panel.modulate.a = 0.35
		_reveal = create_tween()
		_reveal.tween_property(panel, "modulate:a", 1.0, reveal_duration)
	progress.visible = active
	if active:
		var spec: Dictionary = director.EVENTS[director.event_id]
		var time := maxi(0, ceili(float(director.event_durations[event]) - float(director.elapsed)))
		var objective := tr(keys[1])
		var loot := tr(keys[2])
		var objective_progress: String
		if event == director.PORTAL:
			objective_progress = tr("P102_PORTAL_PROGRESS") % [director.emitted_count, director.portal_count,
				director.portal_kills, director.portal_count]
			progress.value = float(director.portal_kills) / director.portal_count
		elif event == director.TREASURE:
			objective_progress = tr("P101_OPEN_PROGRESS") % [director.opening, spec.required]
			progress.value = director.opening / float(spec.required)
		else:
			var current: float = director.objective_target().health.current
			objective_progress = tr("P101_HP" if event == director.ALTAR else "P102_GOBLIN_HP") % [current, spec.hp]
			progress.value = current / float(spec.hp)
		detail.text = "%s · %ds\n%s\n%s" % [objective, time, objective_progress, loot]
		if event == director.GOBLIN:
			detail.text += "\n" + tr("P102_EXIT_%d" % director.goblin_exit_side())
	elif director.state == director.State.SUCCESS:
		var loot: Vector3i = director.awarded
		detail.text = tr("P101_SUCCESS") % (tr("P101_CONTRACT_TIER") % loot.z if loot.z > 0
			else tr("P101_RESOURCES") % [loot.x, loot.y])
	else:
		detail.text = tr("P102_ESCAPED" if director.escaped else
			("P101_FAILED" if director.state == director.State.FAILED else "P101_CANCELLED"))


func _state_key(value: int) -> StringName:
	if value == director.State.ACTIVE:
		return &"ARENA_EVENT_ACTIVE"
	if value == director.State.SUCCESS:
		return &"ARENA_EVENT_SUCCESS"
	if value == director.State.FAILED:
		return &"ARENA_EVENT_FAILED"
	return &"ARENA_EVENT_ENDED"
