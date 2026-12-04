class_name BuildingBubbles
extends Control
## Round speech-bubble icons floating over buildings (screen-space, follow the camera):
##   gold coin  — a bonus to collect (tap it)
##   green ↑    — this building can be upgraded and you can afford it (tap: foundation check)
##   blue ?     — a brain teaser (tap: maths problem with a reward)
## Hidden when the camera is far away so the city doesn't turn into confetti.

const K := preload("res://scripts/ui/ui_kit.gd")
const MAX_UPGRADE_BUBBLES := 10
const HIDE_DISTANCE := 260.0

var city: City
var hud: Node
var _bubbles: Dictionary = {}   # "uid:kind" -> Bubble
var _tops: Dictionary = {}      # uid -> roof height
var _dirty := true
var _t := 0.0


func setup(p_city: City, p_hud: Node) -> void:
	city = p_city
	hud = p_hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	city.rewards.changed.connect(func() -> void: _dirty = true)
	city.clock.day_passed.connect(func(_d: int) -> void: _dirty = true)
	city.buildings.building_added.connect(func(b: Building) -> void:
		_tops.erase(b.uid)
		_dirty = true)
	city.buildings.building_removed.connect(func(b: Building) -> void:
		_tops.erase(b.uid)
		_dirty = true)
	city.buildings.building_moved.connect(func(b: Building) -> void:
		_tops.erase(b.uid)
		_dirty = true)


func _wanted() -> Dictionary:
	var want := {}
	for uid: int in city.rewards.coins:
		want["%d:coin" % uid] = uid
	if city.rewards.teaser_uid >= 0:
		want["%d:teaser" % city.rewards.teaser_uid] = city.rewards.teaser_uid
	var ups := 0
	for b: Building in city.buildings.buildings.values():
		if ups >= MAX_UPGRADE_BUBBLES:
			break
		if b.private or b.def.is_road() or b.construction_left > 0 or b.state == Building.State.CONSTRUCTION:
			continue
		var info := city.construction.upgrade_info(b)
		if info.has("error") or not city.economy.can_afford(float(info.cost)):
			continue
		want["%d:upgrade" % b.uid] = b.uid
		ups += 1
	return want


func _sync() -> void:
	_dirty = false
	var want := _wanted()
	for key: String in _bubbles.keys():
		if not want.has(key):
			(_bubbles[key] as Control).queue_free()
			_bubbles.erase(key)
	for key: String in want:
		if _bubbles.has(key):
			continue
		var kind := key.get_slice(":", 1)
		var bub := Bubble.new(kind)
		var uid: int = want[key]
		bub.pressed.connect(func() -> void: _on_click(uid, kind, bub))
		add_child(bub)
		_bubbles[key] = bub
		bub.pop_in()


func _process(delta: float) -> void:
	if city == null:
		return
	if _dirty:
		_sync()
	_t += delta
	var cam := city.camera_rig.camera
	var far := city.camera_rig.distance > HIDE_DISTANCE
	var vp := get_viewport_rect()
	var per_uid := {}
	for key: String in _bubbles:
		var bub: Bubble = _bubbles[key]
		var uid := int(key.get_slice(":", 0))
		var b: Building = city.buildings.buildings.get(uid)
		if b == null or not is_instance_valid(b) or far:
			bub.visible = false
			continue
		if not _tops.has(uid):
			_tops[uid] = BuildingVisuals.local_aabb(b._model).end.y if b._model else 4.0
		var world := b.global_position + Vector3(0, float(_tops[uid]) + 2.2, 0)
		if cam.is_position_behind(world):
			bub.visible = false
			continue
		var sp := cam.unproject_position(world)
		# Several bubbles on one building sit side by side.
		var slot: int = per_uid.get(uid, 0)
		per_uid[uid] = slot + 1
		sp.x += slot * 52.0
		sp.y += sin(_t * 3.0 + uid) * 4.0
		bub.position = sp - Vector2(bub.size.x * 0.5, bub.size.y)
		bub.visible = vp.grow(40).has_point(sp)


func _on_click(uid: int, kind: String, bub: Control) -> void:
	var b: Building = city.buildings.buildings.get(uid)
	if b == null:
		return
	match kind:
		"coin":
			var amount := city.rewards.collect_coin(uid)
			_float_text("+%s" % City.fmt_money(amount), bub.position + Vector2(bub.size.x * 0.5, 0), Color(1.0, 0.85, 0.2))
		"upgrade":
			city.construction.select_building(b)
			hud.foundation_check(b)
		"teaser":
			hud.brain_teaser(b)


## "+$120" rising and fading where a coin was collected.
func _float_text(text: String, at: Vector2, col: Color) -> void:
	var l := K.outlined(K.title(text, 22), 7, col)
	l.position = at - Vector2(40, 10)
	add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 60.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## One round bubble with a little tail, drawn by hand.
class Bubble extends Button:
	var kind := "coin"
	const OUT := Color(0.1, 0.07, 0.05)

	func _init(p_kind: String) -> void:
		kind = p_kind
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(48, 56)
		size = custom_minimum_size
		pivot_offset = Vector2(24, 56)
		tooltip_text = {"coin": "Collect bonus coins", "upgrade": "Upgrade available! Click for the foundation check",
			"teaser": "Brain teaser! Solve it for a reward"}.get(kind, "")
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func pop_in() -> void:
		scale = Vector2(0.2, 0.2)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var c := Vector2(24, 22)
		var r := 20.0
		var bg := {"coin": Color(1, 1, 1), "upgrade": Color(0.49, 0.8, 0.22), "teaser": Color(0.33, 0.67, 0.96)}.get(kind, Color.WHITE) as Color
		if is_hovered():
			bg = bg.lightened(0.15)
		# shadow, tail, outline, fill
		draw_circle(c + Vector2(0, 3), r + 2.5, Color(0, 0, 0, 0.3))
		var tail := PackedVector2Array([c + Vector2(-8, r - 4), c + Vector2(8, r - 4), c + Vector2(0, r + 12)])
		draw_colored_polygon(tail, OUT)
		draw_circle(c, r + 2.5, OUT)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, r - 4), c + Vector2(5, r - 4), c + Vector2(0, r + 7)]), bg)
		draw_circle(c, r, bg)
		match kind:
			"coin":
				draw_circle(c, 13, OUT)
				draw_circle(c, 11.5, Color(1.0, 0.8, 0.15))
				draw_circle(c, 7.5, Color(1.0, 0.68, 0.1))
				_glyph("$", c, 14, Color(1, 0.95, 0.7))
			"upgrade":
				var arrow := PackedVector2Array([c + Vector2(0, -13), c + Vector2(11, 0), c + Vector2(4, 0), c + Vector2(4, 11),
					c + Vector2(-4, 11), c + Vector2(-4, 0), c + Vector2(-11, 0)])
				draw_colored_polygon(arrow, Color.WHITE)
				arrow.append(arrow[0])
				draw_polyline(arrow, OUT, 2.0, true)
			"teaser":
				_glyph("?", c, 24, Color.WHITE)

	func _glyph(t: String, c: Vector2, sz: int, col: Color) -> void:
		var f := UIKit.font_title()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var pos := c + Vector2(-w * 0.5, sz * 0.36)
		draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, OUT)
		draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
			queue_redraw()
