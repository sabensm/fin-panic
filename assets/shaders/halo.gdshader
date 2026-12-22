shader_type spatial;
// The lighthouse lamp's soft painted halo (bible LT-10: no glow pass). Always faces the camera, breathes slowly.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.965, 0.784);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= 1.0 + 0.06 * sin(TIME * 1.6);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = tint;
	ALPHA = 0.55 * pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
}
