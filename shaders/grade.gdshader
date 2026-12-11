shader_type canvas_item;
render_mode blend_mul;
// Multiply vignette only: no screen texture, so no framebuffer readback and no
// cost on a CPU rasteriser. The cool-shadow grade lives in the environment.

uniform float strength = 0.55;
uniform float inner = 0.34;
uniform float outer = 0.92;

void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(inner, outer, length(d) * 1.45);
	float k = mix(1.0 - strength, 1.0, 1.0 - v);
	COLOR = vec4(vec3(k), 1.0);
}
