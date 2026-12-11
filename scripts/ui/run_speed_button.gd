extends HBoxContainer

const SPEEDS: Array[int] = [1, 2, 4]

@onready var _combat: ArenaCombat = $"../../Combat"

var _index: int
var _normal_scale: float
var _normal_ticks: int
var _normal_max_steps: int


func _ready() -> void:
	if not OS.has_feature("editor"):
		set_process(false)
		return
	for index in SPEEDS.size():
		var button := Button.new()
		button.text = "%dx" % SPEEDS[index]
		button.custom_minimum_size = Vector2(44, 30)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select_speed.bind(index))
		add_child(button)
	_update_buttons()
	_combat.run_finished.connect(_on_run_finished)


func _process(_delta: float) -> void:
	if _combat.running:
		show()
		set_process(false)


func _exit_tree() -> void:
	_restore_speed()


func _select_speed(next_index: int) -> void:
	if not _combat.running or next_index == _index:
		return
	if next_index == 0:
		_restore_speed()
		return
	if _index == 0:
		_normal_scale = Engine.time_scale
		_normal_ticks = Engine.physics_ticks_per_second
		_normal_max_steps = Engine.max_physics_steps_per_frame
	_index = next_index
	var speed := SPEEDS[_index]
	# Aumenta os ticks junto com o relógio e mantém o delta por tick.
	Engine.time_scale = _normal_scale * speed
	Engine.physics_ticks_per_second = _normal_ticks * speed
	Engine.max_physics_steps_per_frame = _normal_max_steps * speed
	_update_buttons()


func _on_run_finished(_result: RunResult) -> void:
	_restore_speed()
	hide()


func _restore_speed() -> void:
	if _index == 0:
		return
	Engine.time_scale = _normal_scale
	Engine.physics_ticks_per_second = _normal_ticks
	Engine.max_physics_steps_per_frame = _normal_max_steps
	_index = 0
	_update_buttons()


func _update_buttons() -> void:
	for index in SPEEDS.size():
		var button: Button = get_child(index)
		button.disabled = index == _index

