extends RefCounted

static var _cache: Dictionary[Texture2D, Texture2D] = {}


static func clear_cache() -> void:
	_cache.clear()


static func shade(texture: Texture2D) -> Texture2D:
	if _cache.has(texture):
		return _cache[texture]
	var image := texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a
			image.set_pixel(x, y, Color(0.30, 0.28, 0.26, alpha))
	var shaded := ImageTexture.create_from_image(image)
	_cache[texture] = shaded
	return shaded
