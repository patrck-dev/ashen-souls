class_name AshenArena
extends Node2D

signal framing_changed

const SPAWN_DIRECTIONS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

@export var auto_start: bool = true
## Envelope histórico de movimentação e das reservas lógicas de spawn.
@export var world_bounds: Rect2
@export var hero_spawn_radii: Vector2
@export var enemy_spawn_gap: float
@export var enemy_zone_depth: float

@onready var camera: Camera2D = $FixedCamera
@onready var tower: CombatTower = $Tower
@onready var hero_spawns: Node2D = $HeroSpawns
@onready var combat: ArenaCombat = $Combat

## Enquadramento de referência para entrada em combate e reposicionamento manual.
@onready var combat_bounds: Rect2 = _build_combat_bounds()


func _ready() -> void:
	get_viewport().size_changed.connect(_update_framing)
	_update_framing()
	if auto_start:
		combat.start()


func _build_combat_bounds() -> Rect2:
	var reference := Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	return Rect2(tower.global_position - reference * 0.5, reference)


func _update_framing() -> void:
	camera.force_update_scroll()
	framing_changed.emit()


func get_visible_world_rect() -> Rect2:
	return get_canvas_transform().affine_inverse() * get_viewport_rect()


func viewport_to_world(point: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * point


## Prolonga a rota de referência pelo lado do spawn até ficar fora do enquadramento.
func extend_spawn_route(anchor: Vector2, entry: Vector2, side: Vector2) -> Vector2:
	var frame_edge := get_visible_world_rect().get_support(side)
	var combat_edge := combat_bounds.get_support(side)
	var extra := maxf(0.0, (frame_edge - combat_edge).dot(side))
	var route := anchor - entry
	return anchor + route * (extra / route.dot(side))


func get_hero_spawn_points() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for child: Node in hero_spawns.get_children():
		var marker: Marker2D = child as Marker2D
		points.append(marker.global_position)
	return points


## Retângulos de anchors na referência, com o mesmo recorte e a mesma ordem do sorteio original.
func get_enemy_spawn_zones(sprite_rect: Rect2) -> Array[Rect2]:
	if not sprite_rect.has_area():
		return []

	var reference := combat_bounds
	var valid_anchors: Rect2 = Rect2(world_bounds.position - sprite_rect.position,
		world_bounds.size - sprite_rect.size)
	if not valid_anchors.has_area():
		return []

	var west: float = reference.position.x - enemy_spawn_gap - sprite_rect.end.x
	var east: float = reference.end.x + enemy_spawn_gap - sprite_rect.position.x
	var north: float = reference.position.y - enemy_spawn_gap - sprite_rect.end.y
	var south: float = reference.end.y + enemy_spawn_gap - sprite_rect.position.y
	var depth: float = enemy_zone_depth
	var strips: Array[Rect2] = [
		Rect2(west - depth, reference.position.y, depth, reference.size.y),
		Rect2(east, reference.position.y, depth, reference.size.y),
		Rect2(reference.position.x, north - depth, reference.size.x, depth),
		Rect2(reference.position.x, south, reference.size.x, depth),
	]
	var zones: Array[Rect2] = []
	for strip: Rect2 in strips:
		var zone: Rect2 = strip.intersection(valid_anchors)
		zones.append(zone)
	return zones


func set_combat_hud(active: bool) -> void:
	$CombatFeedback.visible = active
	$Tower/HealthBar.visible = active
