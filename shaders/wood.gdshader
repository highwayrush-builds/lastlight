shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 wood_light : source_color = vec3(0.30, 0.185, 0.098);
uniform vec3 wood_dark : source_color = vec3(0.135, 0.078, 0.042);
uniform float plank_height = 0.22;

varying vec3 lpos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float row = floor(lpos.y / plank_height);
	float fy = fract(lpos.y / plank_height);
	float gap = smoothstep(0.0, 0.07, fy) * smoothstep(1.0, 0.93, fy);

	float grain = vnoise(vec2(lpos.x * 5.0 + row * 17.0, lpos.y * 46.0));
	float streak = vnoise(vec2(lpos.x * 24.0 + row * 3.0, lpos.y * 190.0));
	float knot = smoothstep(0.86, 0.99, vnoise(vec2(lpos.x * 9.0 + row, lpos.y * 9.0)));

	vec3 col = mix(wood_dark, wood_light, clamp(grain * 0.65 + streak * 0.45, 0.0, 1.0));
	col = mix(col, wood_dark * 0.6, knot * 0.7);
	col *= mix(0.35, 1.0, gap);

	ALBEDO = col;
	ROUGHNESS = clamp(0.9 - streak * 0.12, 0.5, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.2;
	NORMAL_MAP = normalize(vec3((grain - 0.5) * 0.22, (streak - 0.5) * 0.14, 1.0)) * 0.5 + 0.5;
}
