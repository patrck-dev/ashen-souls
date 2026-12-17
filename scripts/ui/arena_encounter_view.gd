class_name ArenaEncounterView
extends Control

signal claim_requested

const RELICS := preload("res://scripts/session/relic_catalog.gd")
const RELIC_ICONS := preload("res://scripts/ui/relic_icons.gd")
const CONTRACTS := [
	preload("res://data/ui/contract_common_cinematic.tres"),
	preload("res://data/ui/contract_rare_cinematic.tres"),
	preload("res://data/ui/contract_epic_cinematic.tres"),
]
const TIERS := [&"P04_COMMON", &"P04_RARE", &"P04_EPIC"]
const ASHES := preload("res://data/ui/ashes_cinematic.tres")
const SOULS := preload("res://data/ui/souls_cinematic.tres")
const CHEST := preload("res://assets/runtime/ui/cinematic/boss-reward-chest.png")
const CHEST_FLASH := preload("res://scripts/ui/chest_flash.gdshader")
const CHEST_GLOW := preload("res://scripts/ui/chest_glow.gdshader")

@export_range(0.0, 1.0, 0.01, "suffix:s") var fade_duration := 0.18
@export_range(0.0, 4.0, 0.05, "suffix:s") var notice_duration := 1.30
@export_range(0.05, 0.6, 0.01, "suffix:s") var chest_frame_duration := 0.08
@export_range(0.1, 1.0, 0.01, "suffix:s") var chest_arrival_duration := 0.24
@export_range(0.2, 1.5, 0.05, "suffix:s") var chest_charge_duration := 0.60
@export_range(0.1, 1.0, 0.01, "suffix:s") var chest_flash_duration := 0.24
@export_range(0.1, 0.6, 0.01, "suffix:s") var loot_reveal_duration := 0.20
@export_range(0.0, 0.4, 0.01, "suffix:s") var loot_reveal_gap := 0.06

@onready var claim_button: Button = %Claim
@onready var reward: Control = %Reward
@onready var summary: Label = %RewardSummary

var _notice_tween: Tween
var _chest_tween: Tween
var _chest_frame := AtlasTexture.new()
var _tier := 0
var _relic: StringName
var _language := ""
var _boss_name := ""
var _claim_ready := false
var _flash_material: ShaderMaterial
var _glow_material: ShaderMaterial
var _loot_columns: Array[Control] = []


