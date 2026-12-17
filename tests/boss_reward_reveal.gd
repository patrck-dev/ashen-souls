extends SceneTree
## Focused UI regression, without combat or profile writes.
## godot --headless --path . --script tests/boss_reward_reveal.gd
const VIEW := preload("res://scenes/ui/arena_encounter_view.tscn")
var failures := 0
var claims := 0


func _initialize() -> void:
	call_deferred("_test")


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _test() -> void:
	var view := VIEW.instantiate() as ArenaEncounterView
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(view)
	view.claim_requested.connect(func() -> void: claims += 1)
	paused = true
	view.present_chest(1, &"", "Boss")
	var motion := view._chest_tween
	motion.pause()
	_expect(view.reward.visible and view.claim_button.disabled and not view._claim_ready, "claim gated during opening")
	_expect(view.get_node("%ContractColumn").modulate.a == 0.0, "loot initially hidden")
	view.claim_button.pressed.emit()
	_expect(claims == 0, "early signal cannot claim")
	motion.custom_step(1.0)
	_expect(view._chest_frame.region.position == Vector2(128, 128), "open atlas frame after flash")
	_expect(view.get_node("%SoulsColumn").modulate.a == 0.0, "souls not revealed early")
	view.present_chest(1, &"", "Boss")
	_expect(view._chest_tween == motion, "refresh does not restart reveal")
	motion.custom_step(3.0)
	_expect(view._claim_ready and not view.claim_button.disabled, "claim enabled after loot")
	for column in ["%ContractColumn", "%AshesColumn", "%SoulsColumn"]:
		_expect(is_equal_approx(view.get_node(column).modulate.a, 1.0), "loot fully visible: " + column)
	view.claim_button.pressed.emit()
	view.claim_button.pressed.emit()
	_expect(claims == 1, "claim emits once")
	view.present_chest(0, &"", "")
	view.present_chest(2, &"crown_of_the_fallen", "Greater")
	var second := view._chest_tween
	second.pause()
	_expect(view._chest_frame.region.position == Vector2.ZERO and view.claim_button.disabled, "new reward resets")
	_expect(view.get_node("%Discovery").visible and view.get_node("%Discovery").modulate.a == 0.0, "relic staged but hidden")
	second.custom_step(4.0)
	_expect(view._claim_ready and is_equal_approx(view.get_node("%Discovery").modulate.a, 1.0), "optional relic revealed before claim")
	view.present_chest(0, &"", "")
	_expect(not view.reward.visible and not view._claim_ready and view._chest_tween == null, "hide resets sequence")
	view.queue_free()
	paused = false
	print("GODOT_BOSS_REWARD_REVEAL_OK" if failures == 0 else "GODOT_BOSS_REWARD_REVEAL_FAILED")
	quit(0 if failures == 0 else 1)
