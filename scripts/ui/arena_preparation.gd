class_name ArenaPreparation
extends PanelContainer

signal confirmed
signal returned

const RELICS := preload("res://scripts/session/relic_catalog.gd")
const RELIC_VIEW := preload("res://scripts/ui/relic_loadout_view.gd")

@onready var back_button: Button = %Back
@onready var fight_button: Button = %Battle


func _ready() -> void:
	back_button.pressed.connect(returned.emit)
	fight_button.pressed.connect(confirmed.emit)


func present(team: Array[HeroLoadout], relics: Array[StringName], capacity: int) -> void:
	for container: Container in [%Lineup, %Relics]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	for setup in team:
		var card := PanelContainer.new()
		card.theme_type_variation = &"ItemSlot"
		card.custom_minimum_size.x = 130.0
		var layout := VBoxContainer.new()
		layout.theme_type_variation = &"Stack"
		var title := _label(tr(HeroConfig.name_key(setup.hero_class.id)), &"OfferTitle")
		var details := _label(tr("UI_HERO_PREPARATION_STATS").format({
			"tier": setup.hero_class.tier, "hp": setup.max_hp}), &"Footnote")
		var art := _icon(setup.hero_class.texture, 63.0)
		card.add_child(layout)
		layout.add_child(art)
		layout.add_child(title)
		layout.add_child(details)
		%Lineup.add_child(card)
	for id in relics:
		var art := _icon(RELIC_VIEW.icon_for(id), 24.0)
		art.mouse_filter = Control.MOUSE_FILTER_PASS
		art.tooltip_text = RELICS.localized(id, "name")
		%Relics.add_child(art)
	%Capacity.text = tr("P113_LOADOUT").format({"count": relics.size(), "capacity": capacity})
	%Notice.hide()
	%LineupScroll.scroll_horizontal = 0
	show()
	fight_button.grab_focus()


func show_invalid_team() -> void:
	%Notice.show()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		returned.emit()


func _icon(texture: Texture2D, extent: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2.ONE * extent
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _label(caption: String, variant: StringName) -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variant
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
