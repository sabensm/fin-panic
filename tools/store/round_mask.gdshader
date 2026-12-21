shader_type canvas_item;
// Rounds the corners of a screen in a framed screenshot (one pass, no clip_children).
uniform vec2 size = vec2(100.0, 200.0);
uniform float radius = 40.0;

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 q = abs(p) - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR = texture(TEXTURE, UV) * COLOR;
	COLOR.a *= clamp(0.5 - d, 0.0, 1.0);
}
