class_name SanctuaryLoading
extends Control

signal loaded(scene: PackedScene)
signal failed

var _path: String
var _progress: Array = []


func _ready() -> void:
	set_process(false)


func begin(path: String) -> void:
	_path = path
	var error := ResourceLoader.load_threaded_request(path, "PackedScene")
	if error != OK:
		failed.emit()
		return
	_update_load()
	if is_processing():
		show()


func _process(_delta: float) -> void:
	_update_load()


func _update_load() -> void:
	var state := ResourceLoader.load_threaded_get_status(_path, _progress)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		set_process(true)
		%Progress.indeterminate = _progress.is_empty()
		if not _progress.is_empty():
			%Progress.value = float(_progress[0])
		return
	set_process(false)
	hide()
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
		if scene != null:
			loaded.emit(scene)
			return
	failed.emit()
