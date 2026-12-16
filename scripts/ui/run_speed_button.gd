extends HBoxContainer

const SPEEDS: Array[int] = [1, 2, 3]
const RUN_BASE_SPEED := 2

@onready var _combat: ArenaCombat = $"../../Combat"

var _index: int
var _base_speed := 1
var _normal_scale: float
var _normal_ticks: int
var _normal_max_steps: int


func _ready() -> void:
	_combat.run_finished.connect(_on_run_finished)
	if not OS.has_feature("editor"):
		return
	for index in SPEEDS.size():
		var button := Button.new()
		button.text = "%dx" % SPEEDS[index]
		button.custom_minimum_size = Vector2(44, 30)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select_speed.bind(index))
		add_child(button)
	_update_buttons()


func _process(_delta: float) -> void:
	if not _combat.running:
		return
	set_process(false)
	if _combat.lab_mode:
		return
	_base_speed = RUN_BASE_SPEED if _combat.session_context() == ArenaCombat.Context.RUN else 1
	_normal_scale = Engine.time_scale
	_normal_ticks = Engine.physics_ticks_per_second
	_normal_max_steps = Engine.max_physics_steps_per_frame
	_apply_speed()
	if OS.has_feature("editor"):
		show()


func _exit_tree() -> void:
	_restore_speed()


func _select_speed(next_index: int) -> void:
	if not _combat.running or next_index == _index:
		return
	_index = next_index
	_apply_speed()
	_update_buttons()


func _apply_speed() -> void:
	var speed := _base_speed * SPEEDS[_index]
	# Aumenta os ticks junto com o relógio e mantém o delta por tick.
	Engine.time_scale = _normal_scale * speed
	Engine.physics_ticks_per_second = _normal_ticks * speed
	Engine.max_physics_steps_per_frame = _normal_max_steps * speed


func _on_run_finished(_result: RunResult) -> void:
	_restore_speed()
	hide()


func _restore_speed() -> void:
	if _normal_ticks == 0:
		return
	Engine.time_scale = _normal_scale
	Engine.physics_ticks_per_second = _normal_ticks
	Engine.max_physics_steps_per_frame = _normal_max_steps
	_normal_ticks = 0
	_index = 0
	_update_buttons()


func _update_buttons() -> void:
	for index in get_child_count():
		var button: Button = get_child(index)
		button.disabled = index == _index

