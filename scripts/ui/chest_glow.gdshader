shader_type canvas_item;
render_mode blend_add;

// Local, procedural amber halo and rays; no particles or viewport capture.
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x + 0.00001);
	float falloff = 1.0 - smoothstep(0.08, 0.98, r);
	float rays = pow(max(0.0, cos(angle * 8.0 + 0.3)), 12.0) * falloff;
	float core = 1.0 - smoothstep(0.0, 0.40, r);
	float a = clamp(falloff * falloff * 0.42 + rays * 0.42 + core * 0.35, 0.0, 1.0);
	vec3 tint = mix(vec3(1.0, 0.55, 0.18), vec3(1.0, 0.96, 0.82), core);
	COLOR = vec4(tint, a * COLOR.a);
}
