shader_type spatial;
// City ground: grass with soft variation, sandy river banks, darker land that the city doesn't own yet,
// and a construction grid that fades in while building.

uniform sampler2D map_linear : filter_linear, repeat_disable;   // r = water, g = owned
uniform sampler2D map_nearest : filter_nearest, repeat_disable;
uniform vec2 map_size_m = vec2(384.0, 384.0);
uniform float cell = 4.0;
uniform float grid_strength = 0.0;
uniform vec3 grass_a : source_color = vec3(0.36, 0.55, 0.27);
uniform vec3 grass_b : source_color = vec3(0.45, 0.62, 0.3);
uniform vec3 sand : source_color = vec3(0.78, 0.72, 0.55);
uniform bool overlay_on = false;
uniform vec3 overlay_color : source_color = vec3(1.0, 0.3, 0.1);
const vec3 ZONE_COLORS[6] = vec3[](vec3(0.0), vec3(0.35, 0.9, 0.4), vec3(0.3, 0.6, 1.0), vec3(1.0, 0.75, 0.25), vec3(0.8, 0.5, 1.0), vec3(0.2, 0.75, 0.5));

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
	vec2 uv = (wpos.xz + map_size_m * 0.5) / map_size_m;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
	float n = noise(wpos.xz * 0.04) * 0.6 + noise(wpos.xz * 0.3) * 0.4;
	vec3 col = mix(grass_a, grass_b, n);
	float water = texture(map_linear, clamp(uv, vec2(0.001), vec2(0.999))).r;
	col = mix(col, sand, smoothstep(0.08, 0.4, water));
	if (inside) {
		float owned = texture(map_nearest, uv).g;
		if (owned < 0.5) {
			// Land not owned yet: muted, with faint diagonal hatching.
			float hatch = step(0.85, fract((wpos.x + wpos.z) * 0.12));
			col = mix(col * vec3(0.78, 0.8, 0.76), col * 0.7, hatch * 0.5);
		}
		vec4 mn = texture(map_nearest, uv);
		int zone = int(round(mn.a * 8.0));
		if (zone > 0 && zone < 6) {
			vec2 f = abs(fract(wpos.xz / cell) - 0.5);
			float edge = smoothstep(0.38, 0.46, max(f.x, f.y));
			float stripe = step(0.5, fract((wpos.x - wpos.z) * 0.25));
			col = mix(col, ZONE_COLORS[zone], 0.28 + edge * 0.45 + stripe * 0.08);
		}
		if (overlay_on) {
			float ov = texture(map_linear, uv).b;
			vec3 heat = mix(vec3(0.2, 0.75, 0.3), overlay_color, smoothstep(0.0, 1.0, ov));
			col = mix(col * 0.6, heat, 0.55);
		}
		vec2 g = abs(fract(wpos.xz / cell) - 0.5);
		float line = smoothstep(0.46, 0.5, max(g.x, g.y));
		col = mix(col, vec3(1.0), line * grid_strength * (owned > 0.5 ? 0.45 : 0.12));
	} else {
		col *= 0.9;
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
