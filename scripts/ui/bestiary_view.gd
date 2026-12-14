extends Control

signal closed

const Book := SoulContractProfile.Bestiary
const Silhouette := preload("res://scripts/ui/hero_silhouette.gd")
const BASE_BOSS := preload("res://data/enemies/boss.tres")
const DEMON := preload("res://assets/runtime/bosses/demon-lord/demonlord_idle_01.png")
const SKILLS := [
	"Crimson Cleave", "Ravenous Charge", "Profane Roots", "Abyssal Sting · Venom Pool",
	"Funeral Bell · Final Toll", "Soul Chains · Prison of the Damned",
	"Fallen Judgment · Sacred Rupture · Broken Halo", "Profane Flames · Inquisition · Forbidden Ritual",
]
var book: Book
var _bosses := false
var filter_index := 0
var selected_id: StringName
var _category_buttons: Array[Button] = []
var _totals: Dictionary
var _unlocked: Array
var _list := ItemList.new()
var _filter := OptionButton.new()
var _summary := Label.new()
var _detail := VBoxContainer.new()
var _entries: Array[EnemySpecies] = []
var _portraits: Dictionary[StringName, Texture2D] = {}


func _ready() -> void:
	var snapshot := book.snapshot()
	_totals = snapshot.totals
	_unlocked = snapshot.unlocked
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = get_theme_color(&"background_color", &"Label")
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 24)
	body.add_theme_constant_override("separation", 12)
	add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	body.add_child(header)
	var back := _button(header, tr("P04_BACK"), closed.emit)
	var title := _label(header, tr("P12_BESTIARY"), 29)
	title.theme_type_variation = &"Heading"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_summary)
	var controls := HBoxContainer.new()
	body.add_child(controls)
	_category_buttons.assign([_button(controls, tr("P12_MONSTERS"), _category.bind(false)),
		_button(controls, tr("P12_BOSSES"), _category.bind(true))])
	for button in _category_buttons:
		button.theme_type_variation = &"ChoiceButton"
		button.toggle_mode = true
	controls.add_child(_filter)
	_filter.item_selected.connect(func(index: int) -> void:
		filter_index = index
		_refresh()
	)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(split)
	_list.custom_minimum_size.x = 300
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(42, 42)
	_list.item_selected.connect(_show)
	split.add_child(_list)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 400
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_detail)
	_category(_bosses)
	back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _category(bosses: bool) -> void:
	if _bosses != bosses:
		filter_index = 0
		selected_id = &""
	_bosses = bosses
	_category_buttons[0].set_pressed_no_signal(not bosses)
	_category_buttons[1].set_pressed_no_signal(bosses)
	_filter.clear()
	_filter.add_item(tr("P094_ALL"))
	for value in range(1, (5 if bosses else 11)):
		if bosses:
			_filter.add_item("☠".repeat(value) if value < 4 else tr("P12_FINAL"))
		else:
			_filter.add_item(tr("P12_LEVEL").format({"level": value}))
	_filter.select(filter_index)
	_refresh()


func _refresh() -> void:
	_entries.clear()
	_list.clear()
	var source := Book.CATALOG.planned_bosses if _bosses else Book.CATALOG.lightweight_pool
	var discovered := 0
	for species in source:
		var known := _totals.has(String(species.id))
		discovered += int(known)
		var group := _rank(species) if _bosses else species.catalog_level
		if _filter.selected > 0 and _filter.selected != group:
			continue
		_entries.append(species)
		var portrait := _portrait(species)
		if not known:
			portrait = Silhouette.shade(portrait) if portrait != null else null
		_list.add_item(_name_for(species) if known else tr("P12_UNKNOWN"), portrait)
	_summary.text = tr("P113_COUNT").format({"count": discovered, "total": source.size()})
	if not _bosses:
		_summary.text += " · " + tr("P12_MASTERED_COUNT").format({"count": _unlocked.size()})
	var index := maxi(0, _entries.find_custom(func(item: EnemySpecies) -> bool: return item.id == selected_id))
	if not _entries.is_empty():
		_list.select(index)
		_list.ensure_current_is_visible()
	_show(index)


