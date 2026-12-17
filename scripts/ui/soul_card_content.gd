class_name SoulCardContent
extends RefCounted

const Card := SoulChoices.Card
const Category := SoulChoices.Category
const OFFENSIVE_KEYS := {
	Card.METEOR: "METEOR_SHOWER", Card.THUNDERSTRIKE: "THUNDERSTRIKE",
	Card.INFERNO: "FIRE_TORNADO", Card.DIVINE_JUDGMENT: "FREEZE",
	Card.ABYSSAL_RIFT: "BLACK_HOLE", Card.ARROW_RAIN: "SKELETON_ARMY",
	Card.TIME_DISTORTION: "TIME_DISTORTION",
}
const ATLAS := preload("res://assets/runtime/cards/cards-illustrations.png")

# Official card-illustrations-manifest.json, in row-major frame order.
const FRAMES: Array[int] = [
	Card.METEOR, Card.THUNDERSTRIKE, Card.INFERNO, Card.DIVINE_JUDGMENT, Card.ABYSSAL_RIFT, Card.ARROW_RAIN,
	Card.DIVINE_HEALING, Card.SACRED_GROUND, Card.BATTLE_FURY, Card.GUARDIAN_BLESSING,
	Card.TOWER_RESTORATION, Card.ARCANE_RENEWAL,
	Card.VITALITY, Card.WARRIORS_MIGHT, Card.BATTLE_TEMPO, Card.SWIFT_SOULS, Card.EXTENDED_REACH,
	Card.ARCANE_MASTERY, Card.SOUL_GROWTH, Card.IRON_WILL, Card.VANGUARD, Card.MARKSMANS_FOCUS,
	Card.SACRED_DEVOTION, Card.GIANT_SLAYER,
	Card.FORTIFICATION, Card.TOWER_MIGHT, Card.RAPID_FIRE, Card.WATCHTOWER, Card.REINFORCED_WALLS,
	Card.SACRED_REPAIRS, Card.TIME_DISTORTION,
]
const TITLES := ["P05_METEOR", "P05_INFERNO", "P05_DIVINE", "P05_RESTORATION", "P05_REPAIRS",
	"P05_KNIGHT", "P05_COMMON", "P05_RARE", "P05_EPIC", "P071_THUNDERSTRIKE", "CARD_TITLE_FREEZE",
	"CARD_TITLE_BLACK_HOLE", "P071_ARROW_RAIN", "P071_SACRED_GROUND", "P071_BATTLE_FURY", "P071_GUARDIAN",
	"P071_RENEWAL"]
const TAGS := [&"CARD_TAG_OFFENSIVE", &"CARD_TAG_SUPPORT", &"CARD_TAG_TOWER",
	&"CARD_TAG_RECRUITMENT", &"CARD_TAG_CONTRACT", &"CARD_TAG_HERO"]
const TAG_ICONS: Array[Texture2D] = [
	preload("res://data/mastery/icons/heroes_atk.tres"),
	preload("res://assets/runtime/ui/cards/active-support/divine-healing.png"),
	preload("res://data/mastery/icons/tower_hp.tres"),
	preload("res://assets/runtime/ui/cards/soul-contract/common-soul-contract.png"),
	preload("res://assets/runtime/ui/cards/soul-contract/common-soul-contract.png"),
	preload("res://assets/runtime/ui/cards/hero-recruitment/reincarnate-knight.png"),
]
# Full-color contract illustrations, separate from the monochrome category icons.
const CONTRACT_TEXTURES := {
	Card.COMMON: preload("res://assets/runtime/ui/contracts/common.png"),
	Card.RARE: preload("res://assets/runtime/ui/contracts/rare.png"),
	Card.EPIC: preload("res://assets/runtime/ui/contracts/epic.png"),
}
const LEGACY_ART := preload("res://scripts/ui/battle_card_icons.gd")
static var _frames: Dictionary[int, AtlasTexture] = {}


static func title_for(card: int) -> String:
	if OFFENSIVE_KEYS.has(card):
		return TranslationServer.translate("CARD_OFFENSIVE_TITLE_" + OFFENSIVE_KEYS[card])
	if SoulChoices.PASSIVES.has(card):
		return TranslationServer.translate("P072_" + Card.keys()[card])
	if SoulChoices.RECRUIT_CLASSES.has(card):
		return TranslationServer.translate(&"P071_REINCARNATE") % _class_name(card)
	return TranslationServer.translate(TITLES[card])


## Only the class name receives the tier color. Plain titles remain available for menus.
static func title_markup_for(card: int) -> String:
	if SoulChoices.RECRUIT_CLASSES.has(card):
		return TranslationServer.translate(&"P071_REINCARNATE") % _colored_class_name(card)
	return title_for(card)


