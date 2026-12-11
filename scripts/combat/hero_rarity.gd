class_name HeroRarity
extends Resource

@export var id: StringName
@export_range(1, 999) var max_hp: int = 4
@export_range(1, 999) var attack_damage: int = 1
@export var color: Color = Color.WHITE
