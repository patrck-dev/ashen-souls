shader_type canvas_item;

uniform vec2 frame_origin;
uniform vec2 frame_size = vec2(64.0);
uniform float desaturation : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec2 frame_pixel;

void vertex() {
	frame_pixel = VERTEX - frame_origin;
}

float pixel_noise(vec2 cell) {
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec2 cell = floor(frame_pixel);
	float gray = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) * 0.80;
	COLOR.rgb = mix(COLOR.rgb, vec3(gray), desaturation);

	// Usa a geometria do quadro para manter a direção e a grade de pixels em atlas e flips.
	float row = (cell.y + 0.5) / frame_size.y;
	float roughness = (pixel_noise(floor(cell / vec2(4.0, 3.0))) - 0.5) * 0.13;
	roughness += (pixel_noise(cell) - 0.5) * 0.06;
	float front = mix(-0.13, 1.13, dissolve);
	float ahead = row + roughness - front;
	COLOR.a *= step(0.0, ahead);
	float rim = step(0.0, ahead) * (1.0 - smoothstep(0.0, 2.5 / frame_size.y, ahead));
	COLOR.rgb = mix(COLOR.rgb, vec3(0.74, 0.78, 0.83), rim * 0.24 * step(0.001, dissolve));
}
