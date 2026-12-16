extends RefCounted


static func play(surface: CanvasItem, duration: float, start_alpha := 0.0) -> Tween:
	surface.modulate.a = start_alpha if duration > 0.0 else 1.0
	if duration <= 0.0:
		return null
	var animation := surface.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	animation.tween_property(surface, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return animation
