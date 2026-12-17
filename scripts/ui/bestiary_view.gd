extends "res://scripts/ui/cinematic_collection.gd"

const Book := SoulContractProfile.Bestiary
const Silhouette := preload("res://scripts/ui/hero_silhouette.gd")
const BASE_BOSS := preload("res://data/enemies/boss.tres")
const MASTERED := preload("res://assets/runtime/ui/cinematic/bestiary-emblem-01.png")
const DemonLord := preload("res://scripts/combat/demon_lord_spec.gd")

@export var platform_anchor := Vector2(0.5, 0.752)
@export var common_sprite_height := 165.0
@export var boss_sprite_height := 232.0
@export var final_sprite_height := 340.0

var book: Book
var prior_book: Dictionary
var _bosses := false
var filter_index := 0
var selected_id: StringName
var _category_buttons: Array[Button] = []
var _totals: Dictionary
var _unlocked: Array
var _filter := OptionButton.new()
var _entries: Array[EnemySpecies] = []
var _tiles: Array[Tile] = []
var _portraits: Dictionary[StringName, Texture2D] = {}
var _stage_sprite := TextureRect.new()
var _stage_visual_scale: float = 1.0


func _ready() -> void:
	super()
	var snapshot := book.snapshot()
	_totals = snapshot.totals
	_unlocked = snapshot.unlocked
	%Heading.text = &"P12_BESTIARY"
	var tabs := HBoxContainer.new()
	tabs.theme_type_variation = &"Nav"
	tools.add_child(tabs)
	for index in 2:
		var button := Button.new()
		button.text = &"P12_MONSTERS" if index == 0 else &"P12_BOSSES"
		button.theme_type_variation = &"NavButton"
		button.toggle_mode = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 35
		button.pressed.connect(_category.bind(index == 1))
		tabs.add_child(button)
		_category_buttons.append(button)
	_filter.theme_type_variation = &"CinematicSelect"
	tools.add_child(_filter)
	_filter.item_selected.connect(func(index: int) -> void:
		filter_index = index
		%GridScroll.scroll_vertical = 0
		_refresh()
	)
	_stage_sprite.mouse_filter = MOUSE_FILTER_IGNORE
	_stage_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	%Stage.add_child(_stage_sprite)
	%Stage.resized.connect(_place_sprite)
	_category(_bosses)


func _category(bosses: bool) -> void:
	if _bosses != bosses:
		filter_index = 0
		selected_id = &""
	_bosses = bosses
	_category_buttons[0].set_pressed_no_signal(not bosses)
	_category_buttons[1].set_pressed_no_signal(bosses)
	_filter.clear()
	_filter.accessibility_name = tr(&"CINEMATIC_BOSS_FILTER" if bosses else &"CINEMATIC_MONSTER_FILTER")
	_filter.add_item(tr("P094_ALL"))
	for value in range(1, (5 if bosses else 11)):
		_filter.add_item(_rank_caption(value) if bosses else tr("P12_LEVEL").format({"level": value}))
	_filter.select(filter_index)
	%GridScroll.scroll_vertical = 0
	_refresh()


func refresh_locale() -> void:
	_category(_bosses)


func refresh_book(current: Book) -> void:
	var snapshot := current.snapshot()
	book = current
	if _totals == snapshot.totals and _unlocked == snapshot.unlocked:
		return
	_totals = snapshot.totals
	_unlocked = snapshot.unlocked
	_refresh()


func _refresh() -> void:
	for tile in _tiles:
		grid.remove_child(tile)
		tile.queue_free()
	_entries.clear()
	_tiles.clear()
	var source := Book.CATALOG.planned_bosses if _bosses else Book.CATALOG.lightweight_pool
	var discovered := 0
	for species in source:
		var id := String(species.id)
		var known := _totals.has(id)
		discovered += int(known)
		var group := _rank(species) if _bosses else species.catalog_level
		if filter_index > 0 and filter_index != group:
			continue
		var tile := _tile(grid, _show.bind(_entries.size()))
		var caption := _name_for(species) if known else tr("P12_UNKNOWN")
		if id in _unlocked:
			caption += " · " + tr(&"P12_MASTERED")
		var novelty := _novelty(id)
		if not novelty.is_empty():
			caption += " · " + novelty
		tile.present(_display_texture(species, known), caption, MASTERED if id in _unlocked else null,
			NEW if not novelty.is_empty() else null)
		_entries.append(species)
		_tiles.append(tile)
	%Summary.text = tr("P113_COUNT").format({"count": discovered, "total": source.size()})
	if not _bosses:
		%Summary.text += " · " + tr("P12_MASTERED_COUNT").format({"count": _unlocked.size()})
	var index := maxi(0, _entries.find_custom(func(item: EnemySpecies) -> bool: return item.id == selected_id))
	_show(index)
	_ensure_selection_visible.call_deferred()


