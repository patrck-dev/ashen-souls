extends ColorRect

signal closed
signal progress_reset_requested

var progress_reset_enabled := false

const Reveal := preload("res://scripts/ui/cinematic_reveal.gd")
const ModalFocus := preload("res://scripts/ui/modal_focus.gd")

@export_range(0.0, 0.5, 0.01, "suffix:s") var reveal_duration := 0.16

@onready var _manager: AshenSettings = $"/root/SettingsManager"
@onready var _pages: Control = %Pages
@onready var _modes: OptionButton = %DisplayMode
@onready var _resolutions: OptionButton = %Resolution
@onready var _languages: OptionButton = %Language
@onready var _resolution_hint: Label = %ResolutionHint
@onready var _actions: Control = %Actions
@onready var _apply_button: Button = %Apply
@onready var _confirmation: Control = %Confirmation
@onready var _countdown: Label = %Countdown
@onready var _notice: Label = %Notice

var _reveal: Tween
var _choices: Array[Vector2i] = []
var _offered_locales: Array[String] = []
var _mode: int
var _resolution: Vector2i
var _native_size := Vector2i.ZERO
var _area := Rect2i()
var _window_size := Vector2i.ZERO
var _window_mode: Window.Mode
var _displayed_seconds := -1


func _ready() -> void:
	set_process(false)
	_modes.add_item("UI_WINDOWED", AshenSettings.DisplayMode.WINDOWED)
	_modes.add_item("UI_BORDERLESS", AshenSettings.DisplayMode.BORDERLESS)
	_modes.add_item("UI_FULLSCREEN", AshenSettings.DisplayMode.FULLSCREEN)
	var full_catalog := _manager.uses_game_preferences() or SoulContractProfile.has_isolated_root()
	var catalog_size := AshenSettings.LOCALES.size() if full_catalog else 2
	_offered_locales.assign(AshenSettings.LOCALES.slice(0, catalog_size))
	for index in catalog_size:
		_languages.add_item(AshenSettings.LANGUAGE_NAMES[index])
	_modes.item_selected.connect(_select_mode)
	_resolutions.item_selected.connect(_select_resolution)
	_languages.item_selected.connect(_select_language)
	_apply_button.pressed.connect(_apply)
	%RestoreDefaults.pressed.connect(_restore_defaults)
	%Back.pressed.connect(_back)
	%ExitGame.pressed.connect(func() -> void: get_tree().quit())
	%ResetProgress.pressed.connect(_confirm_progress_reset)
	%CancelReset.pressed.connect(_cancel_progress_reset)
	%ConfirmReset.pressed.connect(_request_progress_reset)
	%Keep.pressed.connect(_manager.confirm_preview)
	%Revert.pressed.connect(func() -> void: _manager.revert_preview())
	_manager.preview_finished.connect(_preview_finished)


func open(from_pause: bool) -> void:
	color = Color(0.024, 0.018, 0.023, 0.72 if from_pause else 0.86)
	_notice.hide()
	%ResetConfirmation.hide()
	_pages.show()
	_actions.show()
	%ProgressRow.visible = _manager.uses_game_preferences()
	%ExitGame.visible = _manager.uses_game_preferences() and not from_pause
	%ResetProgress.disabled = from_pause or not progress_reset_enabled
	%ResetProgress.tooltip_text = "" if not %ResetProgress.disabled else "UI_RESET_PROGRESS_UNAVAILABLE"
	_languages.select(maxi(0, _offered_locales.find(AshenSettings.supported_locale(TranslationServer.get_locale()))))
	show()
	_load_current()
	if _reveal != null:
		_reveal.kill()
	_reveal = Reveal.play($Center/Frame, reveal_duration, 0.55)
	set_process(true)
	if _manager.native_window_available:
		_modes.grab_focus()
	else:
		_notice.text = "UI_DISPLAY_STANDALONE"
		_notice.show()
		_languages.grab_focus()


func _process(_delta: float) -> void:
	if %ResetConfirmation.visible:
		return
	if _manager.preview_active():
		var seconds := _manager.seconds_left()
		if seconds != _displayed_seconds:
			_displayed_seconds = seconds
			_countdown.text = tr("UI_DISPLAY_COUNTDOWN").format({"seconds": seconds})
		return
	var monitor_changed := _native_size != _manager.monitor_resolution() \
		or _area != _manager.windowed_area()
	if not monitor_changed and _window_size == get_window().size and _window_mode == get_window().mode:
		return
	if _mode == _manager.current_mode() and _resolution == _window_size:
		_load_current()
	else:
		_refresh()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.keycode == KEY_F11:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _load_current() -> void:
	_mode = _manager.current_mode()
	_resolution = get_window().size if _mode == AshenSettings.DisplayMode.WINDOWED \
		else _manager.monitor_resolution()
	_refresh()


