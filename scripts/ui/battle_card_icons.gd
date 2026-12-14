extends RefCounted

# Official icon paths from the Ashen Souls icon manifest.
const PATHS := {
	SoulChoices.Card.ABYSSAL_RIFT: "cards/active-offensive/abyssal-rift.png",
	SoulChoices.Card.ARROW_RAIN: "cards/active-offensive/arrow-rain.png",
	SoulChoices.Card.DIVINE_JUDGMENT: "cards/active-offensive/divine-judgment.png",
	SoulChoices.Card.INFERNO: "cards/active-offensive/inferno.png",
	SoulChoices.Card.METEOR: "cards/active-offensive/meteor-shower.png",
	SoulChoices.Card.THUNDERSTRIKE: "cards/active-offensive/thunderstrike.png",
	SoulChoices.Card.ARCANE_RENEWAL: "cards/active-support/arcane-renewal.png",
	SoulChoices.Card.BATTLE_FURY: "cards/active-support/battle-fury.png",
	SoulChoices.Card.DIVINE_HEALING: "cards/active-support/divine-healing.png",
	SoulChoices.Card.GUARDIAN_BLESSING: "cards/active-support/guardians-blessing.png",
	SoulChoices.Card.SACRED_GROUND: "cards/active-support/sacred-ground.png",
	SoulChoices.Card.TOWER_RESTORATION: "cards/active-support/tower-restoration.png",
	SoulChoices.Card.ALCHEMIST: "cards/hero-recruitment/reincarnate-alchemist.png",
	SoulChoices.Card.ARCHER: "cards/hero-recruitment/reincarnate-archer.png",
	SoulChoices.Card.ASSASSIN: "cards/hero-recruitment/reincarnate-assassin.png",
	SoulChoices.Card.BARBARIAN: "cards/hero-recruitment/reincarnate-barbarian.png",
	SoulChoices.Card.BARD: "cards/hero-recruitment/reincarnate-bard.png",
	SoulChoices.Card.CLERIC: "cards/hero-recruitment/reincarnate-cleric.png",
	SoulChoices.Card.DRUID: "cards/hero-recruitment/reincarnate-druid.png",
	SoulChoices.Card.FIREMAGE: "cards/hero-recruitment/reincarnate-firemage.png",
	SoulChoices.Card.GUARDIAN: "cards/hero-recruitment/reincarnate-guardian.png",
	SoulChoices.Card.KNIGHT: "cards/hero-recruitment/reincarnate-knight.png",
	SoulChoices.Card.LANCER: "cards/hero-recruitment/reincarnate-lancer.png",
	SoulChoices.Card.MAGE: "cards/hero-recruitment/reincarnate-mage.png",
	SoulChoices.Card.NECROMANCER: "cards/hero-recruitment/reincarnate-necromancer.png",
	SoulChoices.Card.PALADIN: "cards/hero-recruitment/reincarnate-paladin.png",
	SoulChoices.Card.ARCANE_MASTERY: "cards/passive-hero/arcane-mastery.png",
	SoulChoices.Card.BATTLE_TEMPO: "cards/passive-hero/battle-tempo.png",
	SoulChoices.Card.EXTENDED_REACH: "cards/passive-hero/extended-reach.png",
	SoulChoices.Card.GIANT_SLAYER: "cards/passive-hero/giant-slayer.png",
	SoulChoices.Card.IRON_WILL: "cards/passive-hero/iron-will.png",
	SoulChoices.Card.MARKSMANS_FOCUS: "cards/passive-hero/marksmans-focus.png",
	SoulChoices.Card.SACRED_DEVOTION: "cards/passive-hero/sacred-devotion.png",
	SoulChoices.Card.SOUL_GROWTH: "cards/passive-hero/soul-growth.png",
	SoulChoices.Card.SWIFT_SOULS: "cards/passive-hero/swift-souls.png",
	SoulChoices.Card.VANGUARD: "cards/passive-hero/vanguard.png",
	SoulChoices.Card.VITALITY: "cards/passive-hero/vitality.png",
	SoulChoices.Card.WARRIORS_MIGHT: "cards/passive-hero/warriors-might.png",
	SoulChoices.Card.FORTIFICATION: "cards/passive-tower/fortification.png",
	SoulChoices.Card.RAPID_FIRE: "cards/passive-tower/rapid-fire.png",
	SoulChoices.Card.REINFORCED_WALLS: "cards/passive-tower/reinforced-walls.png",
	SoulChoices.Card.SACRED_REPAIRS: "cards/passive-tower/sacred-repairs.png",
	SoulChoices.Card.TOWER_MIGHT: "cards/passive-tower/tower-might.png",
	SoulChoices.Card.WATCHTOWER: "cards/passive-tower/watchtower.png",
	SoulChoices.Card.COMMON: "cards/soul-contract/common-soul-contract.png",
	SoulChoices.Card.EPIC: "cards/soul-contract/epic-soul-contract.png",
	SoulChoices.Card.RARE: "cards/soul-contract/rare-soul-contract.png",
}

static var _cache: Dictionary[int, Texture2D] = {}


static func get_icon(card: int) -> Texture2D:
	if _cache.has(card):
		return _cache[card]
	var texture: Texture2D
	if PATHS.has(card):
		var path: String = "res://assets/runtime/ui/" + PATHS[card]
		if ResourceLoader.exists(path, "Texture2D"):
			texture = load(path)
		elif FileAccess.file_exists(path):
			var pixels := Image.load_from_file(path)
			if pixels != null and not pixels.is_empty():
				texture = ImageTexture.create_from_image(pixels)
	_cache[card] = texture
	return texture
