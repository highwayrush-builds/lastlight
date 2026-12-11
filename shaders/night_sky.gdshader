shader_type sky;

uniform vec3 zenith : source_color = vec3(0.008, 0.014, 0.035);
uniform vec3 horizon : source_color = vec3(0.055, 0.075, 0.125);
uniform vec3 ground_haze : source_color = vec3(0.02, 0.022, 0.028);
uniform vec3 moon_dir = vec3(0.35, 0.42, 0.84);
uniform float star_threshold = 0.9965;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);

	vec3 col = mix(horizon, zenith, pow(h, 0.55));
	col = mix(ground_haze, col, smoothstep(-0.06, 0.10, d.y));

	// stars
	vec3 sp = d * 190.0;
	vec3 cell = floor(sp);
	float r = hash31(cell);
	if (r > star_threshold) {
		vec3 c = cell + 0.5;
		float dist = length(sp - c);
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.7 + hash31(cell + 3.1) * 12.0);
		float bright = smoothstep(0.55, 0.0, dist) * (0.35 + 0.65 * hash31(cell + 11.0)) * twinkle;
		col += vec3(0.80, 0.86, 1.0) * bright * smoothstep(0.02, 0.35, d.y);
	}

	// moon disc and halo
	float m = max(dot(d, normalize(moon_dir)), 0.0);
	col += vec3(0.62, 0.70, 0.92) * pow(m, 340.0) * 3.0;
	col += vec3(0.16, 0.20, 0.34) * pow(m, 14.0) * 0.55;

	COLOR = col;
}
