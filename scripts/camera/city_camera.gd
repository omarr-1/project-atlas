class_name CityCamera
extends Node3D
## Elevated city-builder camera.
##   WASD / arrows: pan      Q / E: rotate      mouse wheel or + / -: zoom
##   middle-mouse drag: pan  right-mouse drag: rotate & tilt   (optional edge scrolling)
## All movement is smoothed: input changes the *goal* values, the camera eases towards them.

## Emitted when the right mouse button is clicked without dragging (used to cancel tools).
signal right_clicked

@export var bounds := Rect2(-192, -192, 384, 384)
@export var min_distance := 14.0
@export var max_distance := 320.0
@export var min_pitch_deg := 28.0
@export var max_pitch_deg := 80.0
@export var pan_speed := 0.9
@export var rotate_speed := 1.8
@export var smoothing := 10.0
## When false the camera ignores player input (used by the main-menu showcase).
@export var input_enabled := true

var target := Vector3.ZERO
var yaw := deg_to_rad(35.0)
var pitch := deg_to_rad(52.0)
var distance := 80.0

var _target_goal := Vector3.ZERO
var _yaw_goal := yaw
var _pitch_goal := pitch
var _distance_goal := distance
var _rmb_down := false
var _rmb_dragged := 0.0
var _mmb_down := false
## Optional: returns a Vector3 to keep the camera on (a walking citizen), or null to stop.
var follow: Callable

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	_target_goal = target
	_apply()


## Jump (or glide) to look at a world position.
func focus(pos: Vector3, dist: float = -1.0, instant: bool = false) -> void:
	_target_goal = Vector3(pos.x, 0, pos.z)
	if dist > 0:
		_distance_goal = clampf(dist, min_distance, max_distance)
	if instant:
		target = _target_goal
		distance = _distance_goal
		_apply()


func set_view(yaw_deg: float, pitch_deg: float, dist: float) -> void:
	_yaw_goal = deg_to_rad(yaw_deg)
	_pitch_goal = deg_to_rad(clampf(pitch_deg, min_pitch_deg, max_pitch_deg))
	_distance_goal = clampf(dist, min_distance, max_distance)
	yaw = _yaw_goal
	pitch = _pitch_goal
	distance = _distance_goal
	_apply()


func _process(delta: float) -> void:
	if input_enabled:
		_keyboard(delta)
		_edge_scroll(delta)
	if follow.is_valid():
		var p: Variant = follow.call()
		if p == null:
			follow = Callable()
		else:
			_target_goal = Vector3((p as Vector3).x, 0, (p as Vector3).z)
	_clamp_goals()
	var k := 1.0 - exp(-smoothing * delta)
	target = target.lerp(_target_goal, k)
	yaw = lerp_angle(yaw, _yaw_goal, k)
	pitch = lerpf(pitch, _pitch_goal, k)
	distance = lerpf(distance, _distance_goal, k)
	_apply()


func _keyboard(delta: float) -> void:
	var move := Vector2(
		Input.get_action_strength("cam_right") - Input.get_action_strength("cam_left"),
		Input.get_action_strength("cam_back") - Input.get_action_strength("cam_forward"))
	if move != Vector2.ZERO:
		_pan(move.normalized() * _distance_goal * pan_speed * Game.camera_speed * delta)
	var rot := Input.get_action_strength("cam_rotate_right") - Input.get_action_strength("cam_rotate_left")
	_yaw_goal += rot * rotate_speed * delta
	var zoom := Input.get_action_strength("cam_zoom_out") - Input.get_action_strength("cam_zoom_in")
	if zoom != 0.0:
		_distance_goal *= 1.0 + zoom * 1.5 * delta


func _edge_scroll(delta: float) -> void:
	if not Game.edge_scrolling or _rmb_down or _mmb_down:
		return
	var vp := get_viewport()
	if not vp.get_window().has_focus():
		return
	var m := vp.get_mouse_position()
	var size := vp.get_visible_rect().size
	var e := 10.0
	var dir := Vector2.ZERO
	if m.x < e: dir.x -= 1
	elif m.x > size.x - e: dir.x += 1
	if m.y < e: dir.y -= 1
	elif m.y > size.y - e: dir.y += 1
	if dir != Vector2.ZERO and Rect2(Vector2.ZERO, size).has_point(m):
		_pan(dir.normalized() * _distance_goal * pan_speed * Game.camera_speed * delta)


## Pan in screen-aligned directions on the ground plane.
func _pan(v: Vector2) -> void:
	follow = Callable()   # moving the camera yourself stops following
	var right := Vector3(cos(_yaw_goal), 0, -sin(_yaw_goal))
	var fwd := Vector3(-sin(_yaw_goal), 0, -cos(_yaw_goal))
	_target_goal += right * v.x - fwd * v.y


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_distance_goal *= 0.88
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_distance_goal *= 1.14
			MOUSE_BUTTON_RIGHT:
				_rmb_down = mb.pressed
				if mb.pressed:
					_rmb_dragged = 0.0
				elif _rmb_dragged < 6.0:
					right_clicked.emit()
			MOUSE_BUTTON_MIDDLE:
				_mmb_down = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _rmb_down:
			_rmb_dragged += mm.relative.length()
			if _rmb_dragged >= 6.0:
				_yaw_goal -= mm.relative.x * 0.006
				_pitch_goal += mm.relative.y * 0.004
		elif _mmb_down:
			_pan(Vector2(-mm.relative.x, -mm.relative.y) * _distance_goal * 0.0016)


func _clamp_goals() -> void:
	_distance_goal = clampf(_distance_goal, min_distance, max_distance)
	_pitch_goal = clampf(_pitch_goal, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_target_goal.x = clampf(_target_goal.x, bounds.position.x, bounds.end.x)
	_target_goal.z = clampf(_target_goal.z, bounds.position.y, bounds.end.y)


func _apply() -> void:
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.position = offset
	position = target
	camera.look_at(target, Vector3.UP)
	# Slightly narrower field of view when zoomed out for a flatter, more isometric look.
	camera.fov = lerpf(55.0, 38.0, clampf((distance - min_distance) / (max_distance - min_distance), 0.0, 1.0))


## World point on the ground under a screen position (null if looking at the sky).
func ground_point(screen_pos: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
