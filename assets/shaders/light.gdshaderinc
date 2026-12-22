// The one light of the game (bible LT-1..LT-8): warm key from the front left, cool fill, pale rim from behind, and air
// that pales far things. Worked out in fragment(), not light(): Godot skips light() when force_vertex_shading is on, and
// that is the default on phones (docs.godotengine.org 4.7, spatial shaders, "Light built-ins", read 2026-12-21). This
// way the iPhone looks the same as the Mac, and it costs no light pass.
uniform vec3 sun_dir = vec3(-0.396, 0.788, 0.472);  // LT-1: towards the sun, world space
uniform vec3 sun_col = vec3(0.64, 0.55, 0.35);
uniform vec3 sky_col = vec3(0.38, 0.47, 0.68);  // LT-2
uniform vec3 sea_col = vec3(0.24, 0.40, 0.62);
uniform vec3 rim_dir = vec3(0.35, 0.30, -0.89);  // LT-3
uniform vec3 rim_col = vec3(0.80, 0.95, 1.00);
uniform float rim = 1.0;
uniform float gloss = 0.22;
const vec3 AIR_COL = vec3(0.60, 0.88, 0.98);  // LT-8

// Far things pale: metres from the camera, colour in linear light.
vec3 airy(vec3 c, float far) {
	return mix(c, AIR_COL, smoothstep(31.0, 47.0, far) * 0.34);
}

// c: surface colour. n, v: normal and direction to the camera, view space. wet: 0 cloth, hair and sand, 0.5 rubber and
// skin just out of the sea, near 1 eyes and glass; it widens and sharpens the highlight. flesh: 1 for skin, whose shadows
// stay warm because light bleeds through it (LT-5 is about shadows cast on things, this is the turned side of a cheek).
vec3 shaded(vec3 c, vec3 n, vec3 v, mat4 view, float far, float wet, float flesh) {
	vec3 l = normalize((view * vec4(sun_dir, 0.0)).xyz);
	vec3 r = normalize((view * vec4(rim_dir, 0.0)).xyz);
	vec3 up = (view * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sun = smoothstep(-0.40, 0.82, dot(n, l));  // the light wraps round: no hard dark side
	vec3 light = mix(sea_col, sky_col, dot(n, up) * 0.5 + 0.5);
	light *= mix(vec3(1.0), vec3(1.34, 0.98, 0.80), flesh);
	light += sun_col * sun;
	light.r += flesh * sun * (1.0 - sun) * 0.34;  // the red edge where light turns to shadow
	float face = clamp(dot(n, v), 0.0, 1.0);
	float back = pow(1.0 - face, 1.6) * smoothstep(-0.05, 0.65, dot(n, r)) * rim * (0.72 + 0.56 * wet);
	float h = clamp(dot(n, normalize(l + v)), 0.0, 1.0);
	float glint = smoothstep(0.984 - 0.012 * wet, 0.990 + 0.004 * wet, h) * wet * 0.62;  // the sun itself, crisp
	float sheen = pow(h, 20.0) * wet * 0.20;  // and the soft bloom round it
	return airy(c * light + (c * 0.6 + 0.4) * rim_col * back + (c * 0.55 + 0.45) * (glint + sheen) * gloss * 4.5 * sun, far);
}

vec3 lit(vec3 c, vec3 n, vec3 v, mat4 view, float far) {
	return shaded(c, n, v, view, far, 0.4, 0.0);
}

// Vertex alpha says how wet; meshes made without it read 1.
float wetness(float a) {
	return a > 0.992 ? 0.4 : a;
}