static func recruitment_color(card: int) -> Color:
	var config := SoulRecruitment.CATALOG.find_class(SoulChoices.RECRUIT_CLASSES[card])
	# The ordinary text is warm ivory, so use white for Tier 1 to distinguish it.
	return Color.WHITE if config.tier == 1 else config.tier_color()


static func _colored_class_name(card: int) -> String:
	return "[color=#%s]%s[/color]" % [recruitment_color(card).to_html(false), _class_name(card)]


static func art_for(card: int) -> Texture2D:
	var frame := FRAMES.find(card)
	if frame >= 0:
		if not _frames.has(frame):
			var texture := AtlasTexture.new()
			texture.atlas = ATLAS
			texture.region = Rect2(Vector2(frame % 4, frame >> 2) * 64, Vector2(64, 64))
			texture.filter_clip = true
			_frames[frame] = texture
		return _frames[frame]
	if SoulChoices.RECRUIT_CLASSES.has(card):
		return SoulRecruitment.CATALOG.find_class(SoulChoices.RECRUIT_CLASSES[card]).texture
	if CONTRACT_TEXTURES.has(card):
		return CONTRACT_TEXTURES[card]
	return LEGACY_ART.get_icon(card)


static func description_for(card: int, choices: SoulChoices, emphasis: Color) -> String:
	var values := {}
	if OFFENSIVE_KEYS.has(card):
		return TranslationServer.translate("CARD_OFFENSIVE_DESC_" + OFFENSIVE_KEYS[card])
	var effect := SoulChoices.active_effect(card)
	if effect != null:
		var duration := choices.effective_duration(card)
		values = {
			"damage": _highlight(choices.effective_damage(card), emphasis),
			"boss_damage": _highlight(choices.effective_damage(card, true), emphasis),
			"impacts": _highlight(effect.impact_count, emphasis),
			"heal_percent": _highlight(choices.effective_heal_fraction(card) * 100.0, emphasis),
			"duration": _highlight(duration, emphasis),
			"interval": _highlight(effect.pulse_interval, emphasis),
			"vulnerability": _highlight((effect.freeze_damage_received - 1.0) * 100.0, emphasis),
			"atk_percent": _highlight(effect.attack_bonus * 100.0, emphasis),
			"atk_speed_percent": _highlight(effect.attack_speed_bonus * 100.0, emphasis),
			"reduction_percent": _highlight(effect.damage_reduction * 100.0, emphasis),
		}
		var description_key := "CARD_DESC_%s" % Card.keys()[card]
		if card == Card.DIVINE_HEALING and not is_equal_approx(effect.pulse_interval, 1.0):
			description_key += "_INTERVAL"
			values["interval"] = _highlight(effect.pulse_interval, emphasis)
		elif card == Card.SACRED_GROUND and choices.effective_heal_fraction(card) < 1.0:
			description_key += "_PARTIAL"
		var description := TranslationServer.translate(description_key).format(values)
		if effect.damage > 0 and not is_equal_approx(effect.damage, choices.effective_damage(card)):
			var key := &"CARD_MOD_BOSS_DAMAGE" if effect.boss_damage > 0.0 else &"CARD_MOD_DAMAGE"
			description += " " + TranslationServer.translate(key).format(values)
		return description
	if SoulChoices.RECRUIT_CLASSES.has(card):
		return TranslationServer.translate(&"CARD_DESC_RECRUIT").format({"hero": _colored_class_name(card)})
	if SoulChoices.category_of(card) == Category.CONTRACT:
		return TranslationServer.translate(&"CARD_DESC_CONTRACT").format({
			"tier": _highlight(card - Card.COMMON + 1, emphasis),
		})
	if SoulChoices.PASSIVES.has(card):
		values["value"] = _highlight(float(SoulChoices.PASSIVES[card][0]) * 100.0, emphasis)
	elif card == Card.SACRED_REPAIRS:
		values["value"] = _highlight(SoulChoices.REGEN_PER_STACK * 100.0, emphasis)
	return TranslationServer.translate("CARD_DESC_" + Card.keys()[card]).format(values)


static func detail_for(card: int, choices: SoulChoices) -> String:
	if SoulChoices.PASSIVES.has(card):
		return TranslationServer.translate(&"P072_STACKS") % [choices.acquired_count(card), SoulChoices.PASSIVES[card][1]]
	if card == Card.SACRED_REPAIRS:
		return TranslationServer.translate(&"P072_STACKS") % [choices.acquired_count(card), SoulChoices.REPAIR_CAP]
	return ""


