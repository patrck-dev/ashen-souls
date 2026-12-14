class_name RunPackCard
extends Button

@onready var portrait: TextureRect = $Portrait
@onready var heading: Label = $Heading
@onready var rank: Label = $Rank
@onready var stats: Label = $Stats


func show_pack(pack: PackDefinition, setup: HeroLoadout, starting_hp: int, starting_attack: int) -> void:
	disabled = setup != null
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	tooltip_text = "Herói reservado para esta run." if disabled else "Abrir pacote reservado."
	if setup == null:
		portrait.texture = pack.texture
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heading.text = pack.display_name
		rank.text = "Abrir pacote"
		rank.add_theme_color_override("font_color", pack.color)
		stats.text = ""
		return

	portrait.texture = setup.hero_class.texture
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heading.text = HeroConfig.name_key(setup.hero_class.id)
	rank.text = setup.rank_label()
	rank.add_theme_color_override("font_color", setup.rank_color())
	stats.text = "%d HP  ·  %d ATK" % [starting_hp, starting_attack]
	var skill := HeroSkill.for_class(setup.hero_class.id)
	if skill:
		var basic := HeroSkill.basic_for_class(setup.hero_class.id)
		tooltip_text = "Básico · %s\nEspecial · %s (%.0f s)\n%s" % [
			basic.display_title(), skill.display_title(), skill.cooldown, skill.display_description()]
