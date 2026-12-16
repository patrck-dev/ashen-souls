shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color = vec4(0.68, 0.46, 0.96, 1.0);
uniform float strength = 0.0;
uniform float wash = 0.0;
uniform float chromatic = 0.0;

void fragment() {
	vec2 edge = abs(SCREEN_UV * 2.0 - 1.0);
	float falloff = smoothstep(0.42, 1.18, length(edge));
	vec3 edge_color = tint.rgb * 0.48;
	if (chromatic > 0.0) {
		float split = smoothstep(0.77, 1.02, edge.x + chromatic)
			- smoothstep(0.77, 1.02, edge.x - chromatic);
		edge_color += split * (SCREEN_UV.x > 0.5 ? vec3(0.72, 0.04, 0.14) : vec3(0.16, 0.04, 0.72));
	}
	float edge_alpha = strength * falloff;
	float wash_alpha = wash * 0.6;
	float total_alpha = edge_alpha + wash_alpha * (1.0 - edge_alpha);
	vec3 ink = (edge_color * edge_alpha + vec3(0.26) * wash_alpha * (1.0 - edge_alpha)) / max(total_alpha, 0.001);
	COLOR = vec4(ink, total_alpha);
}