static func effective_parameters(card: int, choices: SoulChoices) -> String:
	var rule := SoulChoices.active_effect(card)
	var rows := PackedStringArray()
	if card == Card.ARROW_RAIN:
		rows.append(TranslationServer.translate(&"CARD_TARGET_TOWER"))
		rows.append(_parameter(&"CARD_STAT_SUMMON_COUNT", ArenaCombat.SKELETON_ARMY_SIZE))
		return "\n".join(rows)
	if rule.time_distortion != null:
		rows.append(TranslationServer.translate(&"CARD_TARGET_ARENA"))
		rows.append(_parameter(&"CARD_STAT_COMMON_SPEED", rule.time_distortion.common_speed))
		if rule.time_distortion.affects_bosses:
			rows.append(_parameter(&"CARD_STAT_BOSS_SPEED", rule.time_distortion.boss_speed_factor * 100.0))
		rows.append(_parameter(&"CARD_STAT_DURATION", choices.effective_duration(card)))
		return "\n".join(rows)
	var target_key: String = "CARD_TARGET_" + SoulCardEffect.Target.keys()[rule.target]
	if card == Card.INFERNO:
		target_key = "CARD_TARGET_CLOSEST_TO_TOWER"
	if rule.first_impact_cluster:
		target_key = "CARD_TARGET_TOWER_BARRAGE"
	rows.append(TranslationServer.translate(target_key))
	if rule.activation_max_radius > 0.0:
		rows.append(TranslationServer.translate(&"CARD_STAT_ACTIVATION_REGION").format({
			"minimum": _number(rule.activation_min_radius), "maximum": _number(rule.activation_max_radius)}))
	if rule.damage > 0.0:
		var key := &"CARD_MOD_BOSS_DAMAGE" if rule.boss_damage > 0.0 else &"CARD_MOD_DAMAGE"
		rows.append(TranslationServer.translate(key).format({"damage": _number(choices.effective_damage(card)),
			"boss_damage": _number(choices.effective_damage(card, true))}))
	if rule.healing > 0.0:
		rows.append(_parameter(&"CARD_STAT_HEAL", minf(1.0, choices.effective_heal_fraction(card)) * 100.0))
	if rule.radius > 0.0:
		rows.append(_parameter(&"CARD_STAT_RADIUS", choices.effective_radius(card)))
	var duration := choices.effective_duration(card)
	if rule.impact_count > 0:
		rows.append(_parameter(&"CARD_STAT_DURATION", (rule.impact_count - 1) * rule.impact_interval))
		rows.append(TranslationServer.translate(&"CARD_STAT_PULSES").format({
			"count": rule.impact_count, "interval": _number(rule.impact_interval)}))
	elif duration > 0.0:
		rows.append(_parameter(&"CARD_STAT_DURATION", duration))
		if card == Card.THUNDERSTRIKE:
			rows.append(TranslationServer.translate(&"CARD_STAT_PULSES").format({
				"count": ceili(duration / rule.impact_interval), "interval": _number(rule.impact_interval)}))
		elif card in [Card.INFERNO, Card.ABYSSAL_RIFT, Card.DIVINE_HEALING]:
			rows.append(TranslationServer.translate(&"CARD_STAT_PULSES").format({
				"count": mini(floori((duration + PersistentDamageAreas.EPSILON) / rule.pulse_interval),
					floori(rule.pulse_limit * duration / rule.duration + PersistentDamageAreas.EPSILON))
					if rule.pulse_limit > 0 else floori((duration + PersistentDamageAreas.EPSILON) / rule.pulse_interval),
				"interval": _number(rule.pulse_interval)}))
	if rule.attack_bonus > 0.0 or rule.attack_speed_bonus > 0.0:
		rows.append(TranslationServer.translate(&"CARD_STAT_FURY").format({
			"atk": _number(rule.attack_bonus * 100.0), "speed": _number(rule.attack_speed_bonus * 100.0)}))
	if card == Card.DIVINE_JUDGMENT:
		rows.append(_parameter(&"CARD_STAT_VULNERABILITY", (rule.freeze_damage_received - 1.0) * 100.0))
	if rule.damage_reduction > 0.0:
		rows.append(_parameter(&"CARD_STAT_GUARD", rule.damage_reduction * 100.0))
	return "\n".join(rows)


static func _parameter(key: StringName, value: float) -> String:
	return TranslationServer.translate(key).format({"value": _number(value)})


static func _class_name(card: int) -> String:
	return TranslationServer.translate(HeroConfig.name_key(SoulChoices.RECRUIT_CLASSES[card]))


static func _highlight(value: float, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), _number(value)]


static func _number(value: float) -> String:
	var result := String.num(value, 2).trim_suffix(".0")
	return result.replace(".", ",") if TranslationServer.get_locale().begins_with("pt") else result

