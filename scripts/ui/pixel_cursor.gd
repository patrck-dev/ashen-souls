extends Node
## Native game cursors. Artwork is authored on a 16px grid and scaled without filtering.

const SIZE := 32
const CLOCK_FRAMES := 12
const CLOCK_STEP_MS := 100
const LEGACY_SHEET := preload("res://assets/runtime/ui/cinematic/entry/cursors.png")

const PALETTE := {
	"#": Color("#201a19"),
	"s": Color("#62574d"),
	"m": Color("#a9a5a0"),
	"l": Color("#e6e2d7"),
	"w": Color("#fff8e8"),
	"b": Color("#76502e"),
	"g": Color("#c49a55"),
	"h": Color("#f4d59a"),
}
const ARROW := [
	"##..............",
	"#w#.............",
	"#wl#............",
	"#wll#...........",
	"#wllm#..........",
	"#wllmm#.........",
	"#wlllmm#........",
	"#wlllmmm#.......",
	"#wllmmmmg#......",
	"#wllm#####......",
	"#wl#mg#.........",
	"#w#.#mg#........",
	"##..#mg#........",
	".....#mg#.......",
	".....#b#........",
	"......#.........",
]
const CLICK := [
	".....##.........",
	"....#wh#........",
	"....#wh#........",
	"....#wh#........",
	"....#wh#........",
	"....#wh###......",
	"....#wh#hg##....",
	".##.#wh#hg#h#...",
	"#hh##whhhgghg#..",
	"#ghhwhhhhgghg#..",
	".#ghhhhhgggg#...",
	"..#ghhhggggg#...",
	"...#ggggggb#....",
	"...#lmmssm#.....",
	"...#lmmssm#.....",
	"....######......",
]
const GRAB := [
	".....##.........",
	"..##.#h#.##.....",
	".#hh##h##hh#....",
	".#hg#hh#hhg###..",
	".#hg#hg#hg#hhg#.",
	"..#g#hg#hg#hg#..",
	"...#hhhghghg#...",
	".##.#hhhhggg#...",
	"#hh##hhhhggg#...",
	"#ghhhhhhhggg#...",
	".#ghhhhhggg#....",
	"..#gggggggb#....",
	"...#lmmssm#.....",
	"...#lmmssm#.....",
	"....######......",
	"................",
]
const HELD := [
	"................",
	".....####.......",
	"...##hhgg###....",
	"..#hhh#hg#hg#...",
	".#hhh#g#hg#hg#..",
	".#hghhggggggg#..",
	".#ghhhhhggggg#..",
	".#ghhhhgggggb#..",
	"..#ghhgggggb#...",
	"...#ggggggb#....",
	"...#lmmssm#.....",
	"...#lmmssm#.....",
	"....######......",
	"................",
	"................",
	"................",
]

var _clock_frames: Array[Image] = []
var _clock_frame := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 20
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_register(ARROW, Input.CURSOR_ARROW, Vector2(0, 0))
	_register(CLICK, Input.CURSOR_POINTING_HAND, Vector2(10, 2))
	_register(GRAB, Input.CURSOR_CAN_DROP, Vector2(15, 13))
	_register(HELD, Input.CURSOR_DRAG, Vector2(15, 13))
	# Preserve the existing invalid-drop visual; a clock means waiting, not an invalid location.
	var forbidden := LEGACY_SHEET.get_image().get_region(Rect2i(419, 12, 48, 36))
	Input.set_custom_mouse_cursor(forbidden, Input.CURSOR_FORBIDDEN, Vector2(2, 2))
	for frame in range(CLOCK_FRAMES):
		_clock_frames.append(_make_clock(frame))
	_set_clock_frame(0)
	get_tree().node_added.connect(_on_node_added)


func _register(rows: Array, shape: Input.CursorShape, hotspot: Vector2) -> void:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			var pixel: String = row.substr(x, 1)
			if PALETTE.has(pixel):
				image.set_pixel(x, y, PALETTE[pixel])
	image.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(image, shape, hotspot)


func _make_clock(frame: int) -> Image:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2i(15, 15)
	for y in range(SIZE):
		for x in range(SIZE):
			var offset := Vector2i(x, y) - center
			var d: int = offset.length_squared()
			if d <= 196:
				var color := Color("#272020")
				if d <= 169:
					color = Color("#bd965c")
				if d <= 121:
					color = Color("#f2dcb0")
				if d <= 100:
					color = Color("#332b29")
				image.set_pixel(x, y, color)
	for direction in range(4):
		var tick := Vector2i(Vector2.from_angle(direction * TAU / 4.0) * 9.0)
		image.set_pixelv(center + tick, Color("#efd6a5"))
	# A fixed hour hand and a rotating minute hand, with integer pixel positions.
	for step in range(5):
		image.set_pixelv(center + Vector2i(-step, step / 2), Color("#a88a60"))
	var angle := frame * TAU / CLOCK_FRAMES - PI / 2.0
	var direction := Vector2.from_angle(angle)
	for step in range(9):
		var offset := direction * step
		image.set_pixelv(center + Vector2i(roundi(offset.x), roundi(offset.y)), Color("#fff1cb"))
	image.fill_rect(Rect2i(center - Vector2i.ONE, Vector2i(3, 3)), Color("#c49a55"))
	return image


func _set_clock_frame(frame: int) -> void:
	if _clock_frame == frame:
		return
	_clock_frame = frame
	Input.set_custom_mouse_cursor(_clock_frames[frame], Input.CURSOR_BUSY, Vector2(15, 15))


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_configure_button.call_deferred(node.get_instance_id())


func _configure_button(instance_id: int) -> void:
	var button := instance_from_id(instance_id) as BaseButton
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	if button.mouse_default_cursor_shape in [Control.CURSOR_ARROW, Control.CURSOR_POINTING_HAND]:
		var shape := Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
		if button.mouse_default_cursor_shape != shape:
			button.mouse_default_cursor_shape = shape


func _process(_delta: float) -> void:
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered is BaseButton:
		_configure_button(hovered.get_instance_id())
	if Input.get_current_cursor_shape() == Input.CURSOR_BUSY:
		_set_clock_frame(int(Time.get_ticks_msec() / CLOCK_STEP_MS) % CLOCK_FRAMES)
	elif _clock_frame != 0:
		_set_clock_frame(0)


func _exit_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_CAN_DROP,
			Input.CURSOR_DRAG, Input.CURSOR_FORBIDDEN, Input.CURSOR_BUSY]:
		Input.set_custom_mouse_cursor(null, shape)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
