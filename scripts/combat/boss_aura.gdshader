shader_type canvas_item;

uniform vec4 aura_color : source_color = vec4(0.92, 0.08, 0.15, 1.0);
uniform float intensity = 0.70;
uniform float thickness_px = 5.0;
uniform float pulse_speed = 0.65;
uniform float pulse_amplitude = 0.12;
uniform vec2 frame_origin;
uniform vec2 frame_fraction = vec2(1.0);
uniform vec2 frame_size = vec2(128.0);
uniform vec2 frame_center;

varying vec4 tint;

void vertex() {
	tint = COLOR;
	vec2 expansion = vec2(1.0) + 2.0 * (thickness_px + 1.0) / frame_size;
	VERTEX = frame_center + (VERTEX - frame_center) * expansion;
	vec2 uv_center = frame_origin + frame_fraction * 0.5;
	UV = uv_center + (UV - uv_center) * expansion;
}

vec4 sprite_sample(sampler2D sheet, vec2 uv, vec2 texel) {
	vec2 frame_end = frame_origin + frame_fraction;
	if (any(lessThan(uv, frame_origin)) || any(greaterThanEqual(uv, frame_end))) {
		return vec4(0.0);
	}
	// A interpolação nunca lê pixels do quadro vizinho.
	return texture(sheet, clamp(uv, frame_origin + 0.5 * texel, frame_end - 0.5 * texel));
}

void fragment() {
	vec4 body = sprite_sample(TEXTURE, UV, TEXTURE_PIXEL_SIZE);
	float halo = 0.0;
	if (body.a < 0.999) {
		float nearby = 0.0;
		for (int i = 0; i < 8; i++) {
			float angle = float(i) * TAU / 8.0;
			vec2 offset = vec2(cos(angle), sin(angle)) * thickness_px * TEXTURE_PIXEL_SIZE;
			nearby += sprite_sample(TEXTURE, UV + offset, TEXTURE_PIXEL_SIZE).a;
		}
		float pulse = 1.0 + sin(TIME * pulse_speed * TAU) * pulse_amplitude;
		halo = clamp(smoothstep(0.0, 0.55, nearby * 0.125) * intensity * pulse * aura_color.a, 0.0, 1.0);
	}
	float outside = halo * (1.0 - body.a);
	float alpha = body.a + outside;
	vec3 rgb = (body.rgb * tint.rgb * body.a + aura_color.rgb * outside) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha * tint.a);
}
