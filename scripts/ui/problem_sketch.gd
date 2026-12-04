class_name ProblemSketch
extends Control
## Small labelled drawing for a maths problem: rectangle plot, slab, L-shaped foundation,
## brick wall, pillars, a right triangle (brace) or a ramp. Drawn in the UI style (cream paper,
## dark outlines, coloured fills) so the numbers in the question can be seen on the shape.

const K := preload("res://scripts/ui/ui_kit.gd")
const INK := Color(0.17, 0.12, 0.09)
const FILL := Color(0.72, 0.74, 0.78)
const FILL_TOP := Color(0.86, 0.87, 0.9)
const FILL_SIDE := Color(0.58, 0.6, 0.65)
const DIM := Color(0.13, 0.5, 0.88)

var sketch: Dictionary = {}


func _init(p_sketch: Dictionary) -> void:
	sketch = p_sketch
	custom_minimum_size = Vector2(420, 190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_style_box(K.box(Color(1, 1, 1, 0.65), 12, Color(0.17, 0.12, 0.09, 0.25)), Rect2(Vector2.ZERO, size))
	var c := size * 0.5
	match String(sketch.get("type", "none")):
		"rect":
			var r := Rect2(c - Vector2(120, 55), Vector2(240, 110))
			draw_rect(r, Color(0.78, 0.7, 0.55) if sketch.get("fence", false) else FILL)
			if sketch.get("fence", false):
				_dashed_rect(r.grow(6), Color(0.85, 0.35, 0.15))
			draw_rect(r, INK, false, 3.0)
			_dim(r.position + Vector2(0, r.size.y + 18), r.end + Vector2(0, 18), str(sketch.l))
			_dim(r.end + Vector2(18, -r.size.y), r.end + Vector2(18, 0), str(sketch.w), true)
		"slab":
			var o := c + Vector2(-110, 20)
			var L := Vector2(200, 0)
			var W := Vector2(70, -45)
			var D := Vector2(0, 26)
			var top := PackedVector2Array([o, o + L, o + L + W, o + W])
			draw_colored_polygon(PackedVector2Array([o, o + L, o + L + D, o + D]), FILL_SIDE)
			draw_colored_polygon(PackedVector2Array([o + L, o + L + W, o + L + W + D, o + L + D]), FILL.darkened(0.15))
			draw_colored_polygon(top, FILL_TOP)
			for poly in [top, PackedVector2Array([o, o + L, o + L + D, o + D]), PackedVector2Array([o + L, o + L + W, o + L + W + D, o + L + D])]:
				var pl := PackedVector2Array(poly)
				pl.append(pl[0])
				draw_polyline(pl, INK, 2.5, true)
			_dim(o + D + Vector2(0, 16), o + L + D + Vector2(0, 16), str(sketch.l))
			_dim(o + L + D + Vector2(14, 6), o + L + W + D + Vector2(14, 6), str(sketch.w))
			_dim(o + Vector2(-16, 0), o + D + Vector2(-16, 0), str(sketch.d), true)
		"lshape":
			var r := Rect2(c - Vector2(120, 60), Vector2(240, 120))
			var cut := Vector2(90, 50)
			var pts := PackedVector2Array([r.position, r.position + Vector2(r.size.x - cut.x, 0), r.position + Vector2(r.size.x - cut.x, cut.y),
				r.position + Vector2(r.size.x, cut.y), r.end, r.position + Vector2(0, r.size.y)])
			draw_colored_polygon(pts, FILL)
			_dashed_rect(Rect2(r.position + Vector2(r.size.x - cut.x, 0), cut), Color(0.85, 0.35, 0.15))
			pts.append(pts[0])
			draw_polyline(pts, INK, 3.0, true)
			_dim(r.position + Vector2(0, r.size.y + 18), r.end + Vector2(0, 18), str(sketch.l))
			_dim(r.position + Vector2(-18, 0), r.position + Vector2(-18, r.size.y), str(sketch.w), true)
			_label(r.position + Vector2(r.size.x - cut.x * 0.5, cut.y * 0.5), "%s × %s" % [sketch.a, sketch.b], Color(0.85, 0.35, 0.15))
		"bricks":
			var rows := mini(int(sketch.rows), 9)
			var cols := mini(int(sketch.cols), 14)
			var bw := 22.0
			var bh := 12.0
			var o := c - Vector2(cols * bw, rows * bh) * 0.5
			for y in rows:
				for x in cols:
					var off := bw * 0.5 if y % 2 == 1 else 0.0
					var br := Rect2(o + Vector2(x * bw + off - (bw * 0.5 if y % 2 == 1 and x == cols - 1 else 0.0), y * bh), Vector2(bw - 2, bh - 2))
					draw_rect(br, Color(0.78, 0.36, 0.25))
					draw_rect(br, INK, false, 1.0)
			_label(o + Vector2(cols * bw * 0.5, rows * bh + 16), "%d bricks per row" % int(sketch.cols), DIM)
			_label(o + Vector2(-52, rows * bh * 0.5), "%d rows" % int(sketch.rows), DIM)
		"cylinder":
			var n := mini(int(sketch.n), 6)
			for i in n:
				var x := c.x - (n - 1) * 32.0 + i * 64.0
				_cylinder(Vector2(x, c.y - 45), 18.0, 90.0)
			_dim(Vector2(c.x + (n - 1) * 32.0 + 30, c.y - 45), Vector2(c.x + (n - 1) * 32.0 + 30, c.y + 45), str(sketch.h), true)
			_label(Vector2(c.x, c.y + 72), "%s  ·  %d pillars" % [sketch.r, int(sketch.n)], DIM)
		"triangle", "ramp":
			var ramp := String(sketch.type) == "ramp"
			var A := c + Vector2(-130, 55)
			var B := c + Vector2(130, 55)
			var C := c + Vector2(130, -55 if not ramp else 5)
			draw_colored_polygon(PackedVector2Array([A, B, C]), FILL if ramp else Color(0, 0, 0, 0))
			if not ramp:
				draw_rect(Rect2(c + Vector2(-130, -55), Vector2(260, 110)), Color(0.9, 0.86, 0.78))
				draw_rect(Rect2(c + Vector2(-130, -55), Vector2(260, 110)), INK, false, 2.0)
				draw_line(A, C, Color(0.85, 0.35, 0.15), 5.0, true)
				_label((A + C) * 0.5 + Vector2(-22, -14), "?", Color(0.85, 0.35, 0.15))
			else:
				var pl := PackedVector2Array([A, B, C, A])
				draw_polyline(pl, INK, 3.0, true)
				draw_arc(A, 40.0, -atan2(B.y - C.y, B.x - A.x), 0.0, 12, Color(0.85, 0.35, 0.15), 3.0, true)
				_label(A + Vector2(58, -10), "?", Color(0.85, 0.35, 0.15))
			draw_rect(Rect2(B + Vector2(-14, -14), Vector2(14, 14)), INK, false, 2.0)
			_dim(A + Vector2(0, 18), B + Vector2(0, 18), str(sketch.b))
			_dim(B + Vector2(18, 0), C + Vector2(18, 0), str(sketch.a), true)
		_:
			_label(c, "No drawing needed: read carefully!", MUTED_INK)


const MUTED_INK := Color(0.5, 0.42, 0.34)


func _cylinder(top_c: Vector2, r: float, h: float) -> void:
	draw_rect(Rect2(top_c + Vector2(-r, 0), Vector2(r * 2, h)), FILL_SIDE)
	_ellipse(top_c + Vector2(0, h), r, r * 0.35, FILL_SIDE)
	_ellipse(top_c, r, r * 0.35, FILL_TOP)
	draw_line(top_c + Vector2(-r, 0), top_c + Vector2(-r, h), INK, 2.0)
	draw_line(top_c + Vector2(r, 0), top_c + Vector2(r, h), INK, 2.0)


func _ellipse(ctr: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(ctr + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
	draw_polyline(pts, INK, 2.0, true)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(pts[i], pts[i + 1], col, 2.5, 8.0)


## Dimension line with end ticks and a label.
func _dim(a: Vector2, b: Vector2, text: String, vertical: bool = false) -> void:
	draw_line(a, b, DIM, 2.0, true)
	var n := (b - a).normalized().orthogonal() * 6.0
	draw_line(a - n, a + n, DIM, 2.0)
	draw_line(b - n, b + n, DIM, 2.0)
	var mid := (a + b) * 0.5
	var w := K.font_ui().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	# Vertical dimensions put their label on the outer side (away from the drawing).
	var side := -1.0 if mid.x < size.x * 0.5 else 1.0
	_label(mid + (Vector2(side * (w * 0.5 + 10), 0) if vertical else Vector2(0, 14)), text, DIM)


func _label(at: Vector2, text: String, col: Color) -> void:
	var f := K.font_ui()
	var fs := 16
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := at + Vector2(-w * 0.5, fs * 0.35)
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(1, 1, 1, 0.9))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