func _refresh() -> void:
	_native_size = _manager.monitor_resolution()
	_area = _manager.windowed_area()
	_window_size = get_window().size
	_window_mode = get_window().mode
	var windowed := _mode == AshenSettings.DisplayMode.WINDOWED
	var live_window_size := _window_size if _manager.current_mode() == AshenSettings.DisplayMode.WINDOWED \
		else Vector2i.ZERO
	if windowed:
		_choices = _manager.windowed_resolutions(_area, _native_size, live_window_size)
	else:
		_choices.clear()
		_choices.append(_native_size)
	var show_current := windowed and _resolution == live_window_size \
		and live_window_size != Vector2i.ZERO and live_window_size not in _choices
	if not show_current and not _choices.is_empty() and _resolution not in _choices:
		_resolution = _choices[0]
	_modes.select(_modes.get_item_index(_mode))
	_modes.disabled = not _manager.native_window_available
	_modes.set_item_disabled(_modes.get_item_index(AshenSettings.DisplayMode.FULLSCREEN), not _manager.exclusive_available())
	_resolutions.clear()
	for choice in _choices:
		_resolutions.add_item("%d × %d" % [choice.x, choice.y])
	var selected := _choices.find(_resolution)
	if show_current:
		selected = _resolutions.item_count
		_resolutions.add_item(tr("UI_DISPLAY_CURRENT").format({"width": live_window_size.x, "height": live_window_size.y}))
		_resolutions.set_item_disabled(selected, true)
	_resolutions.select(selected)
	_resolutions.disabled = not _manager.native_window_available or not windowed or _choices.is_empty()
	%RestoreDefaults.disabled = not _manager.native_window_available
	_resolution_hint.visible = not windowed
	_update_apply()


func _select_mode(index: int) -> void:
	_mode = _modes.get_item_id(index)
	if _mode != AshenSettings.DisplayMode.WINDOWED:
		_resolution = _manager.monitor_resolution()
	else:
		_resolution = get_window().size if _manager.current_mode() == _mode else Vector2i.ZERO
	_refresh()


func _select_resolution(index: int) -> void:
	_resolution = _choices[index]
	_update_apply()


func _select_language(index: int) -> void:
	if not _manager.select_locale(_offered_locales[index]):
		_languages.select(maxi(0, _offered_locales.find(_manager.current_locale())))
		_notice.text = "UI_SETTINGS_SAVE_FAILED"
		_notice.show()
	else:
		_notice.hide()


func _update_apply() -> void:
	_apply_button.disabled = not _manager.native_window_available or _choices.is_empty() \
		or not _manager.window_change_pending(_mode, _resolution)
	ModalFocus.cycle([_modes, _resolutions, _languages, %ResetProgress, %ExitGame, %Back, %RestoreDefaults, _apply_button])


func _restore_defaults() -> void:
	_notice.hide()
	_mode = AshenSettings.DisplayMode.BORDERLESS
	_resolution = _manager.monitor_resolution()
	_refresh()


func _apply() -> void:
	if not _manager.begin_preview(_mode, _resolution):
		_notice.text = "UI_DISPLAY_UNAVAILABLE"
		_notice.show()
		_refresh()
		return
	_notice.hide()
	_pages.hide()
	_actions.hide()
	_confirmation.show()
	ModalFocus.cycle([%Revert, %Keep])
	_displayed_seconds = -1
	_process(0.0)
	%Revert.grab_focus()


func _preview_finished(message: String) -> void:
	if not visible:
		return
	_confirmation.hide()
	_pages.show()
	_actions.show()
	if message.is_empty():
		_notice.hide()
	else:
		_notice.text = message
		_notice.show()
	_load_current()
	if _modes.disabled:
		_languages.grab_focus()
	else:
		_modes.grab_focus()


func _confirm_progress_reset() -> void:
	if not progress_reset_enabled or %ResetProgress.disabled or _manager.preview_active():
		return
	_notice.hide()
	_pages.hide()
	_actions.hide()
	%ResetConfirmation.show()
	ModalFocus.cycle([%CancelReset, %ConfirmReset])
	%CancelReset.grab_focus()


func _cancel_progress_reset() -> void:
	%ResetConfirmation.hide()
	_pages.show()
	_actions.show()
	_load_current()
	%ResetProgress.grab_focus()


func _request_progress_reset() -> void:
	if %ResetConfirmation.visible and progress_reset_enabled:
		progress_reset_requested.emit()


func finish_progress_reset(success: bool) -> void:
	if success:
		%ResetConfirmation.hide()
		hide()
		set_process(false)
	else:
		_cancel_progress_reset()
		_notice.text = "UI_RESET_PROGRESS_FAILED"
		_notice.show()


func _back() -> void:
	if %ResetConfirmation.visible:
		_cancel_progress_reset()
		return
	if _manager.preview_active():
		_manager.revert_preview()
		return
	_load_current()
	hide()
	set_process(false)
	closed.emit()


func _exit_tree() -> void:
	if visible and _manager.preview_active():
		_manager.preview_finished.disconnect(_preview_finished)
		_manager.revert_preview()
