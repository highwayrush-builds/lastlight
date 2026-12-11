shader_type canvas_item;

uniform float flicker = 1.0;
uniform vec2 glow_center = vec2(0.5, 0.60);
uniform vec3 glow_color : source_color = vec3(1.0, 0.55, 0.18);
uniform vec3 top_color : source_color = vec3(0.05, 0.07, 0.12);
uniform vec3 bottom_color : source_color = vec3(0.01, 0.01, 0.02);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_color, bottom_color, uv.y);
	float d = distance(uv, glow_center);
	float glow = smoothstep(0.60, 0.0, d) * flicker;
	col += glow_color * glow * 0.55;
	float g = hash(floor(uv * vec2(640.0, 360.0)) + floor(TIME * 8.0));
	col += (g - 0.5) * 0.02;
	float v = smoothstep(0.95, 0.25, distance(uv, vec2(0.5)));
	col *= mix(0.55, 1.0, v);
	COLOR = vec4(col, 1.0);
}
