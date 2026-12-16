class_name ArenaEncounterView
extends Control

signal claim_requested

const RELICS := preload("res://scripts/session/relic_catalog.gd")
const RELIC_VIEW := preload("res://scripts/ui/relic_loadout_view.gd")
const CONTRACTS := [
	preload("res://data/ui/contract_common_cinematic.tres"),
	preload("res://data/ui/contract_rare_cinematic.tres"),
	preload("res://data/ui/contract_epic_cinematic.tres"),
]
const TIERS := [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]
const ASHES := preload("res://data/ui/ashes_cinematic.tres")
const SOULS := preload("res://data/ui/souls_cinematic.tres")
const CHEST := preload("res://assets/runtime/ui/cinematic/boss-reward-chest.png")

@export_range(0.0, 1.0, 0.01, "suffix:s") var fade_duration := 0.18
@export_range(0.0, 4.0, 0.05, "suffix:s") var notice_duration := 1.30
@export_range(0.02, 0.3, 0.01, "suffix:s") var chest_frame_duration := 0.08

@onready var claim_button: Button = %Claim
@onready var reward: Control = %Reward
@onready var summary: Label = %RewardSummary

var _notice_tween: Tween
var _chest_tween: Tween
var _chest_frame := AtlasTexture.new()
var _tier := 0
var _relic: StringName
var _language := ""


func _ready() -> void:
	_chest_frame.atlas = CHEST
	_chest_frame.filter_clip = true
	_set_chest_frame(0)
	%Chest.texture = _chest_frame
	claim_button.pressed.connect(func() -> void:
		if reward.visible and not claim_button.disabled:
			claim_button.disabled = true
			claim_requested.emit()
	)


func announce(label: StringName, message: String) -> void:
	if _notice_tween != null:
		_notice_tween.kill()
	%NoticeCaption.text = label
	%NoticeName.text = message
	%Notice.modulate.a = 0.0
	%Notice.show()
	_notice_tween = create_tween()
	_notice_tween.tween_property(%Notice, "modulate:a", 1.0, fade_duration)
	_notice_tween.tween_interval(notice_duration)
	_notice_tween.tween_property(%Notice, "modulate:a", 0.0, fade_duration)
	_notice_tween.tween_callback(%Notice.hide)


func present_chest(tier: int, relic: StringName, boss_name: String) -> void:
	var language := TranslationServer.get_locale()
	if _tier == tier and _relic == relic and _language == language:
		return
	var was_visible := reward.visible
	_tier = tier
	_relic = relic
	_language = language
	reward.visible = tier > 0
	if tier == 0:
		if _chest_tween != null:
			_chest_tween.kill()
		return
	var index := tier - 1
	var tier_label := tr(TIERS[index])
	%RewardBossName.text = boss_name
	%RewardBossName.visible = not boss_name.is_empty()
	%ContractIcon.texture = CONTRACTS[index]
	%AshIcon.texture = ASHES
	%SoulIcon.texture = SOULS
	%Contract.text = tr(&"SANCTUARY_CONTRACT_NAME") % tier_label
	%Ashes.text = "%d  %s" % [SoulChoices.CHEST_ASHES, tr(&"SANCTUARY_ASHES")]
	%Souls.text = "%d  %s" % [SoulChoices.CHEST_SOULS[index], tr(&"SANCTUARY_SOULS")]
	summary.text = ""
	summary.visible = not relic.is_empty()
	%RelicIcon.visible = summary.visible
	%RelicIcon.texture = RELIC_VIEW.icon_for(relic)
	if summary.visible:
		summary.text = tr(&"P113_PENDING") % RELICS.localized(relic, "name")
	claim_button.disabled = false
	if not was_visible:
		%Notice.hide()
		claim_button.grab_focus()
		_play_chest()


func _play_chest() -> void:
	_set_chest_frame(0)
	_chest_tween = create_tween()
	for frame in range(1, 4):
		_chest_tween.tween_interval(chest_frame_duration)
		_chest_tween.tween_callback(_set_chest_frame.bind(frame))


func _set_chest_frame(frame: int) -> void:
	_chest_frame.region = Rect2(Vector2(128 * (frame % 2), 128 * (frame >> 1)), Vector2(128, 128))
