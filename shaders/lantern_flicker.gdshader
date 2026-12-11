shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 tint : source_color = vec4(1.0, 0.70, 0.34, 1.0);
uniform float base_intensity = 0.85;
uniform float flicker_speed = 6.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float t = TIME * flicker_speed;
	float f = 0.84 + 0.10 * sin(t) + 0.05 * sin(t * 2.7 + 1.3) + 0.05 * hash(floor(t));
	ALBEDO = tint.rgb * base_intensity * f;
}
