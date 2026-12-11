shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.62, 0.25, 1.0);
uniform float intensity = 0.75;
uniform float flicker = 1.0;
uniform float edge_softness = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = length(uv);
	float core = 1.0 - smoothstep(0.45, 0.95, d);
	float halo = 1.0 - smoothstep(0.0, 1.0, d);
	float n = vnoise(UV * 7.0 + vec2(TIME * 0.05, TIME * 0.035));
	float a = (core * 0.9 + halo * 0.30) * (0.82 + n * 0.35) * flicker * intensity;
	a *= 1.0 - smoothstep(1.0 - edge_softness, 1.0, d);
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
