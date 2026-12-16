class_name HeroActionEffect
extends Resource
## Uma entrada na sequência visual de uma ação.

enum Event { START, APPLY, FLIGHT, IMPACT, ALLY }
enum Origin { HERO, TARGET, PROJECTILE, GROUND, WEAPON, TARGET_CENTER }

@export_group("Spritesheet")
@export var texture: Texture2D
@export var frame_size := Vector2i(32, 32)
@export_range(1, 256) var frame_count := 1
@export_range(1.0, 120.0, 0.1) var fps := 24.0

@export_group("Emissão")
@export var event := Event.APPLY
@export var origin := Origin.HERO
## Para START, frame da ação. Para a invocação, frame da animação do círculo.
@export_range(1, 256) var emission_frame := 1
@export_range(0.0, 30.0, 0.01) var delay := 0.0
@export_range(1, 32) var repetitions := 1
@export_range(0.0, 10.0, 0.01) var repeat_gap := 0.0
## Distribuição em coordenadas da área, multiplicadas pelo raio efetivo.
@export var placements: PackedVector2Array
## Fração do raio usada por cada foco de dano. Zero deixa os focos somente visuais.
@export_range(0.0, 1.0, 0.01) var placement_damage_radius_ratio := 0.0
@export_range(0.0, 10.0, 0.01) var placement_interval := 0.0
## Se positivo, repete os frames até esta duração, em segundos.
@export_range(0.0, 60.0, 0.01) var lifetime := 0.0
@export var use_action_duration := false
## Opcional. Encerra o efeito se este status sumir do aliado acompanhado.
@export var tracked_status: StringName

@export_group("Transformação")
@export var offset := Vector2.ZERO
## Deslocamento nos eixos do mundo, independente da rotação do sprite.
@export var world_offset := Vector2.ZERO
@export var scale := Vector2.ONE
@export var rotation_degrees := 0.0
@export_range(-50, 50) var z_index := 1
@export var mirror := false
@export var aim := false
@export var follow := false
## Ordena a apresentação pela posição dos pés, junto com a torre e as unidades.
@export var sort_on_ground := false
## A folha inteira representa um desenho plano no chão.
@export var ground_projection := false
## Desenha à frente das unidades e recorta pela torre quando o pivô está atrás dela.
@export var foreground_tower_occlusion := false
@export var spin_degrees_per_second := 0.0


func placement_point(center: Vector2, radius: float, index: int) -> Vector2:
	if placements.is_empty():
		return center
	var offset := placements[index] * radius
	if placement_damage_radius_ratio > 0.0:
		offset *= GroundArea.settings.axis_scale
	return center + offset


func placement_delay(index: int) -> float:
	return delay + index * placement_interval


func valid_sheet() -> bool:
	if texture == null or frame_size.x <= 0 or frame_size.y <= 0:
		return false
	var columns := floori(float(texture.get_width()) / frame_size.x)
	var rows := floori(float(texture.get_height()) / frame_size.y)
	return fps > 0.0 and frame_count > 0 and frame_count <= columns * rows


func frame_rect(index: int) -> Rect2:
	var columns := floori(float(texture.get_width()) / frame_size.x)
	var cell := Vector2i(index % columns, floori(float(index) / columns))
	return Rect2(Vector2(cell * frame_size), Vector2(frame_size))


func cycle_duration() -> float:
	return frame_count / maxf(1.0, fps)


func sequence_duration() -> float:
	return lifetime if lifetime > 0.0 else repetitions * cycle_duration() + (repetitions - 1) * repeat_gap
