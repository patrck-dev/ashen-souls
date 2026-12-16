class_name HeroSkill
extends Resource

enum Action { SINGLE, MISSILE, TWIN, CONE, CIRCLE, HEAL, ANTHEM, JUDGMENT,
	LINE, GRASP, SUMMON, FLASK, TARGET_AREA, RECTANGLE }

static var _basics: Dictionary[StringName, HeroSkill] = {}
static var _skills: Dictionary[StringName, HeroSkill] = {}

@export_group("Identidade")
@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var localize_metadata := true
@export var color := Color.WHITE

@export_group("Combate")
@export var action := Action.SINGLE
## Multiplicador de ATK por golpe inicial ou por frame de hit.
@export var damage := 1.0
@export var flat_damage := 0.0
@export var initial_damage_scale := 1.0
## Se positivo, cada pulso aplica esta fração de damage. Zero usa secondary.
@export var pulse_attack_scale := 0.0
@export var pulse_secondary_scale := 1.0
@export var cooldown := 0.0
## Zero usa o alcance resolvido pelos atributos da classe.
@export var activation_reach := 0.0
@export var reach := 0.0
@export var reach_multiplier := 1.0
@export var radius := 0.0
## Ajuste de raio somado depois dos modificadores da classe.
@export var area_radius_bonus := 0.0
@export var width := 0.0
## Ajuste da largura transversal somado depois dos modificadores da classe.
@export var area_width_bonus := 0.0
@export var angle := 0.0
@export var area_size := Vector2.ZERO
## Deslocamento local com X para frente e Y perpendicular à direção do ataque.
@export var area_offset := Vector2.ZERO
## Deslocamento da área nos eixos do mundo, independente da direção e do VFX.
@export var area_world_offset := Vector2.ZERO
## Usa o ponto de impacto do alvo para áreas alinhadas ao corpo.
@export var area_uses_impact_point := false
## Zero permite todos os alvos da área.
@export var limit := 1
@export var pulse_limit_bonus := 0
@export var duration := 0.0
@export var magnitude := 0.0
@export var blessing_power := 0.15
@export var damage_reduction := 0.0
@export var secondary := 0.0
@export var interval := 0.0
@export var hits := 1
@export var tick_interval := 1.0

@export_group("Animação")
## Frames do herói iniciados em 1. Vazio usa o frame de emissão da classe.
@export var hit_frames: PackedInt32Array
@export var execution_duration := 0.0
@export var animation_fps := 0.0
@export_range(1, 4) var animation_first_frame := 1
@export var hold_last_frame := false
@export var loop_animation := false
@export var hide_hero := false
@export var effects: Array[HeroActionEffect]

@export_group("Projétil")
## Zero herda a velocidade efetiva da classe.
@export var projectile_speed := 0.0
@export var projectile_arc := 0.0
## Deslocamento no chão do ponto de aterrissagem de projéteis com destino fixo.
@export var projectile_landing_offset := Vector2.ZERO
@export var projectile_visual_offset := Vector2.ZERO


static func for_class(class_id: StringName) -> HeroSkill:
	return _find(class_id, "skill", _skills)


static func basic_for_class(class_id: StringName) -> HeroSkill:
	return _find(class_id, "basic", _basics)


static func _find(class_id: StringName, filename: String, entries: Dictionary[StringName, HeroSkill]) -> HeroSkill:
	if not entries.has(class_id):
		var path := "res://data/heroes/actions/%s/%s.tres" % [class_id, filename]
		entries[class_id] = load(path) as HeroSkill if ResourceLoader.exists(path) else null
	return entries[class_id]


func display_title() -> String:
	return tr("SKILL_" + id.to_upper() + "_NAME") if localize_metadata and not id.is_empty() else title


func display_description() -> String:
	if description.is_empty():
		return ""
	return tr("SKILL_" + id.to_upper() + "_DESCRIPTION") if localize_metadata else description


func type_label() -> String:
	return tr("P094_SKILL" if cooldown > 0.0 else "P094_BASIC")


func attack_reach(setup: HeroLoadout) -> float:
	return attack_reach_for(setup.attack_reach, setup.hero_class.attack_reach)


func attack_reach_for(reach_value: float, baseline: float) -> float:
	if activation_reach > 0.0:
		return AttributeResolver.attack_reach(reach_value, baseline, activation_reach, 1.0)
	if action in [Action.CIRCLE, Action.HEAL, Action.ANTHEM, Action.JUDGMENT]:
		return radius
	return AttributeResolver.attack_reach(reach_value, baseline, reach, reach_multiplier)


func copy() -> HeroSkill:
	return duplicate() as HeroSkill


func leaves_damage_area() -> bool:
	return duration > 0.0 and tick_interval > 0.0 and (secondary > 0.0 or pulse_attack_scale > 0.0) and action in [
		Action.FLASK, Action.GRASP, Action.TARGET_AREA, Action.CIRCLE, Action.CONE, Action.LINE, Action.RECTANGLE]
