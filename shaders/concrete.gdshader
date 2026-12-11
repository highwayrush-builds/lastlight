shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.30, 0.295, 0.275);
uniform vec3 dark : source_color = vec3(0.16, 0.155, 0.145);
uniform float stain_strength = 0.55;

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
	float n1 = vnoise(lpos.xz * 2.2 + lpos.y * 1.4);
	float n2 = vnoise(lpos.xy * 7.0 + lpos.z * 5.0);
	float grit = vnoise(lpos.xz * 40.0);

	// vertical water stains running down the face
	float stain = smoothstep(0.45, 0.95, vnoise(vec2(lpos.x * 5.5, lpos.y * 0.45))) * stain_strength;

	vec3 col = mix(dark, base, clamp(n1 * 0.6 + n2 * 0.4, 0.0, 1.0));
	col *= 1.0 - stain * 0.45;
	col *= 0.9 + grit * 0.2;

	// chipped edges reveal darker aggregate
	float chip = smoothstep(0.88, 1.0, n2 * 0.5 + grit * 0.5);
	col = mix(col, dark * 0.7, chip * 0.5);

	ALBEDO = col;
	ROUGHNESS = clamp(0.92 - stain * 0.12, 0.55, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.22;
	NORMAL_MAP = normalize(vec3((n2 - 0.5) * 0.3, (grit - 0.5) * 0.22, 1.0)) * 0.5 + 0.5;
}