func _ready() -> void:
	_chest_frame.atlas = CHEST
	_chest_frame.filter_clip = true
	_set_chest_frame(0)
	%Chest.texture = _chest_frame
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = CHEST_FLASH
	%Chest.material = _flash_material
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = CHEST_GLOW
	%ChestGlow.material = _glow_material
	_loot_columns.assign([%ContractColumn, %AshesColumn, %SoulsColumn, %Discovery])
	for surface: Control in [%Chest, %ChestGlow, %ContractIcon, %AshIcon, %SoulIcon, %RelicIcon]:
		surface.resized.connect(_center_pivot.bind(surface))
		_center_pivot(surface)
	_reset_chest_visuals()
	claim_button.pressed.connect(func() -> void:
		if reward.visible and _claim_ready and not claim_button.disabled:
			_claim_ready = false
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
	if _tier == tier and _relic == relic and _language == language and _boss_name == boss_name:
		return
	var new_chest := not reward.visible or _tier != tier or _relic != relic
	_tier = tier
	_relic = relic
	_language = language
	_boss_name = boss_name
	reward.visible = tier > 0
	if tier == 0:
		_stop_chest()
		_reset_chest_visuals()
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
	%Discovery.visible = summary.visible
	%RelicIcon.visible = summary.visible
	%RelicIcon.texture = RELIC_ICONS.icon_for(relic)
	if summary.visible:
		summary.text = tr(&"P113_PENDING") % RELICS.localized(relic, "name")
	if new_chest:
		if _notice_tween != null:
			_notice_tween.kill()
		%Notice.hide()
		_play_chest()


func _center_pivot(surface: Control) -> void:
	surface.pivot_offset = surface.size * 0.5


func _stop_chest() -> void:
	if _chest_tween != null and _chest_tween.is_valid():
		_chest_tween.kill()
	_chest_tween = null


func _reset_chest_visuals() -> void:
	_claim_ready = false
	claim_button.release_focus()
	claim_button.disabled = true
	claim_button.focus_mode = Control.FOCUS_NONE
	claim_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	claim_button.modulate.a = 0.0
	_set_chest_frame(0)
	%Chest.rotation = 0.0
	%Chest.scale = Vector2.ONE * 0.90
	%Chest.modulate.a = 0.0
	_flash_material.set_shader_parameter("whiten", 0.0)
	%ChestGlow.scale = Vector2.ONE * 0.70
	%ChestGlow.modulate.a = 0.0
	%RewardRule.modulate.a = 0.0
	for column in _loot_columns:
		column.modulate.a = 0.0
	for icon: Control in [%ContractIcon, %AshIcon, %SoulIcon, %RelicIcon]:
		icon.scale = Vector2.ONE * 0.78


func _play_chest() -> void:
	_stop_chest()
	_reset_chest_visuals()
	# One bounded UI sequence; independent of combat pause and speed.
	_chest_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	var motion := _chest_tween
	motion.tween_property(%Chest, "modulate:a", 1.0, chest_arrival_duration)
	motion.parallel().tween_property(%Chest, "scale", Vector2.ONE, chest_arrival_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Escalating alternating tilt, charge and white silhouette.
	var step_duration := chest_charge_duration / 6.0
	for step in 6:
		var strength := float(step + 1) / 6.0
		var angle := deg_to_rad((2.0 + 5.0 * strength) * (-1.0 if step % 2 == 0 else 1.0))
		motion.tween_property(%Chest, "rotation", angle, step_duration).set_trans(Tween.TRANS_SINE)
		motion.parallel().tween_property(_flash_material, "shader_parameter/whiten", strength * 0.85, step_duration)
		motion.parallel().tween_property(%ChestGlow, "modulate:a", strength * 0.42, step_duration)
	motion.tween_property(%Chest, "rotation", 0.0, chest_frame_duration)
	motion.parallel().tween_property(_flash_material, "shader_parameter/whiten", 1.0, chest_frame_duration)
	motion.parallel().tween_property(%ChestGlow, "modulate:a", 1.0, chest_frame_duration)
	# Swap atlas at full white; quick expanding local burst, no full-screen flash.
	motion.tween_callback(_set_chest_frame.bind(3))
	motion.tween_property(%Chest, "scale", Vector2.ONE * 1.09, chest_frame_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(%ChestGlow, "scale", Vector2.ONE * 1.40, chest_flash_duration)
	motion.parallel().tween_property(_flash_material, "shader_parameter/whiten", 0.0, chest_flash_duration)
	motion.parallel().tween_property(%ChestGlow, "modulate:a", 0.0, chest_flash_duration)
	motion.tween_property(%Chest, "scale", Vector2.ONE, chest_frame_duration * 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	motion.tween_property(%RewardRule, "modulate:a", 1.0, loot_reveal_duration * 0.5)
	_append_loot(motion, %ContractColumn, %ContractIcon)
	_append_loot(motion, %AshesColumn, %AshIcon)
	_append_loot(motion, %SoulsColumn, %SoulIcon)
	if not _relic.is_empty():
		_append_loot(motion, %Discovery, %RelicIcon)
	motion.tween_property(claim_button, "modulate:a", 1.0, loot_reveal_duration)
	motion.tween_callback(_enable_claim)


func _append_loot(motion: Tween, column: Control, icon: Control) -> void:
	motion.tween_property(column, "modulate:a", 1.0, loot_reveal_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(icon, "scale", Vector2.ONE, loot_reveal_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_interval(loot_reveal_gap)


func _enable_claim() -> void:
	if not reward.visible or _tier <= 0:
		return
	_claim_ready = true
	claim_button.mouse_filter = Control.MOUSE_FILTER_STOP
	claim_button.focus_mode = Control.FOCUS_ALL
	claim_button.disabled = false
	claim_button.grab_focus()


func _set_chest_frame(frame: int) -> void:
	_chest_frame.region = Rect2(Vector2(128 * (frame % 2), 128 * (frame >> 1)), Vector2(128, 128))