func _show(index: int) -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	if index >= _entries.size():
		return
	var species := _entries[index]
	selected_id = species.id
	var id := String(species.id)
	var known := _totals.has(id)
	var texture := _portrait(species)
	var sprite := TextureRect.new()
	sprite.texture = texture if known or texture == null else Silhouette.shade(texture)
	sprite.custom_minimum_size.y = 144
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail.add_child(sprite)
	_label(_detail, _name_for(species) if known else tr("P12_UNKNOWN"), 26)
	if not known:
		return
	var count: int = _totals[id]
	_label(_detail, tr("P12_KILLS").format({"count": count}))
	if _bosses:
		var rank := _rank(species)
		_label(_detail, "☠".repeat(rank) if rank < 4 else tr("P12_FINAL"))
		var boss_index := Book.CATALOG.planned_bosses.find(species)
		if boss_index < SKILLS.size():
			_label(_detail, tr("P12_SKILLS") % SKILLS[boss_index])
			_stats(_boss_spec(species).config.stats, false)
		return
	_label(_detail, tr("P12_LEVEL").format({"level": species.catalog_level}))
	_stats(species.catalog_stats, species.catalog_stats.attack_type == EnemyStats.AttackType.RANGED)
	var goal := Book.milestone(id)
	var progress := ProgressBar.new()
	progress.max_value = goal
	progress.value = goal if id in _unlocked else count
	progress.show_percentage = false
	progress.custom_minimum_size.y = 8
	_detail.add_child(progress)
	_label(_detail, "%d / %d" % [count, goal])
	var family: StringName = Book.REWARDS[id]
	var reward := _label(_detail, tr("P12_" + family.to_upper()))
	reward.add_theme_color_override("font_color", get_theme_color(&"accent_color", &"Label"))
	_label(_detail, tr("P12_MASTERED" if id in _unlocked else "P12_IN_PROGRESS"))


func _stats(stats: EnemyStats, ranged: bool) -> void:
	_label(_detail, tr("P12_RANGED" if ranged else "P12_MELEE"))
	_label(_detail, tr("P12_STATS") % [stats.max_hp, stats.attack_damage, stats.attack_interval,
		stats.effective_attack_reach(), stats.move_speed])


func _rank(species: EnemySpecies) -> int:
	var index := Book.CATALOG.planned_bosses.find(species)
	return 1 if index < 3 else (2 if index < 6 else (3 if index < 8 else 4))


func _boss_spec(species: EnemySpecies) -> LesserBossSpec:
	if species.id in LesserBossSpec.IDS:
		return LesserBossSpec.make(LesserBossSpec.IDS.find(species.id), BASE_BOSS)
	if species.id in GreaterBossSpec.IDS:
		return GreaterBossSpec.make(GreaterBossSpec.IDS.find(species.id), BASE_BOSS)
	return SupremeBossSpec.make(SupremeBossSpec.IDS.find(species.id), BASE_BOSS)


func _portrait(species: EnemySpecies) -> Texture2D:
	if _portraits.has(species.id):
		return _portraits[species.id]
	if species.id == &"demon_lord":
		return DEMON
	var texture := species.legacy_sheet
	if species.kind == EnemySpecies.Kind.BOSS:
		texture = _boss_spec(species).config.texture
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = Rect2(Vector2.ZERO, texture.get_size() / 2.0)
	_portraits[species.id] = frame
	return frame


func _name_for(species: EnemySpecies) -> String:
	var key := "P12_NAME_" + species.id.to_upper()
	var localized := tr(key)
	if localized != key:
		return localized
	if _bosses and _rank(species) < 4:
		return tr("P08%d_%s" % [_rank(species), species.id.to_upper()])
	return species.id.capitalize()


func _button(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Container, caption: String, font_size := 19) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
