extends Node
## Autoload "Game": scene switching, player settings and input actions.
## Keeps no city state — that lives in the City scene so a city can be rebuilt cleanly.

const MAIN_MENU := "res://scenes/main/main_menu.tscn"
const CITY := "res://scenes/city/city.tscn"
const SETTINGS_PATH := "user://settings.cfg"

## Player settings (saved to user://settings.cfg).
var edge_scrolling: bool = false
var camera_speed: float = 1.0
var show_grid_always: bool = false
## 0 = Low (older laptops), 1 = Medium (default), 2 = High.
var graphics_quality: int = 1
## The guided tutorial has been finished or skipped once.
var tutorial_done: bool = false
## Start the next new city with the tutorial.
var tutorial_requested: bool = false
## Set when a new city is started (not when loading): the city opens with the story cards.
var new_game_intro: bool = false
## Maths level: 0 primary, 1 middle, 2 high school, 3 grows with the city (default).
var math_level: int = 3
const MATH_LEVEL_NAMES := ["Primary", "Middle", "High school", "Grows with city"]
const QUALITY_NAMES := ["Low", "Medium", "High"]

## Input actions: name -> list of physical keys / mouse buttons.
const ACTIONS := {
	"cam_forward": [KEY_W, KEY_UP],
	"cam_back": [KEY_S, KEY_DOWN],
	"cam_left": [KEY_A, KEY_LEFT],
	"cam_right": [KEY_D, KEY_RIGHT],
	"cam_rotate_left": [KEY_Q],
	"cam_rotate_right": [KEY_E],
	"cam_zoom_in": [KEY_EQUAL, KEY_KP_ADD],
	"cam_zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	"build_rotate": [KEY_R],
	"tool_demolish": [KEY_X],
	"tool_road": [KEY_T],
	"build_move": [KEY_M],
	"cancel": [KEY_ESCAPE],
	"sim_pause": [KEY_SPACE],
	"sim_speed_1": [KEY_1],
	"sim_speed_2": [KEY_2],
	"sim_speed_3": [KEY_3],
}


func _ready() -> void:
	_register_actions()
	load_settings()


func _register_actions() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


## Save data waiting to be applied by the next City scene (empty = new city).
var pending_load: Dictionary = {}
var new_city_name := "New Atlas"


func start_new_city(city_name: String = "New Atlas", tutorial: bool = false) -> void:
	tutorial_requested = tutorial
	new_game_intro = true
	pending_load = {}
	new_city_name = city_name if city_name.strip_edges() != "" else "New Atlas"
	get_tree().paused = false
	get_tree().change_scene_to_file(CITY)


## Loads a save file and switches to the city. Returns "" or an error message.
func load_city(path: String) -> String:
	var r := SaveManager.load_file(path)
	if r.has("error"):
		return r.error
	pending_load = r.data
	get_tree().paused = false
	get_tree().change_scene_to_file(CITY)
	return ""


func take_pending_load() -> Dictionary:
	var d := pending_load
	pending_load = {}
	return d


func to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("controls", "edge_scrolling", edge_scrolling)
	cfg.set_value("controls", "camera_speed", camera_speed)
	cfg.set_value("display", "show_grid_always", show_grid_always)
	cfg.set_value("display", "graphics_quality", graphics_quality)
	cfg.set_value("game", "tutorial_done", tutorial_done)
	cfg.set_value("game", "math_level", math_level)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	edge_scrolling = bool(cfg.get_value("controls", "edge_scrolling", false))
	camera_speed = clampf(float(cfg.get_value("controls", "camera_speed", 1.0)), 0.3, 3.0)
	show_grid_always = bool(cfg.get_value("display", "show_grid_always", false))
	graphics_quality = clampi(int(cfg.get_value("display", "graphics_quality", 1)), 0, 2)
	tutorial_done = bool(cfg.get_value("game", "tutorial_done", false))
	math_level = clampi(int(cfg.get_value("game", "math_level", 3)), 0, 3)


## Applies the graphics preset to a city's environment, sun and viewport.
## The heavy items are SSAO, soft shadows, MSAA and the 3D render resolution.
func apply_graphics(env: Environment, sun: DirectionalLight3D, vp: Viewport) -> void:
	var q := graphics_quality
	env.ssao_enabled = q >= 2
	env.glow_enabled = q >= 1
	sun.directional_shadow_max_distance = [140.0, 240.0, 320.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	vp.msaa_3d = Viewport.MSAA_2X if q >= 2 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.75 if q == 0 else 1.0
