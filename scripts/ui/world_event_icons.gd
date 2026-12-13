extends RefCounted

static var _textures: Dictionary[StringName, Texture2D] = {}


static func get_icon(id: StringName) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var path := "res://assets/runtime/ui/world-events/%s.png" % id.replace("_", "-")
	var texture: Texture2D
	if ResourceLoader.exists(path, "Texture2D"):
		texture = load(path)
	elif FileAccess.file_exists(path):
		var pixels := Image.load_from_file(path)
		if pixels != null and not pixels.is_empty():
			texture = ImageTexture.create_from_image(pixels)
	_textures[id] = texture
	return texture