func _ensure_selection_visible() -> void:
	for tile in _tiles:
		if tile.button_pressed:
			%GridScroll.ensure_control_visible(tile)
			return


func _show(index: int) -> void:
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	%DetailScroll.scroll_vertical = 0
	for tile_index in _tiles.size():
		_tiles[tile_index].set_pressed_no_signal(tile_index == index)
	if index >= _entries.size():
		_stage_sprite.hide()
		_label(detail, tr(&"CINEMATIC_FILTER_EMPTY"))
		return
	var species := _entries[index]
	selected_id = species.id
	var id := String(species.id)
	var known := _totals.has(id)
	_stage_visual_scale = 1.0 if _bosses else species.visual_scale
	_stage_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if not is_equal_approx(_stage_visual_scale, 1.0) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_stage_sprite.texture = _display_texture(species, known)
	_stage_sprite.visible = _stage_sprite.texture != null
	_place_sprite()
	_label(detail, _name_for(species) if known else tr("P12_UNKNOWN"), &"SectionTitle")
	if not known:
		_label(detail, tr(&"CINEMATIC_BESTIARY_DISCOVER"))
		return
	var novelty := _novelty(id)
	if not novelty.is_empty():
		_label(detail, novelty, &"AccentText")
	var classification := _rank_caption(_rank(species)) if _bosses else tr("P12_LEVEL").format({"level": species.catalog_level})
	_label(detail, classification, &"AccentText")
	var count: int = _totals[id]
	_label(detail, tr("P12_KILLS").format({"count": count}), &"Value")
	detail.add_child(HSeparator.new())
	if _bosses:
		var spec := DemonLord.make(BASE_BOSS) if species.id == DemonLord.ID else _boss_spec(species)
		_stats(spec.config.stats)
		var abilities := tr(&"P142_ABYSSAL_METEOR") + " · " + tr(&"P142_ABYSSAL_BURST") if species.id == DemonLord.ID \
			else tr("CINEMATIC_BOSS_SKILLS_" + id.to_upper())
		detail.add_child(HSeparator.new())
		_label(detail, tr("P12_SKILLS") % abilities)
		return
	_stats(species.catalog_stats)
	_mastery(id, count)


func _mastery(id: String, count: int) -> void:
	detail.add_child(HSeparator.new())
	_label(detail, tr(&"CINEMATIC_BESTIARY_MASTERY"), &"OfferTitle")
	var goal := Book.milestone(id)
	var completed := id in _unlocked
	var progress := ProgressBar.new()
	progress.max_value = goal
	progress.value = goal if completed else mini(count, goal)
	progress.show_percentage = false
	progress.custom_minimum_size.y = 9
	progress.accessibility_name = tr(&"CINEMATIC_BESTIARY_MASTERY")
	detail.add_child(progress)
	_label(detail, "%d / %d" % [count, goal], &"Value")
	var family: StringName = Book.REWARDS[id]
	_label(detail, tr("P12_" + family.to_upper()), &"AccentText")
	if completed:
		var status := HBoxContainer.new()
		detail.add_child(status)
		var seal := TextureRect.new()
		seal.texture = MASTERED
		seal.custom_minimum_size = Vector2(26, 26)
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.mouse_filter = MOUSE_FILTER_IGNORE
		status.add_child(seal)
		_label(status, tr(&"P12_MASTERED")).size_flags_horizontal = SIZE_EXPAND_FILL
	else:
		_label(detail, tr(&"P12_IN_PROGRESS"))


