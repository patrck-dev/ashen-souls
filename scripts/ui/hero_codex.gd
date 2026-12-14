class_name HeroCodex
extends PanelContainer

signal mastery_requested(id: StringName)

const TIER_NAMES := ["I", "II", "III"]
const MARKERS := ["C", "R", "E"]

var _session: GameSession
var _selected: HeroConfig
var _rarity: int
var _slots: Dictionary[StringName, InventorySlot] = {}
var _progress := Label.new()
var _detail := VBoxContainer.new()
var _hero_name := Label.new()
var _variants := HBoxContainer.new()
var _stats := Label.new()
var _abilities := Label.new()
var _origin := Label.new()
var _shortcut := Button.new()
var _hint := Label.new()


func bind_session(session: GameSession) -> void:
	_session = session
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Ashen Codex"
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", 20)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	_progress.theme_type_variation = &"Muted"
	header.add_child(_progress)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override(&"separation", 12)
	pages.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(pages)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 0.58
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	pages.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override(&"separation", 5)
	scroll.add_child(content)
	for tier in 3:
		var label := Label.new()
		label.text = "Tier %s" % TIER_NAMES[tier]
		label.theme_type_variation = &"Caption"
		content.add_child(label)
		var row := HFlowContainer.new()
		content.add_child(row)
		for hero in session.pack_pool.classes:
			if hero.tier != tier + 1:
				continue
			var slot := InventorySlot.new()
			slot.toggle_mode = true
			row.add_child(slot)
			slot.portrait.texture = hero.texture
			slot.pressed.connect(_select.bind(hero))
			_slots[hero.id] = slot
	var inset := PanelContainer.new()
	inset.theme_type_variation = &"InsetPanel"
	inset.size_flags_horizontal = SIZE_EXPAND_FILL
	inset.size_flags_stretch_ratio = 0.42
	pages.add_child(inset)
	var dossier := ScrollContainer.new()
	dossier.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dossier.follow_focus = true
	inset.add_child(dossier)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_constant_override(&"separation", 9)
	dossier.add_child(panel)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.text = "Recrute heróis para consultar suas fichas."
	_hint.theme_type_variation = &"Muted"
	panel.add_child(_hint)
	panel.add_child(_detail)
	_hero_name.theme_type_variation = &"Heading"
	_detail.add_child(_hero_name)
	_detail.add_child(_variants)
	_shortcut.text = "Ver maestrias"
	_shortcut.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_shortcut.pressed.connect(func() -> void: mastery_requested.emit(_selected.id))
	_detail.add_child(_shortcut)
	for label in [_stats, _abilities, _origin]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(label)
	for rarity in 3:
		var choice := Button.new()
		choice.text = HeroLoadout.RARITY_NAMES[rarity]
		choice.toggle_mode = true
		choice.pressed.connect(_select_rarity.bind(rarity))
		_variants.add_child(choice)


func render() -> void:
	var classes := 0
	for id in _slots:
		var slot := _slots[id]
		var known := _known_rarity(id) != -1
		classes += int(known)
		slot.disabled = not known
		slot.set_pressed_no_signal(known and _selected != null and _selected.id == id)
		slot.portrait.modulate = Color.WHITE if known else Color(0, 0, 0)
		var label := tr(HeroConfig.name_key(id)) if known else "???"
		slot.heading.text = label + (" +" if _session.collection.has_news(id) else "")
		var markers := PackedStringArray()
		var status := PackedStringArray()
		for rarity in 3:
			var found := _session.collection.count_for(id, rarity) > 0
			markers.append(MARKERS[rarity] if found else "–")
			status.append("%s %s" % [HeroLoadout.RARITY_NAMES[rarity], "descoberta" if found else "oculta"])
		slot.caption.text = "  ".join(markers)
		slot.caption.modulate = Color("#d5c3a0") if known else Color("#9b958c")
		slot.tooltip_text = "\n".join(status) if known else "Classe ainda desconhecida"
	_progress.text = "%d/%d classes · %d/%d variantes" % [
		classes, _slots.size(), _session.collection.counts.size(), _slots.size() * 3]
	if _selected and _known_rarity(_selected.id) == -1:
		_selected = null
	_detail.visible = _selected != null
	_hint.visible = _selected == null
	_hint.text = "Selecione um herói descoberto." if classes > 0 else "Recrute heróis para consultar suas fichas."
	if _selected:
		_render_detail()


func _select(hero: HeroConfig) -> void:
	var rarity := _known_rarity(hero.id)
	if rarity == -1:
		return
	if _selected != hero:
		_selected = hero
		_rarity = rarity
	_session.consult_hero(hero.id)


func _known_rarity(id: StringName) -> int:
	for rarity in 3:
		if _session.collection.count_for(id, rarity) > 0:
			return rarity
	return -1


func _select_rarity(rarity: int) -> void:
	if _session.collection.count_for(_selected.id, rarity) == 0:
		return
	_rarity = rarity
	_render_detail()


func _render_detail() -> void:
	var base := HeroLoadout.new()
	base.hero_class = _selected
	base.rarity = _rarity as HeroLoadout.Rarity
	var setup := _session.mastery.effective_hero(base)
	var id := _selected.id
	var profile := setup.resolved_profile()
	if profile == null or profile.basic == null or profile.skill == null:
		_stats.text = "COMBAT_INVALID_ATTRIBUTES"
		_abilities.text = ""
		return
	var base_basic := HeroSkill.basic_for_class(id)
	var base_skill := HeroSkill.for_class(id)
	var basic := profile.basic
	var skill := profile.skill
	_hero_name.text = "%s · %s" % [tr(HeroConfig.name_key(id)), setup.rank_label()]
	var total := 0
	for rarity in 3:
		var count := _session.collection.count_for(id, rarity)
		total += count
		var tab: Button = _variants.get_child(rarity)
		tab.disabled = count == 0
		tab.set_pressed_no_signal(_rarity == rarity)
		tab.add_theme_color_override(&"font_color", HeroLoadout.RARITY_COLORS[rarity])
	var effective_stats := _attribute_line(setup, basic)
	var base_stats := _attribute_line(base, base_basic)
	_stats.text = "%s  •  base da variante" % base_stats if effective_stats == base_stats else (
		"%s  •  com maestrias\n%s  •  base da variante" % [effective_stats, base_stats])
	var cooldown := profile.skill_cooldown
	var cooldown_text := "%.2f s" % cooldown
	if not is_equal_approx(cooldown, base_skill.cooldown):
		cooldown_text += " (base %.2f s)" % base_skill.cooldown
	var basic_detail := ("\n" + basic.description) if not basic.description.is_empty() else ""
	_abilities.text = "Básico · %s%s\nEspecial · %s · %s\n%s" % [
		basic.display_title(), basic_detail, skill.display_title(), cooldown_text, skill.display_description()]
	var sources := PackedStringArray()
	for pack in ShopStock.PACK_DEFINITIONS:
		if pack.allows(id, _rarity):
			sources.append(pack.display_name)
	_origin.text = "Origem · %s\nRecrutamentos · %d nesta variante · %d na classe" % [
		", ".join(sources), _session.collection.count_for(id, _rarity), total]


func _attribute_line(setup: HeroLoadout, basic: HeroSkill) -> String:
	return "%.0f HP  |  %.1f ATK  |  %.2f ATK/s  |  %.0f MOVE SPD  |  %.0f alcance" % [
		setup.max_hp, setup.attack_damage, 1.0 / setup.attack_interval,
		setup.move_speed, basic.attack_reach(setup)]
