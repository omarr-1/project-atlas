shader_type spatial;
// Modern building facade: rows of windows generated from the wall position,
// so any box becomes a building without textures. Roofs (upward faces) are flat colour.

uniform vec3 wall_color : source_color = vec3(0.9, 0.9, 0.88);
uniform vec3 glass_color : source_color = vec3(0.13, 0.2, 0.3);
uniform vec3 roof_color : source_color = vec3(0.32, 0.33, 0.35);
uniform vec3 frame_color : source_color = vec3(0.25, 0.27, 0.3);
uniform float floor_height = 3.0;
uniform float window_spacing = 2.0;
uniform float window_width = 0.6;   // fraction of spacing
uniform float window_height = 0.55; // fraction of floor height
uniform float curtain_wall = 0.0;   // 1 = all-glass office look
uniform float shop_front = 0.0;     // 1 = glazed ground floor
global uniform float night_amount;

varying vec3 obj_pos;
varying vec3 obj_n;
varying float world_y;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	obj_pos = VERTEX;
	obj_n = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 n = normalize(obj_n);
	if (n.y > 0.5) {
		ALBEDO = roof_color;
		ROUGHNESS = 0.9;
	} else if (n.y < -0.5) {
		ALBEDO = wall_color * 0.4;
	} else {
		float u = abs(n.x) > 0.5 ? obj_pos.z : obj_pos.x;
		float fu = fract(u / window_spacing);
		float floor_i = floor(world_y / floor_height);
		float fv = fract(world_y / floor_height);
		float win = step(abs(fu - 0.5), window_width * 0.5) * step(abs(fv - 0.55), window_height * 0.5);
		float frame = step(abs(fu - 0.5), window_width * 0.5 + 0.04) * step(abs(fv - 0.55), window_height * 0.5 + 0.03) - win;
		// Curtain wall: glass everywhere except thin floor slabs and mullions.
		float cw = step(0.06, fv) * step(abs(fu - 0.5), 0.47);
		win = mix(win, cw, curtain_wall);
		frame = mix(frame, 1.0 - cw, curtain_wall);
		// Glazed shop front on the ground floor.
		if (shop_front > 0.5 && floor_i < 0.5) {
			win = step(fv, 0.82) * step(0.08, fv) * step(abs(fu - 0.5), 0.46);
			frame = 1.0 - win;
		}
		float variation = hash(vec2(floor(u / window_spacing), floor_i)) * 0.12;
		vec3 glass = glass_color * (0.85 + variation * 2.0);
		ALBEDO = mix(mix(wall_color, frame_color, clamp(frame, 0.0, 1.0)), glass, win);
		ROUGHNESS = mix(0.85, 0.08, win);
		METALLIC = mix(0.0, 0.5, win);
		SPECULAR = mix(0.4, 0.8, win);
		// At night about half the windows are lit (shop fronts always).
		float lit = step(0.45, hash(vec2(floor(u / window_spacing) + 17.0, floor_i * 3.1 + floor(world_y * 0.01))));
		if (shop_front > 0.5 && floor_i < 0.5) { lit = 1.0; }
		EMISSION = vec3(1.0, 0.74, 0.42) * 1.4 * night_amount * lit * win;
	}
}
