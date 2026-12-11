shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 metal_color : source_color = vec3(0.145, 0.155, 0.165);
uniform vec3 rust_color : source_color = vec3(0.30, 0.115, 0.045);
uniform vec3 grime_color : source_color = vec3(0.055, 0.05, 0.045);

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
	float n1 = vnoise(lpos.xz * 3.4 + lpos.y * 2.0);
	float n2 = vnoise(lpos.xy * 9.0 + lpos.z * 7.0);
	float n3 = vnoise(lpos.zy * 26.0);

	float rust = smoothstep(0.42, 0.74, n1 * 0.62 + n2 * 0.28 + n3 * 0.10);
	float grime = smoothstep(0.55, 0.9, n2 * 0.7 + n3 * 0.3) * 0.6;

	vec3 col = mix(metal_color, rust_color, rust);
	col = mix(col, grime_color, grime * (1.0 - rust * 0.6));

	// worn horizontal banding so the housing reads as built, not noise
	float band = smoothstep(0.45, 0.5, fract(lpos.y * 6.0)) - smoothstep(0.5, 0.55, fract(lpos.y * 6.0));
	col *= 1.0 - band * 0.25;

	ALBEDO = col;
	METALLIC = mix(0.88, 0.08, rust);
	ROUGHNESS = clamp(mix(0.28, 0.95, rust) + grime * 0.1, 0.1, 1.0);
	SPECULAR = 0.4;
	NORMAL_MAP = normalize(vec3((n2 - 0.5) * 0.35 * rust, (n3 - 0.5) * 0.3 * rust, 1.0)) * 0.5 + 0.5;
}
