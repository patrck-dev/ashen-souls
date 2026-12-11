class_name HeroAnimationPlayer
extends Sprite2D

const Pose := HeroAnimation.Pose
const TOLERANCE := 0.000001
const HIT_FLASH_TINT := Color(1.0, 0.26, 0.26)
const HIT_FLASH_INTERVAL := 0.075

var profile: HeroAnimation
var pose := Pose.IDLE
var frame_index := 0
var _locomotion := Pose.IDLE
var _locomotion_time := 0.0
var _basic_left := 0.0
var _skill_elapsed := 0.0
var _skill_duration := 0.0
var _skill_apply_time := 0.0
var _frame_flip := false
var _hit_flash_interval := 0.0
var _hit_flash_elapsed := 0.0
var _hit_base_tint := Color.WHITE


func setup(config: HeroConfig) -> void:
	profile = config.animation
	texture = config.texture
	offset.y = config.sprite_offset_y
	if profile:
		profile.prepare()
		_show_pose(Pose.IDLE, 0)


func tick(delta: float, reacting: bool) -> void:
	if profile == null:
		return
	_basic_left = maxf(0.0, _basic_left - delta)
	_skill_elapsed = minf(_skill_duration, _skill_elapsed + delta)
	if _locomotion == Pose.IDLE:
		_locomotion_time += delta
	if _hit_flash_interval > 0.0:
		_hit_flash_elapsed += delta
		var phase := floori((_hit_flash_elapsed + TOLERANCE) / _hit_flash_interval)
		if not reacting or phase >= 3:
			_clear_hit_flash()
		else:
			self_modulate = _hit_base_tint if phase == 1 else _hit_base_tint * HIT_FLASH_TINT
	_refresh(reacting)


func advance_locomotion(distance: float, reference_speed: float, reacting: bool) -> void:
	if profile == null:
		return
	var next := Pose.RUN if distance > TOLERANCE else Pose.IDLE
	if next != _locomotion:
		_locomotion = next
		_locomotion_time = 0.0
	if next == Pose.RUN:
		_locomotion_time += distance / reference_speed
	_refresh(reacting)


func play_action(special: bool, next_hit_in: float = 0.0) -> void:
	if profile == null:
		return
	_locomotion = Pose.IDLE
	_locomotion_time = 0.0
	if special:
		_basic_left = 0.0
		_skill_elapsed = 0.0
		_skill_apply_time = next_hit_in if profile.skill_apply_frame > 1 else 0.0
		_skill_duration = _skill_apply_time + (5 - profile.skill_apply_frame) / profile.skill_fps
	else:
		_skill_duration = 0.0
		_skill_elapsed = 0.0
		_basic_left = profile.basic_duration
	_refresh(false)


func show_hit(duration: float) -> void:
	if profile:
		_hit_base_tint = self_modulate
		_hit_flash_elapsed = 0.0
		_hit_flash_interval = minf(HIT_FLASH_INTERVAL, duration / 4.0)
		self_modulate = _hit_base_tint * HIT_FLASH_TINT
		_show_pose(Pose.HIT, 0)


func show_faint() -> void:
	if profile:
		_clear_hit_flash()
		_show_pose(Pose.FAINT, 0)


func _clear_hit_flash() -> void:
	if _hit_flash_interval > 0.0:
		_hit_flash_interval = 0.0
		self_modulate = _hit_base_tint


func _refresh(reacting: bool) -> void:
	if reacting:
		_show_pose(Pose.HIT, 0)
	elif _skill_elapsed + TOLERANCE < _skill_duration:
		var apply_index := profile.skill_apply_frame - 1
		var skill_frame := apply_index + floori((_skill_elapsed - _skill_apply_time) * profile.skill_fps + TOLERANCE)
		if _skill_elapsed + TOLERANCE < _skill_apply_time:
			skill_frame = floori(_skill_elapsed / _skill_apply_time * apply_index + TOLERANCE)
		_show_pose(Pose.SKILL, skill_frame)
	elif _basic_left > TOLERANCE:
		_show_pose(Pose.BASIC, 0)
	else:
		var fps := profile.run_fps if _locomotion == Pose.RUN else profile.idle_fps
		_show_pose(_locomotion, posmod(floori(_locomotion_time * fps + TOLERANCE), 4))


func _show_pose(next: HeroAnimation.Pose, index: int) -> void:
	var next_texture := profile.frame_texture(next, index)
	if pose == next and frame_index == index and texture == next_texture and _frame_flip == flip_h:
		return
	pose = next
	frame_index = index
	texture = next_texture
	_frame_flip = flip_h
	offset = profile.frame_offset(next, index, flip_h)
