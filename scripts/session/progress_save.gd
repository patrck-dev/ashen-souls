class_name ProgressSave
extends RefCounted

const VERSION := 3
const TEST_VERSION := 4
const MAX_FILE_BYTES := 65536


static func read_document(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_FILE_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data


static func read(path: String, maximum_version: int = VERSION) -> Dictionary:
	var payload := read_document(path)
	if number(payload.get("version"), maximum_version) < 2:
		return {}
	return payload


static func store(path: String, snapshot: Dictionary, rotate_backup: bool = true,
		validate: Callable = Callable()) -> Error:
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var serialized := JSON.stringify(snapshot, "\t")
	if validate.is_valid() and serialized.to_utf8_buffer().size() > MAX_FILE_BYTES:
		return ERR_INVALID_DATA
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(serialized)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if validate.is_valid() and not validate.call(read(temporary, TEST_VERSION)):
		return ERR_INVALID_DATA
	if rotate_backup and FileAccess.file_exists(path):
		if validate.is_valid():
			if validate.call(read(path, TEST_VERSION)):
				var backup_temporary := temporary + ".bak"
				error = DirAccess.copy_absolute(path, backup_temporary)
				if error == OK and not validate.call(read(backup_temporary, TEST_VERSION)):
					error = ERR_INVALID_DATA
				if error == OK:
					error = DirAccess.rename_absolute(backup_temporary, path + ".bak")
		else:
			error = DirAccess.copy_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temporary, path)


static func restart(path: String, snapshot: Dictionary) -> Error:
	var archive := "%s.reinicio-%d-%d" % [path, int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			var copy_error := DirAccess.copy_absolute(path + suffix, archive + suffix)
			if copy_error != OK:
				return copy_error
	var error := store(path + ".bak", snapshot, false)
	if error != OK:
		return error
	return store(path, snapshot, false)


static func number(value: Variant, maximum: int = 2147483647) -> int:
	if not (value is int or value is float):
		return -1
	var numeric := float(value)
	if not is_finite(numeric) or numeric < 0.0 or numeric > maximum or floor(numeric) != numeric:
		return -1
	return int(numeric)