func _stats(stats: EnemyStats) -> void:
	_label(detail, tr("P12_RANGED" if stats.attack_type == EnemyStats.AttackType.RANGED else "P12_MELEE"), &"OfferTitle")
	var values := GridContainer.new()
	values.columns = 2
	detail.add_child(values)
	var rows := [
		["HP", stats.max_hp], ["ATK", stats.attack_damage],
		[tr(&"P094_INTERVAL"), stats.attack_interval],
		[tr(&"P094_REACH"), stats.effective_attack_reach()],
		[tr(&"P094_MOVE"), stats.move_speed],
	]
	for row: Array in rows:
		_label(values, row[0]).size_flags_horizontal = SIZE_EXPAND_FILL
		var value := _label(values, String.num(row[1], 2), &"Value")
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _novelty(id: String) -> String:
	if prior_book.is_empty() or not _totals.has(id):
		return ""
	if not prior_book.totals.has(id):
		return tr(&"CINEMATIC_NEW_DISCOVERY")
	if id in _unlocked and id not in prior_book.unlocked:
		return tr(&"CINEMATIC_NEW_MASTERY")
	return ""


func _rank_caption(rank: int) -> String:
	return "☠".repeat(rank) if rank < 4 else tr(&"P12_FINAL")


func _rank(species: EnemySpecies) -> int:
	var index := Book.CATALOG.planned_bosses.find(species)
	return 1 if index < 3 else (2 if index < 6 else (3 if index < 8 else 4))


func _boss_spec(species: EnemySpecies) -> LesserBossSpec:
	if species.id in LesserBossSpec.IDS:
		return LesserBossSpec.make(LesserBossSpec.IDS.find(species.id), BASE_BOSS)
	if species.id in GreaterBossSpec.IDS:
		return GreaterBossSpec.make(GreaterBossSpec.IDS.find(species.id), BASE_BOSS)
	return SupremeBossSpec.make(SupremeBossSpec.IDS.find(species.id), BASE_BOSS)


func _display_texture(species: EnemySpecies, known: bool) -> Texture2D:
	var art := _portrait(species)
	return art if known or art == null else Silhouette.shade(art)


func _portrait(species: EnemySpecies) -> Texture2D:
	if _portraits.has(species.id):
		return _portraits[species.id]
	var texture := species.legacy_sheet
	if species.id == DemonLord.ID:
		texture = DemonLord.IDLE[0]
	elif species.kind == EnemySpecies.Kind.BOSS:
		texture = _boss_spec(species).config.texture
	if texture == null:
		return null
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = Rect2(Vector2.ZERO, texture.get_size() if species.id == DemonLord.ID else texture.get_size() / 2.0)
	frame.filter_clip = true
	var image := frame.get_image()
	if image != null and not image.is_empty():
		var used := image.get_used_rect()
		if used.has_area():
			frame.region = used
	_portraits[species.id] = frame
	return frame


func _place_sprite() -> void:
	if _stage_sprite.texture == null:
		return
	var stage := %Stage as Control
	var texture_size := _stage_sprite.texture.get_size()
	var desired_height := final_sprite_height if selected_id == DemonLord.ID else (
		boss_sprite_height if _bosses else common_sprite_height * _stage_visual_scale)
	var fit := minf(minf(desired_height, stage.size.y * 0.72) / texture_size.y,
		stage.size.x * 0.87 / texture_size.x)
	_stage_sprite.size = texture_size * fit
	var ground := size * platform_anchor
	if background_art != null:
		var art_size := background_art.get_size()
		var cover := maxf(size.x / art_size.x, size.y / art_size.y)
		ground = size * 0.5 + (platform_anchor - Vector2.ONE * 0.5) * art_size * cover
	ground -= stage.global_position - global_position
	ground.x = clampf(ground.x, _stage_sprite.size.x * 0.5, stage.size.x - _stage_sprite.size.x * 0.5)
	ground.y = clampf(ground.y, _stage_sprite.size.y, stage.size.y - 8.0)
	_stage_sprite.position = ground - Vector2(_stage_sprite.size.x * 0.5, _stage_sprite.size.y)


func _name_for(species: EnemySpecies) -> String:
	var key := "P12_NAME_" + species.id.to_upper()
	var localized := tr(key)
	if localized != key:
		return localized
	if _bosses and _rank(species) < 4:
		return tr("P08%d_%s" % [_rank(species), species.id.to_upper()])
	return species.id.capitalize()
