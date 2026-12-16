shader_type canvas_item;

uniform vec4 source_bounds = vec4(0.0, 0.0, 1.0, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec2 pixel_grid_uv(vec2 uv, vec2 texel_size, vec2 footprint) {
	vec2 grid = uv / texel_size - 0.5;
	vec2 transition = clamp(footprint, vec2(0.001), vec2(1.0));
	vec2 blend = clamp((fract(grid) - 0.5) / transition + 0.5, 0.0, 1.0);
	vec2 snapped_uv = (floor(grid) + blend + 0.5) * texel_size;
	// Keep linear samples inside the current image, including for AtlasTexture regions.
	vec2 inset = 0.5 * texel_size;
	return clamp(snapped_uv, source_bounds.xy + inset, source_bounds.zw - inset);
}

void fragment() {
	vec2 footprint = fwidth(UV) / TEXTURE_PIXEL_SIZE;
	vec4 pixel;
	if (max(footprint.x, footprint.y) <= 1.0) {
		// Keep texel interiors sharp; only transitions span one screen pixel.
		pixel = texture(TEXTURE, pixel_grid_uv(UV, TEXTURE_PIXEL_SIZE, footprint));
	} else {
		// Tiny category icons may cover several texels per screen pixel.
		vec2 offset = fwidth(UV) * 0.25;
		vec2 quarter_footprint = footprint * 0.5;
		pixel = (
			texture(TEXTURE, pixel_grid_uv(UV + vec2(-offset.x, -offset.y), TEXTURE_PIXEL_SIZE, quarter_footprint))
			+ texture(TEXTURE, pixel_grid_uv(UV + vec2(offset.x, -offset.y), TEXTURE_PIXEL_SIZE, quarter_footprint))
			+ texture(TEXTURE, pixel_grid_uv(UV + vec2(-offset.x, offset.y), TEXTURE_PIXEL_SIZE, quarter_footprint))
			+ texture(TEXTURE, pixel_grid_uv(UV + vec2(offset.x, offset.y), TEXTURE_PIXEL_SIZE, quarter_footprint))
		) * 0.25;
	}
	COLOR = tint * pixel;
}
