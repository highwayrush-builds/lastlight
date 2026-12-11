shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Cheap bloom stand-in for the lamp bulb: a camera-facing quad with a radial
// falloff. Additive, no depth write, no extra light, works in Compatibility.

uniform vec4 core : source_color = vec4(1.0, 0.78, 0.45, 1.0);
uniform float strength = 1.15;
uniform float tightness = 2.6;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = length(uv);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), tightness);
	ALBEDO = core.rgb;
	ALPHA = a * strength;
}
