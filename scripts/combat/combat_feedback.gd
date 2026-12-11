extends Control

const MUTED: Color = Color("#beb9cb")
const GOLD: Color = Color("#ded1ad")
const TRACK: Color = Color("#555365")
const PADDING: float = 14.0

@onready var arena: AshenArena = $"../.."


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var combat: ArenaCombat = arena.combat
	var progress: RunProgress = combat.progress
	if not combat.running and progress.outcome == RunProgress.Outcome.ACTIVE:
		return

	var bounds := Rect2(Vector2.ZERO, size)
	draw_style_box(theme.get_stylebox(&"panel", &"InsetPanel"), bounds)
	draw_style_box(theme.get_stylebox(&"panel", &"FramedPanel"), bounds)

	var font := get_theme_default_font()
	var headline := "Nível %d   ·   %d %s" % [
		progress.level, progress.mastery_points, "ponto" if progress.mastery_points == 1 else "pontos",
	]
	draw_string(font, Vector2(PADDING, 27), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)

	var target: String = "Nível máximo"
	var fraction: float = 1.0
	if progress.level < 3:
		var previous := 0
		var next := RunProgress.LEVEL_TWO_THRESHOLD
		if progress.level == 2:
			previous = RunProgress.LEVEL_TWO_THRESHOLD
			next = RunProgress.BOSS_THRESHOLD
		var remaining := maxi(0, next - progress.mastery_points)
		target = "Próximo nível · faltam %d pontos" % remaining
		if remaining == 1:
			target = "Próximo nível · falta 1 ponto"
		fraction = 1.0 - float(remaining) / (next - previous)

	draw_string(font, Vector2(PADDING, 48), target, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)
	var bar := Rect2(PADDING, 57, size.x - PADDING * 2.0, 5)
	draw_rect(bar, TRACK)
	bar.size.x = roundf(bar.size.x * fraction)
	draw_rect(bar, GOLD)
