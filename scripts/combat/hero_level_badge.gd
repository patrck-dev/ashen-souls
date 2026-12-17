class_name HeroLevelBadge
extends Label
## Apresentação de nível. O nível de gameplay e o tooltip continuam imediatos.

const EFFECT := preload("res://data/vfx/hero_level_up.tres")
const PEAK_FRACTION := 0.3
const PEAK_SCALE := 1.4

var _target_level := 0
var _displayed_level := 0
var _max_level := 5
var _elapsed := 0.0
var _pending := false
var _playing := false


func present_level(level: int, maximum: int) -> void:
	_max_level = maximum
	if _target_level == 0 or level < _target_level:
		_target_level = level
		_pending = false
		_playing = false
		scale = Vector2.ONE
		_show_level(level)
	elif level > _target_level:
		_target_level = level
		_pending = true


## Avança apenas pelo relógio de combate. Retorna true ao iniciar/reiniciar o VFX.
func advance(delta: float) -> bool:
	if _pending:
		_pending = false
		_playing = true
		_elapsed = 0.0
		pivot_offset = size * 0.5
		scale = Vector2.ONE
		return true
	if not _playing:
		return false
	var duration: float = EFFECT.sequence_duration()
	_elapsed = minf(duration, _elapsed + maxf(0.0, delta))
	var phase := _elapsed / duration
	if phase >= PEAK_FRACTION and _displayed_level != _target_level:
		_show_level(_target_level)
	pivot_offset = size * 0.5
	var pulse := smoothstep(0.0, PEAK_FRACTION, phase) if phase < PEAK_FRACTION \
		else 1.0 - smoothstep(PEAK_FRACTION, 1.0, phase)
	scale = Vector2.ONE * lerpf(1.0, PEAK_SCALE, pulse)
	if _elapsed >= duration:
		_playing = false
		scale = Vector2.ONE
	return false


func _show_level(level: int) -> void:
	_displayed_level = level
	text = TranslationServer.translate(&"P06_LEVEL_SHORT") % level
	modulate = Color("#fff0ae") if level == _max_level else Color.WHITE
