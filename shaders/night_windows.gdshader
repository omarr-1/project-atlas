// Material for imported (Kenney) buildings: the model's own colour texture by day, and at night
// the light-blue glass of that texture glows warm (about two windows in three).
shader_type spatial;

global uniform float night_amount;
uniform sampler2D albedo_tex : source_color, filter_nearest;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.8;
	// Kenney glass is a light-blue gradient (sRGB about 120-145, 160-180, 220-235).
	vec3 sc = pow(c, vec3(1.0 / 2.2));
	float glass = step(0.8, sc.b) * step(0.25, sc.b - sc.r) * step(0.06, sc.g - sc.r);
	float lit = step(0.35, hash(floor(wpos * 0.6)));
	EMISSION = vec3(1.0, 0.72, 0.38) * 1.6 * glass * lit * night_amount;
}
