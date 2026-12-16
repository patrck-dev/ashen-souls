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
var _action_elapsed := 0.0
var _action_duration := 0.0
var _action_fps := 0.0
var _action_first_index := 0
var _action_pose := Pose.BASIC
var _action_loop := false
var _action_hold := false
var _action_pinned := false
var _frame_flip := false
var _hit_flash_interval := 0.0
var _hit_flash_elapsed := 0.0
var _hit_base_tint := Color.WHITE


func setup(config: HeroConfig) -> void:
	profile = config.animation
	texture = config.texture
	offset.y = config.sprite_offset_y
	if profile:
		if profile.death_frames > 1:
			texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		profile.prepare()
		_show_pose(Pose.IDLE, 0)


func tick(delta: float, reacting: bool) -> void:
	if profile == null:
		return
	_action_elapsed = minf(_action_duration, _action_elapsed + delta)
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


func play_timed_action(animated: bool, fps: float, duration: float, loop: bool, hold: bool,
		first_frame := 1) -> void:
	if profile == null:
		return
	_locomotion = Pose.IDLE
	_locomotion_time = 0.0
	_action_pose = Pose.SKILL if animated else Pose.BASIC
	_action_elapsed = 0.0
	_action_duration = duration if animated else profile.basic_duration
	_action_fps = fps
	_action_first_index = clampi(first_frame, 1, 4) - 1
	_action_loop = loop
	_action_hold = hold
	_action_pinned = false
	_refresh(false)


func hold_action_frame() -> void:
	_action_pinned = true
	_refresh(false)


func stop_timed_action() -> void:
	_action_duration = 0.0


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
	var active := _action_elapsed + TOLERANCE < _action_duration
	if reacting and not (active and (_action_hold or _action_loop)):
		_show_pose(Pose.HIT, 0)
	elif active:
		var action_frame := _action_first_index + floori(_action_elapsed * _action_fps + TOLERANCE) if _action_pose == Pose.SKILL else 0
		if _action_pinned:
			action_frame = 3
		if _action_loop:
			action_frame = _action_first_index + posmod(action_frame - _action_first_index, 4 - _action_first_index)
		_show_pose(_action_pose, mini(action_frame, 3))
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
