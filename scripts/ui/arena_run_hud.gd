class_name ArenaRunHUD
extends Control

const EventHUD := preload("res://scripts/ui/world_event_hud.gd")

@export_range(0.02, 0.5, 0.01, "suffix:s") var sample_interval := 0.1
@export_range(0.0, 0.5, 0.01, "suffix:s") var soul_fill_duration := 0.14

@onready var context: VBoxContainer = %Context
@onready var status: Label = %Status
@onready var proceed: Button = %Continue
@onready var pause_button: Button = %Pause
@onready var boss_hp: ProgressBar = %BossHP

var _boss: CombatBoss
var _soul_target := -1.0
var _soul_tween: Tween
var _locale := ""
var _depth_index := -1


func bind_combat(arena: AshenArena) -> void:
	arena.tower.health.changed.connect(_tower_health_changed)
	_tower_health_changed(arena.tower.health.current, arena.tower.health.maximum)
	if arena.combat.world_events != null:
		var event_hud := arena.combat.world_events.get_node_or_null("WorldEventHUD") as EventHUD
		if event_hud != null:
			var align := func() -> void: event_hud.place_at(event_top())
			%Top.resized.connect(align)
			align.call_deferred()
	var drag_layer := arena.get_node("HeroDrag/Status") as CanvasLayer
	var hint := drag_layer.get_node("Hint") as Label
	var tower_frame := $TowerFrame as Control
	drag_layer.layer = 6
	var align_hint := func() -> void:
		hint.offset_left = tower_frame.offset_left
		hint.offset_bottom = tower_frame.offset_top - 6.0
		hint.offset_top = hint.offset_bottom - 27.0
	tower_frame.resized.connect(align_hint)
	align_hint.call_deferred()


func update_readouts(combat: ArenaCombat, depth: String, phase_key: StringName, boss_caption: String) -> void:
	var journey := combat.journey
	_write(%Depth, depth)
	var locale := TranslationServer.get_locale()
	if _depth_index != journey.depth_index or locale != _locale:
		_depth_index = journey.depth_index
		_locale = locale
		_write(%Milestones, "◆ ".repeat(_depth_index) + "◇ ".repeat(CombatJourney.DEPTH_COUNT - _depth_index))
		%Milestones.accessibility_name = tr(&"ARENA_MILESTONES") % [_depth_index, CombatJourney.DEPTH_COUNT]
		var health := combat.arena.tower.health
		_tower_health_changed(health.current, health.maximum)
	_write(%Clock, clock(journey.combat_seconds))
	var in_horde := journey.state == CombatJourney.State.HORDE
	var transition := journey.state == CombatJourney.State.TRANSITION
	var next := tr(&"ARENA_NEXT_BOSS") if in_horde else tr(phase_key)
	var seconds := maxf(0.0, journey.current_depth().horde_seconds - journey.horde_seconds) if in_horde else journey._remaining
	_write(%EncounterTitle, tr(&"ARENA_ENCOUNTER"))
	_write(%Encounter, "%s · %s" % [next, clock(ceilf(seconds))] if in_horde or transition else next)
	var choices := combat.soul_choices
	_write(%Ashes, str(choices.total_ashes))
	_write(%Souls, str(choices.total_hero_souls))
	_update_soul(choices.fill())
	var reposition := combat.reposition_remaining
	_write(%Reposition, tr("P132_REPOSITION_TIMER").format({
		"seconds": "%.1f" % reposition}) if reposition > 0.0 else tr("P132_REPOSITION_READY"))
	var boss: CombatBoss = combat._bosses[0] if not combat._bosses.is_empty() else null
	_bind_boss(boss)
	%BossFrame.visible = is_instance_valid(boss) and not boss_caption.is_empty()
	_write(%BossName, boss_caption)


func show_context(enabled: bool) -> void:
	%ContextFrame.visible = enabled


func event_top() -> float:
	return (%Top as Control).get_rect().end.y + 12.0


func _tower_health_changed(current: float, maximum: float) -> void:
	%TowerBar.max_value = maximum
	%TowerBar.value = current
	_write(%TowerHealth, tr(&"ARENA_TOWER_HP") % [current, maximum])


func _bind_boss(boss: CombatBoss) -> void:
	boss_hp.visible = is_instance_valid(boss)
	if boss == _boss:
		return
	if is_instance_valid(_boss):
		_boss.health.changed.disconnect(_boss_health_changed)
	_boss = boss
	if boss != null:
		boss.health.changed.connect(_boss_health_changed)
		_boss_health_changed(boss.health.current, boss.health.maximum)


func _boss_health_changed(current: float, maximum: float) -> void:
	boss_hp.max_value = maximum
	boss_hp.value = current


func _update_soul(target: float) -> void:
	if is_equal_approx(_soul_target, target):
		return
	_soul_target = target
	if _soul_tween != null:
		_soul_tween.kill()
	if soul_fill_duration <= 0.0:
		%SoulBar.value = target
	else:
		_soul_tween = create_tween()
		_soul_tween.tween_property(%SoulBar, "value", target, soul_fill_duration)


func _write(label: Label, value: String) -> void:
	if label.text != value:
		label.text = value


static func clock(seconds: float) -> String:
	var whole := maxi(0, floori(seconds))
	return "%02d:%02d" % [floori(whole / 60.0), whole % 60]
