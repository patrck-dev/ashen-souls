class_name CombatTower
extends StaticBody2D

signal destroyed
const ADAPTER := preload("res://scripts/combat/legacy_attribute_adapter.gd")

@export_range(1, 999) var attack_damage: int = 1
@export_range(0.05, 30.0) var attack_interval: float = 2.0
@export_range(1.0, 640.0) var attack_radius: float = 160.0
@export_range(1.0, 1000.0) var arrow_speed: float = 300.0
@export var destroyed_texture: Texture2D

@onready var health: CombatHealth = $Health
@onready var footprint: CollisionShape2D = $Footprint
@onready var arrow_origin: Marker2D = $ArrowOrigin
@onready var crystal_collect_point: Marker2D = $CrystalCollectPoint

var _cooldown: float
var _reference: ADAPTER.TowerReference
var _attributes_applied := false
var _run_reference: Dictionary[StringName, float] = {}
var _run_damage: float
var _ember_damage: float
var _ember_threshold: float
var _ember_active := false
var _last_bastion := true
var destruction_display: SceneTreeTimer


func showing_destruction() -> bool:
	return destruction_display != null and destruction_display.time_left > 0.0


func effective_attack_damage() -> float:
	if _run_reference.is_empty():
		return attack_damage
	return _run_damage + (_ember_damage if _ember_active else 0.0)


func update_recruited_presence(passives: SoulChoices, has_recruited: bool) -> void:
	var active := not has_recruited
	if _last_bastion == active:
		return
	_last_bastion = active
	if passives.relics.amount(&"last_bastion", "frequency") > 0.0:
		apply_run_passives(passives)


func apply_run_passives(passives: SoulChoices) -> void:
	if _run_reference.is_empty():
		_run_reference = {&"ATTRIBUTE.max_hp": health.maximum, &"ATTRIBUTE.attack_damage": attack_damage,
			&"ATTRIBUTE.attack_interval": attack_interval, &"ATTRIBUTE.attack_reach": attack_radius}
	var card := SoulChoices.Card
	var tree := passives.global_tree
	var vitality := passives.amount(card.FORTIFICATION) + passives.relics.amount(&"crown_of_the_fallen", "initial_max_hp")
	_ember_threshold = passives.relics.amount(&"eternal_ember", "hp_below")
	_ember_damage = _run_reference[&"ATTRIBUTE.attack_damage"] * passives.relics.amount(&"eternal_ember", "attack")
	var monster := passives.monster_bonuses
	vitality += float(monster.get(&"tower_vitality", 0.0))
	var strength := passives.amount(card.TOWER_MIGHT) + float(monster.get(&"tower_strength", 0.0))
	var tempo := passives.amount(card.RAPID_FIRE) + float(monster.get(&"tower_tempo", 0.0))
	if _last_bastion:
		tempo += passives.relics.amount(&"last_bastion", "frequency")
	if _ember_threshold > 0.0 and not health.changed.is_connected(_update_ember):
		health.changed.connect(_update_ember)
	if tree != null:
		vitality += tree.tower_bonus(&"tower_hp", _run_reference[&"ATTRIBUTE.max_hp"], 0.15, 5.0)
		strength += tree.tower_bonus(&"tower_atk", _run_reference[&"ATTRIBUTE.attack_damage"], 0.10, 1.0)
		tempo += tree.pair(&"tower_atk_spd", 0.10)
	var factors: Dictionary[StringName, float] = {
		&"max_hp": 1.0 + vitality,
		&"attack_damage": 1.0 + strength,
		&"attack_interval": 1.0 / (1.0 + tempo),
		&"attack_reach": 1.0 + passives.amount(card.WATCHTOWER) + float(monster.get(&"tower_reach", 0.0)),
	}
	var resolved := ADAPTER.resolve_diagnostic_factors(_run_reference, factors)
	if not resolved.errors.is_empty():
		return
	var maximum := resolved.values[&"ATTRIBUTE.max_hp"]
	if health.maximum != maximum:
		health.resize_preserving_loss(maximum)
	_run_damage = resolved.values[&"ATTRIBUTE.attack_damage"]
	_update_ember(health.current, health.maximum)
	attack_interval = maxf(passives.basic_interval_floor, resolved.values[&"ATTRIBUTE.attack_interval"])
	attack_radius = resolved.values[&"ATTRIBUTE.attack_reach"]
	health.passive_reduction = passives.amount(card.REINFORCED_WALLS) + float(monster.get(&"tower_resistance", 0.0))
	health.damage_reduction_cap = passives.damage_reduction_cap


func _update_ember(current: float, maximum: float) -> void:
	_ember_active = current > 0.0 and current < maximum * _ember_threshold


func _ready() -> void:
	_reference = ADAPTER.TowerReference.new(health.maximum, attack_damage, attack_interval,
		attack_radius, arrow_speed)
	health.depleted.connect(_on_depleted)


func attribute_reference() -> ADAPTER.TowerReference:
	return _reference


func apply_attributes(profile: ADAPTER.TowerProfile, initialize: bool = false) -> bool:
	if profile == null or not profile.attributes.errors.is_empty():
		push_warning("Atributos da torre rejeitados.")
		return false
	var maximum: float = profile.attributes.values[&"ATTRIBUTE.max_hp"]
	var interval: float = profile.attributes.values[&"ATTRIBUTE.attack_interval"]
	if maximum <= 0.0 or interval <= 0.0:
		push_warning("HP máximo ou intervalo inválido para a torre.")
		return false
	var fill := initialize and not _attributes_applied and health.current == health.maximum
	health.maximum = maximum
	health.current = maximum if fill else minf(health.current, maximum)
	attack_damage = profile.attack_damage
	attack_interval = interval
	_attributes_applied = true
	return true


func get_footprint() -> Rect2:
	var shape: RectangleShape2D = footprint.shape as RectangleShape2D
	return Rect2(footprint.global_position - shape.size * 0.5, shape.size)


func aim_shot(delta: float, enemies: Array) -> CombatTarget:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not health.is_alive() or _cooldown > 0.000001:
		return null

	var target := CombatTarget.closest(enemies, global_position, global_position, attack_radius)
	if target != null:
		_cooldown = attack_interval
	return target


func _on_depleted() -> void:
	collision_layer = 0
	collision_mask = 0
	$AnimationPlayer.stop()
	$Sprite2D.frame = 0
	$Sprite2D.hframes = 1
	$Sprite2D.vframes = 1
	$Sprite2D.texture = destroyed_texture
	$HealthBar.hide()
	destruction_display = get_tree().create_timer(1.0, true, false, true)
	destroyed.emit()
