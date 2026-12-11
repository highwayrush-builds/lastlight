shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Fresnel rim so the silhouette separates from the dark without a second light.
// Costs one extra term in the fragment shader, no shadow pass, works in the
// GL Compatibility renderer.

uniform vec3 base_color : source_color = vec3(0.105, 0.102, 0.098);
uniform vec3 rim_color : source_color = vec3(0.62, 0.74, 0.95);
uniform float rim_power = 3.4;
uniform float rim_strength = 1.15;
uniform float grime = 0.35;

void fragment() {
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = base_color * (1.0 - grime * 0.25);
	ROUGHNESS = 0.93;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	EMISSION = rim_color * fres * rim_strength + base_color * 0.55;
}
