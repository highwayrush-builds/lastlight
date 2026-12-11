shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Real ground: a CC0 scan (ambientCG Ground037, CC0 1.0) sampled at two world
// scales so the tiling does not read, with its normal and roughness maps.

uniform sampler2D tex_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rough : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 0.17;
uniform float scale_b = 0.048;
uniform vec3 tint : source_color = vec3(0.42, 0.36, 0.29);
uniform float normal_strength = 1.15;

// the lamp pool, moved here from the additive overlay plane so that the pool is
// a lit surface and the monster's own shadow lands in it
uniform vec2 lamp_xz = vec2(0.0, 0.0);
uniform float lamp_r = 6.0;
uniform float lamp_intensity = 1.0;
uniform float lamp_flicker = 1.0;
uniform vec3 lamp_tint : source_color = vec3(1.0, 0.62, 0.25);
uniform float lamp_gain = 1.0;

varying vec3 wpos;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 uva = p * scale_a;
	vec2 uvb = p * scale_b;

	vec3 ca = texture(tex_color, uva).rgb;
	vec3 cb = texture(tex_color, uvb).rgb;
	vec3 col = ca * cb * 2.35;
	col *= tint;

	// damp patches and a broad drift so the field is not one flat colour
	float damp = smoothstep(0.62, 0.92, vnoise(p * 0.21 + 5.0));
	col *= 1.0 - damp * 0.42;
	float broad = vnoise(p * 0.09) * 0.6 + vnoise(p * 0.31) * 0.4;
	col *= 0.74 + broad * 0.52;

	float rough = texture(tex_rough, uvb).r;
	ROUGHNESS = clamp(rough * 0.92 + 0.10 + damp * 0.12, 0.35, 1.0);

	vec3 na = texture(tex_normal, uva).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3(na.xy * normal_strength, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;

	// same falloff the ring plane used, in world space around the lamp
	vec2 lp = (p - lamp_xz) / max(lamp_r, 0.001);
	float ld = length(lp);
	float core = 1.0 - smoothstep(0.45, 0.95, ld);
	float halo = 1.0 - smoothstep(0.0, 1.0, ld);
	float ln = vnoise(lp * 3.5 + vec2(TIME * 0.05, TIME * 0.035));
	float la = (core * 0.9 + halo * 0.30) * (0.82 + ln * 0.35) * lamp_flicker * lamp_intensity;
	la *= 1.0 - smoothstep(0.55, 1.0, ld);

	ALBEDO = col;
	METALLIC = 0.0;
	SPECULAR = 0.28;
	EMISSION = lamp_tint * la * lamp_gain;
}
