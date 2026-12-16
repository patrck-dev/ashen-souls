shader_type canvas_item;

uniform sampler2D tower_texture : filter_linear, repeat_disable;
uniform vec4 tower_bounds;
uniform vec2 tower_frame;
uniform vec2 tower_grid = vec2(1.0);

varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 tower_uv = (world_point - tower_bounds.xy) / tower_bounds.zw;
	if (all(greaterThanEqual(tower_uv, vec2(0.0))) && all(lessThanEqual(tower_uv, vec2(1.0)))) {
		COLOR.a *= 1.0 - texture(tower_texture, (tower_uv + tower_frame) / tower_grid).a;
	}
}
