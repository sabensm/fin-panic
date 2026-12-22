shader_type spatial;
// The soft shadow of a floating thing (bible LT-5, LT-7): blue, never black.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.031, 0.161, 0.420);
uniform float strength = 0.42;

void fragment() {
	ALBEDO = tint;
	ALPHA = strength * (1.0 - smoothstep(0.25, 1.0, length(UV * 2.0 - 1.0)));
}
