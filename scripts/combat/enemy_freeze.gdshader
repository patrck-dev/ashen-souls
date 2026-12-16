shader_type canvas_item;
render_mode unshaded;

uniform vec4 ice_color : source_color = vec4(0.557, 0.847, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	float brightness = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = mix(COLOR.rgb, ice_color.rgb * (0.33 + 0.67 * brightness), strength);
}
