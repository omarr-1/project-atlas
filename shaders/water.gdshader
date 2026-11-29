shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// River water: shape comes from the city map texture (smooth edges), animated ripples, Fresnel colour.

uniform sampler2D map_linear : filter_linear, repeat_disable;
uniform vec2 map_size_m = vec2(384.0, 384.0);
uniform vec3 deep : source_color = vec3(0.07, 0.25, 0.38);
uniform vec3 shallow : source_color = vec3(0.25, 0.55, 0.6);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = clamp((wpos.xz + map_size_m * 0.5) / map_size_m, vec2(0.001), vec2(0.999));
	float w = texture(map_linear, uv).r;
	float a = smoothstep(0.32, 0.5, w);
	if (a < 0.01) discard;
	vec2 p = wpos.xz * 0.35 + vec2(0.0, TIME * 0.4);
	float e = 0.05;
	float h0 = noise(p) + noise(p * 2.3 + TIME * 0.2) * 0.5;
	float hx = noise(p + vec2(e, 0)) + noise((p + vec2(e, 0)) * 2.3 + TIME * 0.2) * 0.5;
	float hz = noise(p + vec2(0, e)) + noise((p + vec2(0, e)) * 2.3 + TIME * 0.2) * 0.5;
	NORMAL_MAP = normalize(vec3((h0 - hx) * 6.0, (h0 - hz) * 6.0, 1.0)) * 0.5 + 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(mix(shallow, deep, smoothstep(0.5, 0.95, w)), vec3(0.7, 0.82, 0.9), fres * 0.5);
	ALPHA = a * 0.92;
	ROUGHNESS = 0.05;
	METALLIC = 0.1;
	SPECULAR = 0.8;
}
