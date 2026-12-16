class_name HeroProgression
extends RefCounted

const MAX_LEVEL := 5
const BALANCE := preload("res://data/progression_balance.tres")

var thresholds: PackedFloat64Array = BALANCE.xp_thresholds()
var common_xp := 1.0
var boss_xp := 10.0
## HP/ATK, movimento, redução de intervalo por evolução.
var growth := PackedFloat64Array([0.10, 0.05, 0.05])
var awakenings: Array[StringName] = []
var _known: Array[StringName]


func _init(known: Array[StringName] = []) -> void:
	_known = known.duplicate()


func award(heroes: Array[CombatHero], kind: EnemySpecies.Kind, multiplier := 1.0) -> void:
	var amount := 0.0
	match kind:
		EnemySpecies.Kind.COMMON: amount = common_xp
		EnemySpecies.Kind.BOSS: amount = boss_xp
	award_base(heroes, amount * multiplier)


func award_base(heroes: Array[CombatHero], amount: float) -> void:
	for hero in heroes:
		grant(hero, amount)


func grant(hero: CombatHero, amount: float) -> bool:
	if not hero.health.is_alive() or hero.summoner_id != 0 or hero.run_level >= MAX_LEVEL \
			or not is_finite(amount) or amount <= 0.0:
		return false
	var xp := minf(thresholds[-1], hero.run_xp + amount)
	var next_level := hero.run_level
	while next_level < MAX_LEVEL and xp >= thresholds[next_level - 1]:
		next_level += 1
	if not hero.apply_run_level(next_level, xp, growth):
		return false
	if next_level == MAX_LEVEL and not _known.has(hero.loadout.hero_class.id):
		var id := hero.loadout.hero_class.id
		_known.append(id)
		awakenings.append(id)
		hero.awakening_flash = 1.0
	return true


func track(hero: CombatHero) -> void:
	if hero.has_node("RunLevelBadge"):
		return
	var badge := Label.new()
	badge.name = "RunLevelBadge"
	badge.position = Vector2(18, hero.get_sprite_rect().position.y - 14)
	badge.z_index = 10
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.add_theme_font_size_override(&"font_size", 11)
	badge.add_theme_constant_override(&"outline_size", 4)
	hero.add_child(badge)
	# Evita que o indicador mantenha o herói vivo por referência.
	hero.progression_changed.connect(_update_badge.bind(badge))
	_update_badge(badge)


func _update_badge(badge: Label) -> void:
	var hero := badge.get_parent() as CombatHero
	badge.text = TranslationServer.translate(&"P06_LEVEL_SHORT") % hero.run_level
	badge.modulate = Color("#fff0ae") if hero.run_level == MAX_LEVEL else Color.WHITE
	badge.tooltip_text = xp_tooltip(hero)


func xp_tooltip(hero: CombatHero) -> String:
	if hero.run_level == MAX_LEVEL:
		return TranslationServer.translate(&"P06_XP_MAX") % hero.run_xp
	return TranslationServer.translate(&"P06_XP_NEXT") % [hero.run_xp, thresholds[hero.run_level - 1]]
