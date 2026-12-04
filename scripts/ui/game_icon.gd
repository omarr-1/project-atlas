class_name GameIcon
extends Control
## Small hand-drawn icons for the HUD (coin, citizen, smile, bolt, drop, wheat, clock, star),
## drawn as chunky shapes with a dark outline so they match the cartoon buttons.

const OUT := Color(0.1, 0.07, 0.05)

var kind := "coin"
var mood := 1.0   # for the smile: 0 sad .. 1 happy


func _init(p_kind: String = "coin", p_size: float = 38.0) -> void:
	kind = p_kind
	custom_minimum_size = Vector2(p_size, p_size)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size.x
	var c := size * 0.5
	var r := s * 0.44
	match kind:
		"coin":
			_disc(c, r, Color(1.0, 0.8, 0.15))
			draw_circle(c, r * 0.62, Color(1.0, 0.68, 0.1))
			draw_arc(c, r * 0.62, 0, TAU, 32, Color(0.75, 0.45, 0.05), 2.0, true)
			_text("$", c, s * 0.5, Color(1, 0.95, 0.7))
		"citizen":
			_disc(c, r, Color(0.35, 0.65, 0.98))
			draw_circle(c + Vector2(0, -r * 0.28), r * 0.3, Color.WHITE)
			draw_colored_polygon(_ellipse(c + Vector2(0, r * 0.45), Vector2(r * 0.55, r * 0.38), 0.0, PI), Color.WHITE)
		"smile":
			var col := Color(1.0, 0.3, 0.25).lerp(Color(1.0, 0.82, 0.2), clampf(mood * 2.0, 0.0, 1.0)).lerp(Color(0.45, 0.85, 0.25), clampf(mood * 2.0 - 1.0, 0.0, 1.0))
			_disc(c, r, col)
			draw_circle(c + Vector2(-r * 0.33, -r * 0.22), r * 0.12, OUT)
			draw_circle(c + Vector2(r * 0.33, -r * 0.22), r * 0.12, OUT)
			var curve := lerpf(-0.35, 0.35, mood)
			var pts := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				pts.append(c + Vector2(lerpf(-r * 0.45, r * 0.45, t), r * 0.28 + curve * r * (1.0 - pow(t * 2.0 - 1.0, 2.0))))
			draw_polyline(pts, OUT, maxf(s * 0.07, 2.0), true)
		"bolt":
			_disc(c, r, Color(0.98, 0.86, 0.2))
			var b := PackedVector2Array([c + Vector2(r * 0.1, -r * 0.75), c + Vector2(-r * 0.4, r * 0.08), c + Vector2(-r * 0.02, r * 0.08),
				c + Vector2(-r * 0.15, r * 0.75), c + Vector2(r * 0.42, -r * 0.12), c + Vector2(r * 0.03, -r * 0.12)])
			draw_colored_polygon(b, Color.WHITE)
			b.append(b[0])
			draw_polyline(b, OUT, 2.0, true)
		"drop":
			_disc(c, r, Color(0.3, 0.7, 1.0))
			var d := PackedVector2Array()
			d.append(c + Vector2(0, -r * 0.72))
			for i in 13:
				var a := lerpf(-0.25, PI + 0.25, float(i) / 12.0)
				d.append(c + Vector2(0, r * 0.18) + Vector2(cos(a), sin(a)) * r * 0.42)
			draw_colored_polygon(d, Color.WHITE)
		"food":
			_disc(c, r, Color(0.98, 0.55, 0.2))
			draw_circle(c + Vector2(0, r * 0.08), r * 0.42, Color(0.95, 0.2, 0.2))
			draw_circle(c + Vector2(-r * 0.12, -r * 0.04), r * 0.12, Color(1, 0.6, 0.6))
			draw_colored_polygon(_ellipse(c + Vector2(r * 0.18, -r * 0.48), Vector2(r * 0.22, r * 0.1), -0.5, TAU), Color(0.35, 0.75, 0.2))
		"hammer":
			_disc(c, r, Color(0.95, 0.62, 0.2))
			draw_line(c + Vector2(-r * 0.45, r * 0.5), c + Vector2(r * 0.25, -r * 0.2), Color(0.45, 0.28, 0.15), r * 0.22, true)
			var hd := PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.55), c + Vector2(r * 0.55, r * 0.05), c + Vector2(r * 0.35, r * 0.25), c + Vector2(-r * 0.3, -r * 0.35)])
			draw_colored_polygon(hd, Color(0.75, 0.78, 0.82))
			hd.append(hd[0])
			draw_polyline(hd, OUT, 2.0, true)
		"crate":
			_disc(c, r, Color(0.55, 0.78, 0.35))
			var q := r * 0.5
			draw_rect(Rect2(c - Vector2(q, q * 0.8), Vector2(q * 2, q * 1.7)), Color(0.85, 0.58, 0.3))
			draw_rect(Rect2(c - Vector2(q, q * 0.8), Vector2(q * 2, q * 1.7)), OUT, false, 2.0)
			draw_line(c + Vector2(-q, -q * 0.8), c + Vector2(q, q * 0.9), OUT, 2.0, true)
			draw_line(c + Vector2(-q, -q * 0.15), c + Vector2(q, -q * 0.15), OUT, 1.5, true)
		"clock":
			_disc(c, r, Color(0.95, 0.95, 0.92))
			draw_line(c, c + Vector2(0, -r * 0.55), OUT, 2.5, true)
			draw_line(c, c + Vector2(r * 0.4, 0), OUT, 2.5, true)
		"star":
			var st := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				st.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.48))
			draw_colored_polygon(st, Color(1.0, 0.82, 0.2))
			st.append(st[0])
			draw_polyline(st, OUT, 2.5, true)


func _disc(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c + Vector2(0, 2), r + 1.5, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 1.5, OUT)
	draw_circle(c, r - 1.0, col)
	draw_arc(c + Vector2(0, -r * 0.1), r * 0.75, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, 0.45), 2.0, true)


func _ellipse(c: Vector2, rad: Vector2, a0: float, span: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var a := a0 + span * float(i) / 16.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	if span < TAU - 0.01:
		pts.append(c)
	return pts


func _text(t: String, c: Vector2, sz: float, col: Color) -> void:
	var f := UIKit.font_title()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	var pos := c + Vector2(-w * 0.5, sz * 0.36)
	draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), 4, OUT)
	draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), col)
