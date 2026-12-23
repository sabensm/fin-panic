shader_type spatial;
// Foam round something tall standing in the water (scripts/view/finale.gd). The same look as FOAM_SHADER in ocean_view.gd.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float r_in = 0.7;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x);
	float wob = sin(a * 9.0 + TIME * 1.3) * 0.02 + sin(a * 17.0 - TIME * 2.1) * 0.012;
	float edge = r_in + wob;
	float pulse = 0.5 + 0.5 * sin(TIME * 1.6);
	float band = smoothstep(edge - 0.02, edge + 0.01, r) * (1.0 - smoothstep(edge + 0.04 + pulse * 0.05, edge + 0.1 + pulse * 0.08, r));
	float outer = smoothstep(edge + 0.13, edge + 0.16, r) * (1.0 - smoothstep(edge + 0.18, edge + 0.24, r)) * (1.0 - pulse) * 0.6;
	ALBEDO = vec3(1.0);
	ALPHA = clamp(band * 0.85 + outer, 0.0, 1.0);
}
