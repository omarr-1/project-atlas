// Street lamps and headlights: dark by day, glowing at night.
shader_type spatial;
render_mode unshaded, shadows_disabled;

global uniform float night_amount;
uniform vec3 day_color : source_color = vec3(0.55, 0.55, 0.5);
uniform vec3 light_color : source_color = vec3(1.0, 0.85, 0.55);
uniform float strength = 3.0;

void fragment() {
	ALBEDO = mix(day_color, light_color * strength, night_amount);
}
