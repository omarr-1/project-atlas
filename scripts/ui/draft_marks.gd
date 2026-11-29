class_name DraftMarks
extends Control
## Drawing annotations in the corner of the screen: a north arrow that turns with the camera
## and a scale bar that follows the zoom — the city is a living architectural drawing.

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City
var _scale_m := 50.0
var _scale_px := 120.0


func setup(p_city: City) -> void:
	city = p_city
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -250
	offset_top = -190
	offset_right = -16
	offset_bottom = -78
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if city == null:
		return
	var cam := city.camera_rig
	var vp := get_viewport().get_visible_rect().size
	var a: Variant = cam.ground_point(vp * 0.5)
	var b: Variant = cam.ground_point(vp * 0.5 + Vector2(100, 0))
	if a != null and b != null:
		var m_per_100px := (a as Vector3).distance_to(b as Vector3)
		for nice in [5.0, 10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0]:
			_scale_m = nice
			_scale_px = nice / m_per_100px * 100.0
			if _scale_px >= 70.0:
				break
	queue_redraw()


func _draw() -> void:
	if city == null:
		return
	var font := K.font_mono()
	draw_style_box(K.paper(), Rect2(Vector2.ZERO, size))
	# North arrow (world -Z is north on the map).
	var c := Vector2(size.x - 40, 40)
	var yaw := city.camera_rig.yaw
	# Camera looks along -(sin yaw, cos yaw) on the ground; screen "up" is that direction.
	# World north (-Z) in screen space: rotate by the camera yaw.
	var north := Vector2(-sin(-yaw), -cos(-yaw))
	draw_arc(c, 26, 0, TAU, 40, K.LINE_DIM, 1.0, true)
	var tip := c + north * 24
	var side := Vector2(-north.y, north.x) * 7
	draw_colored_polygon(PackedVector2Array([tip, c + side, c - north * 6]), K.LINE)
	draw_polyline(PackedVector2Array([tip, c - side, c - north * 6, tip]), K.LINE, 1.2, true)
	draw_string(K.font_title(), c + north * 38 - Vector2(5, -5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, K.LINE)
	# Scale bar
	var x0 := 10.0
	var y := 62.0
	var w := clampf(_scale_px, 30.0, 200.0)
	draw_line(Vector2(x0, y), Vector2(x0 + w, y), K.LINE, 2.0)
	for i in 3:
		var x := x0 + w * i / 2.0
		draw_line(Vector2(x, y - 6), Vector2(x, y + 2), K.LINE, 1.0)
	draw_rect(Rect2(x0, y - 4, w * 0.5, 4), K.LINE)
	draw_rect(Rect2(x0 + w * 0.5, y - 4, w * 0.5, 4), K.LINE, false, 1.0)
	draw_string(font, Vector2(x0 - 3, y + 18), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, K.MUTED)
	draw_string(font, Vector2(x0 + w - 8, y + 18), "%d m" % roundi(_scale_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, K.MUTED)
	draw_string(K.font_title(), Vector2(x0, y - 14), "SCALE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, K.MUTED)
