shader_type spatial;
// A cheap contact shadow. The light pool on the ground is an additive,
// unshaded overlay (light_ring.gdshader), so a real cast shadow lands under
// it and is washed out. This darkens the pool right where the body meets the
// floor, which is what tells the eye the figure is standing on it.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform float strength = 0.75;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = length(uv);
	float a = (1.0 - smoothstep(0.05, 1.0, d)) * strength;
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
