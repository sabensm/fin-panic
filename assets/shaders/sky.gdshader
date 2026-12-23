shader_type spatial;
// The sky behind the ending (scripts/view/finale.gd): a pale horizon, a clear blue top and a few fat flat-bottomed clouds.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 low : source_color = vec3(0.804, 0.953, 0.984);
uniform vec3 high : source_color = vec3(0.298, 0.718, 0.945);
uniform vec3 shade : source_color = vec3(0.741, 0.890, 0.969);

// A cloud at c, s across, round tops on a flat base: x = metres inside it, y = 0 at its base .. 1 at its top.
vec2 cloud(vec2 p, vec2 c, float s) {
	p = (p - c) / s;
	float d = length(p) - 0.30;
	d = min(d, length(p - vec2(0.32, -0.06)) - 0.22);
	d = min(d, length(p - vec2(-0.34, -0.08)) - 0.20);
	d = min(d, length(p - vec2(0.58, -0.15)) - 0.12);
	d = min(d, length(p - vec2(-0.58, -0.15)) - 0.13);
	return vec2(-max(d, -0.26 - p.y) * s, (p.y + 0.26) / 0.56);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(130.0, -90.0);  // metres; the horizon is near -41
	float h = p.y + 41.0;
	vec3 c = mix(low, high, smoothstep(0.0, 42.0, h));
	float x = p.x + TIME * 0.5;
	const vec3 at[6] = vec3[](vec3(-14.0, -30.0, 13.0), vec3(12.0, -22.0, 17.0), vec3(-10.0, -10.0, 12.0), vec3(38.0, -31.0, 14.0),
		vec3(-42.0, -24.0, 17.0), vec3(9.0, 4.0, 10.0));
	for (int i = 0; i < 6; i++) {
		vec2 k = cloud(vec2(x, p.y), at[i].xy, at[i].z);
		c = mix(c, mix(shade, vec3(1.0), smoothstep(0.05, 0.40, k.y + 0.05 * sin(x * 1.3))), smoothstep(-0.06, 0.06, k.x));
	}
	ALBEDO = c;
}
