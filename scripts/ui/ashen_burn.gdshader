shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.88;
uniform vec2 face_size = vec2(272.0, 408.0);
uniform vec4 burn_red : source_color;
uniform vec4 burn_orange : source_color;
uniform vec4 burn_gold : source_color;

float noise(vec2 cell) {
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec4 face = COLOR;
	vec2 pixel = floor(UV * face_size);
	vec2 grid = floor(pixel / 3.0);
	float roughness = sin(grid.x * 0.19) * 0.024;
	roughness += (noise(floor(grid / 4.0)) - 0.5) * 0.075;
	roughness += (noise(grid) - 0.5) * 0.032;
	float distance = (pixel.y / face_size.y) + roughness - mix(-0.12, 1.11, progress);
	float ember = 1.0 - smoothstep(0.0, 0.028, distance);
	vec3 heat = mix(burn_red.rgb, burn_orange.rgb, smoothstep(0.35, 0.82, ember));
	heat = mix(heat, burn_gold.rgb, smoothstep(0.78, 1.0, ember) * noise(grid + 67.0));
	COLOR = vec4(mix(face.rgb, heat, ember * intensity), face.a * step(0.0, distance));
}
