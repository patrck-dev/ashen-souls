extends SceneTree

const PREVIEW := preload("res://scenes/ui/b01_preview.tscn")
const OFFER := preload("res://scripts/ui/b01_offer.gd")

var _failed := false
var _preview: Control


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_preview = PREVIEW.instantiate()
	root.add_child(_preview)
	await process_frame
	await process_frame
	_check_layout()
	await _capture("ashen-souls-a-bronze.png")
	_key(KEY_2)
	await process_frame
	await process_frame
	_check(_button("Ver bronze  [1]") != null, "Tecla 2 deve abrir Ferro.")
	_check_layout()
	await _capture("ashen-souls-b-ferro.png")
	_check_input(0)
	_key(KEY_1)
	await process_frame
	_check(_button("Ver ferro  [2]") != null, "Tecla 1 deve abrir Bronze.")
	await process_frame
	_check_input(1)
	if DisplayServer.get_name() != "headless":
		await _check_resize()
	if not _failed:
		print("GODOT_B01_PREVIEW_OK")
	quit(int(_failed))


func _check_resize() -> void:
	root.size = Vector2i(1500, 850)
	await process_frame
	await process_frame
	_check(root.size == Vector2i(1500, 850), "A janela deve aceitar 1500 × 850.")
	_check(_preview.get_viewport_rect().size == Vector2(1280, 720), "O viewport lógico deve permanecer 1280 × 720.")
	_check_layout()
	_key(KEY_2)
	await process_frame
	await process_frame
	_check_layout()


func _check_layout() -> void:
	var offers := 0
	var viewport := _preview.get_viewport_rect()
	for control: Control in _preview.find_children("*", "Control", true, false):
		if control.get_script() == OFFER:
			offers += 1
		if control is Button or control is Label:
			var bounds := control.get_global_rect()
			_check(viewport.encloses(bounds), "Controle fora do viewport: %s %s" % [control.text, bounds])
	_check(offers == 4, "A prévia deve mostrar quatro slots.")


func _check_input(slot: int) -> void:
	var common_offers: Array[Button] = []
	for button: Button in _preview.find_children("*", "Button", true, false):
		if button.text == "Prévia · 3 moedas":
			common_offers.append(button)
	var rare := _button("Bloqueado · 5 moedas")
	var epic := _button("Bloqueado · 7 moedas")
	_check(common_offers.size() == 2 and rare != null and epic != null, "Botões das ofertas ausentes.")
	if common_offers.size() != 2 or not rare or not epic:
		return
	var common := common_offers[slot]
	_check(rare.disabled and epic.disabled, "Rare e Epic devem aparecer bloqueados.")
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		_check(common.has_theme_stylebox(state, &"Button"), "Estado visual ausente: %s" % state)
	var position := common.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	_check(common.is_hovered(), "O mouse deve alcançar a ação Common.")
	_mouse(position, true)
	_check(common.is_pressed(), "O botão deve mostrar o estado pressionado.")
	_mouse(position, false)
	_check(common.has_focus(), "O botão acionado deve receber foco.")
	_check(_has_label("Oferta Common %02d selecionada para prévia." % (slot + 1)), "Clique deve atualizar a prévia.")
	_check(_has_label("5 / 5") and _has_label("0"), "Exemplos de recursos devem permanecer estáticos.")
	var formation := _button("Ver formação")
	_check(formation != null, "Ação da preparação ausente.")
	if formation:
		var target := formation.get_global_rect().get_center()
		_mouse(target, true)
		_mouse(target, false)
		_check(_has_label("Formação de exemplo"), "Preparação deve revelar a formação ilustrativa.")
		_mouse(target, true)
		_mouse(target, false)
		_check(_has_label("Pacotes reservados  ·  0"), "Preparação deve voltar ao estado inicial.")


func _mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _button(copy: String) -> Button:
	for button: Button in _preview.find_children("*", "Button", true, false):
		if button.text == copy:
			return button
	return null


func _has_label(copy: String) -> bool:
	for label: Label in _preview.find_children("*", "Label", true, false):
		if label.text == copy:
			return true
	return false


func _capture(filename: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-dir":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(args[1].path_join(filename)) == OK, "Falha ao salvar " + filename)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
