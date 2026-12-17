class_name SanctuaryLoading
extends Control

var _paths: Array[String] = []
var _requested: Array[String] = []
var _resources: Dictionary[String, Resource] = {}


func begin(paths: Array[String]) -> void:
	_paths = paths
	for path in _paths:
		if ResourceLoader.has_cached(path):
			_resources[path] = ResourceLoader.get_cached_ref(path)
		elif ResourceLoader.load_threaded_request(path) == OK:
			_requested.append(path)


func poll() -> int:
	var progress := float(_resources.size())
	var pending := false
	for path in _requested.duplicate():
		var sample: Array = []
		match ResourceLoader.load_threaded_get_status(path, sample):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				pending = true
				if not sample.is_empty():
					progress += float(sample[0])
			ResourceLoader.THREAD_LOAD_LOADED:
				_resources[path] = ResourceLoader.load_threaded_get(path)
				progress += 1.0
				_requested.erase(path)
			_:
				_requested.erase(path)
	# The final step is the main-thread interface preparation.
	%Progress.indeterminate = false
	%Progress.value = progress / float(_paths.size() + 1)
	if pending:
		return ResourceLoader.THREAD_LOAD_IN_PROGRESS
	if _resources.size() != _paths.size() or _resources.values().has(null):
		return ResourceLoader.THREAD_LOAD_FAILED
	return ResourceLoader.THREAD_LOAD_LOADED


func take_resources() -> Array[Resource]:
	var ordered: Array[Resource] = []
	for path in _paths:
		ordered.append(_resources[path])
	_resources.clear()
	return ordered


func finish() -> void:
	%Progress.value = 1.0
