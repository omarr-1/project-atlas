class_name DayNight
extends Node
## Day and night (visual). Time of day runs on its own, slower than the simulated calendar
## (a full day takes CYCLE_SECONDS at 1× speed) so dawn, rush hour and night are long enough
## to enjoy. It drives the sun and moon, sky colours, the lit windows of every building
## (global shader parameter `night_amount`), street lamps and car headlights, and how many
## cars and walkers are out (rush hour at 8:00 and 17:30, empty streets at 3:00).

const CYCLE_SECONDS := 240.0
const SUN_AZIMUTH := 35.0

const SKY_DAY := [Color(0.32, 0.5, 0.78), Color(0.72, 0.8, 0.88)]
const SKY_DUSK := [Color(0.28, 0.27, 0.45), Color(0.98, 0.62, 0.42)]
const SKY_NIGHT := [Color(0.015, 0.03, 0.08), Color(0.07, 0.09, 0.16)]

var city: City
## 0..1, 0 = midnight, 0.5 = noon.
var time_of_day := 0.32
var night := 0.0
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _show_t := 0.0


func setup(p_city: City) -> void:
	city = p_city
	_sun = city.get_node("Sun")
	_env = (city.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sky = _env.sky.sky_material as ProceduralSkyMaterial
	if city.showcase:
		time_of_day = 0.72
	_apply()


func _process(delta: float) -> void:
	if city == null:
		return
	if city.showcase:
		# Title screen: drift slowly between golden hour and the first city lights.
		_show_t += delta
		time_of_day = 0.745 + sin(_show_t * 0.06 - 0.6) * 0.018
		_apply()
		return
	var mult: float = SimClock.SPEEDS[city.clock.speed]
	if mult <= 0.0:
		return
	time_of_day = fmod(time_of_day + delta * mult / CYCLE_SECONDS, 1.0)
	_apply()


func clock_text() -> String:
	var minutes := int(time_of_day * 24.0 * 60.0)
	return "%02d:%02d" % [minutes / 60, (minutes % 60) / 10 * 10]


## How busy the streets are, 0.15 (3am) .. 1.0 (rush hour).
func activity() -> float:
	var h := time_of_day * 24.0
	var day := smoothstep(5.0, 7.0, h) * (1.0 - smoothstep(21.0, 23.5, h))
	var rush := exp(-pow((h - 8.0) / 1.1, 2.0)) + exp(-pow((h - 17.5) / 1.4, 2.0))
	return clampf(0.15 + 0.45 * day + 0.45 * rush, 0.15, 1.0)


func is_rush_hour() -> bool:
	var h := time_of_day * 24.0
	return (h > 7.0 and h < 9.3) or (h > 16.3 and h < 19.0)


func _apply() -> void:
	# +1.1 at noon, -0.9 at midnight: the sun is up from about 5:30 to 18:30.
	var sun_h := cos((time_of_day - 0.5) * TAU) + 0.12
	var day := smoothstep(-0.08, 0.2, sun_h)
	night = 1.0 - smoothstep(-0.12, 0.08, sun_h)
	RenderingServer.global_shader_parameter_set("night_amount", night)
	var dusk := clampf(1.0 - absf(sun_h) / 0.35, 0.0, 1.0)
	# Sun by day, a cool moon by night (always from above so shadows stay readable).
	var el := deg_to_rad(lerpf(48.0, maxf(rad_to_deg(asin(clampf(sun_h, 0.0, 1.0))), 8.0), day))
	var az := deg_to_rad(SUN_AZIMUTH + (time_of_day - 0.5) * 140.0 * day)
	var to_light := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
	_sun.global_basis = Basis.looking_at(-to_light, Vector3.UP)
	var sun_col := Color(1, 0.96, 0.9).lerp(Color(1.0, 0.62, 0.38), dusk * day)
	_sun.light_color = sun_col.lerp(Color(0.55, 0.65, 0.95), 1.0 - day)
	_sun.light_energy = lerpf(0.1, 1.25, day)
	var top: Color = (SKY_DAY[0] as Color).lerp(SKY_DUSK[0], dusk).lerp(SKY_NIGHT[0], night)
	var hor: Color = (SKY_DAY[1] as Color).lerp(SKY_DUSK[1], dusk).lerp(SKY_NIGHT[1], night)
	_sky.sky_top_color = top
	_sky.sky_horizon_color = hor
	_sky.ground_horizon_color = hor
	_env.fog_light_color = hor
	# By night the sky's light is replaced by a dim blue ambient (works on every renderer).
	_env.ambient_light_sky_contribution = lerpf(0.0, 0.75, day)
	_env.ambient_light_color = Color(0.2, 0.25, 0.42)
	_env.ambient_light_energy = lerpf(0.5, 1.0, day)
	_env.tonemap_exposure = 1.0
