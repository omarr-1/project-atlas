class_name RegionMap
extends Control
## Drafted region diagram for the Rivals page: your city in the middle, neighbours around it
## at their real compass bearing. Line style shows the relationship (solid friend, dashed neutral,
## red pencil when hostile, cross-hatched when at war).

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City


func _init(p_city: City) -> void:
	city = p_city
	custom_minimum_size = Vector2(330, 300)


func _draw() -> void:
	var c := size * 0.5
	var rad := minf(size.x, size.y) * 0.38
	var font := K.font_mono()
	# range rings
	for i in 3:
		draw_arc(c, rad * (i + 1) / 3.0, 0, TAU, 64, K.LINE_DIM, 1.0)
	draw_line(c + Vector2(0, -rad - 18), c + Vector2(0, rad + 18), K.LINE_DIM, 1.0)
	draw_line(c + Vector2(-rad - 18, 0), c + Vector2(rad + 18, 0), K.LINE_DIM, 1.0)
	draw_string(font, c + Vector2(-4, -rad - 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, K.LINE)
	for r in city.diplomacy.rivals:
		var d: RivalDef = r.def
		var a := deg_to_rad(d.angle)
		var p := c + Vector2(sin(a), -cos(a)) * rad
		var rel := float(r.relation)
		var col := K.BAD if r.at_war or rel < -10 else (K.GOOD if rel >= 25 else K.LINE)
		if r.at_war or rel < 25:
			_dashed(c, p, col, 8.0 if r.at_war else 5.0)
		else:
			draw_line(c, p, col, 2.0)
		if r.at_war:
			var m := c.lerp(p, 0.5)
			draw_line(m + Vector2(-7, -7), m + Vector2(7, 7), K.BAD, 2.0)
			draw_line(m + Vector2(-7, 7), m + Vector2(7, -7), K.BAD, 2.0)
		var s := 8.0 + sqrt(float(r.population)) * 0.25
		draw_rect(Rect2(p - Vector2(s, s), Vector2(s, s) * 2), d.color.lerp(K.PAPER, 0.5))
		draw_rect(Rect2(p - Vector2(s, s), Vector2(s, s) * 2), K.LINE, false, 1.5)
		var lbl := d.city_name.to_upper()
		var off := Vector2(-font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, s + 15)
		if p.y < c.y:
			off.y = -s - 6
		draw_string(font, p + off, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, K.TEXT)
	draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), K.ACCENT)
	draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), K.LINE, false, 2.0)
	var me := city.city_name.to_upper()
	draw_string(font, c + Vector2(-font.get_string_size(me, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, 28), me, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, K.ACCENT)


func _dashed(a: Vector2, b: Vector2, col: Color, dash: float) -> void:
	var len := a.distance_to(b)
	var dir := (b - a) / len
	var t := 14.0
	while t < len - 14.0:
		draw_line(a + dir * t, a + dir * minf(t + dash, len - 14.0), col, 1.5)
		t += dash * 2.0
