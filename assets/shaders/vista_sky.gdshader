shader_type spatial;
// The painted sky round a title screen (scripts/view/postcard.gd): a dome that travels with the camera, the same fat
// flat-bottomed clouds as the ending's (sky.gdshader), and a low sun for the late beaches.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 low : source_color = vec3(0.84, 0.96, 0.98);
uniform vec3 mid : source_color = vec3(0.62, 0.87, 0.97);  // a third of the way up
uniform vec3 high : source_color = vec3(0.298, 0.718, 0.945);
uniform vec3 shade : source_color = vec3(0.741, 0.890, 0.969);
uniform vec3 cloud_top : source_color = vec3(1.0);
uniform vec3 clouds[8];  // degrees right of the middle, degrees up, size
uniform int cloud_count = 0;
uniform vec3 sun_at = vec3(0.0, 0.0, 0.0);  // degrees right, degrees up, radius (0 = not in the picture)
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.75);

varying vec3 dir;

void vertex() { dir = VERTEX; }

// A cloud at c, s across, round tops on a flat base: x = degrees inside it, y = 0 at its base .. 1 at its top.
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
	vec3 d = normalize(dir);
	vec2 p = degrees(vec2(atan(-d.x, d.z), asin(clamp(d.y, -1.0, 1.0))));  // the title camera looks along +Z: its right is -X
	vec3 c = mix(mix(low, mid, smoothstep(-1.0, 14.0, p.y)), high, smoothstep(7.0, 40.0, p.y));
	if (sun_at.z > 0.0) {
		float r = length((p - sun_at.xy) * vec2(cos(radians(sun_at.y)), 1.0));
		c = mix(c, sun_tint, exp(-r / (sun_at.z * 3.5)) * 0.75);
		c = mix(c, mix(sun_tint, vec3(1.0), 0.75), smoothstep(sun_at.z + 0.12, sun_at.z - 0.12, r));
	}
	float x = p.x + sin(TIME * 0.02) * 6.0;
	for (int i = 0; i < cloud_count; i++) {
		vec2 k = cloud(vec2(x, p.y), clouds[i].xy, clouds[i].z);
		c = mix(c, mix(shade, cloud_top, smoothstep(0.05, 0.40, k.y + 0.05 * sin(x * 1.3))), smoothstep(-0.05, 0.05, k.x));
	}
	ALBEDO = c;
}
