class_name Tutorial
extends PanelContainer
## Tutorial for new mayors, in two parts:
##  1. Story intro: a few illustrated cards over a dimmed city explain what the game is about
##     (the game is paused meanwhile).
##  2. Guided steps: a memo on the left asks for one action at a time, a big bouncing arrow
##     points at the button to press, and each step finishes by itself when the player does it.
## Events and rival envoys are held back until the tutorial ends. Started from the main menu
## or on the very first new city.

const K := preload("res://scripts/ui/ui_kit.gd")

## Intro cards: title, text, big icon (GameIcon kind or "@" + Kenney icon), banner colour.
const CARDS := [
	["Welcome, Mayor!", "You are the new mayor of a little town by the lake. Your mission: grow it into a great city that people love to live in.", "star", Color(0.95, 0.6, 0.15)],
	["Build your city", "Place HOMES and BUSINESS buildings next to a ROAD. Your BUILDERS need a little time for each one: watch the timer over the building.", "@home", Color(0.35, 0.7, 0.3)],
	["Collect your coins", "Shops, factories and tech buildings fill up with coins. Tap the gold coin bubbles to collect them! Your vaults only hold so much: Treasuries hold more.", "coin", Color(0.95, 0.72, 0.12)],
	["The Town Hall rules", "Your Town Hall's level decides what you can build, how many of each, and how high every building can level up. Upgrade it to unlock the next tier!", "@trophy", Color(0.45, 0.5, 0.95)],
	["Maths makes you faster", "Every upgrade starts with a maths problem: the foundation check. Tap a builder's timer and solve another to halve the time left!", "hammer", Color(0.6, 0.4, 0.85)],
	["Keep it running", "Homes and shops need power, water and food. Keep the SUPPLIES meter at 100% so everything works and happy citizens earn you more.", "crate", Color(0.3, 0.7, 0.75)],
	["Rivals are watching", "When your city grows, three rival cities notice you. Trade with them, race them to build wonders, and defend your town.", "@trophy", Color(0.85, 0.3, 0.25)],
]

var city: City
var hud: Node
var step := -1
var _title: Label
var _text: Label
var _caption: Label
var _next: Button
var _marker: Panel
var _arrow: Arrow
var _intro: Control
var _card := 0
var _snap: Dictionary = {}
var _timer := 0.0
var _pulse := 0.0
var _steps: Array[Dictionary] = []
## Only the story cards (every new game); the guided steps are for the tutorial.
var intro_only := false


func setup(p_city: City, p_hud: Node) -> void:
	city = p_city
	hud = p_hud
	position = Vector2(12, 178)
	custom_minimum_size = Vector2(370, 0)
	add_theme_stylebox_override("panel", K.paper())
	var v := K.vbox(6)
	add_child(v)
	_caption = K.caption("", 11, K.WARN)
	v.add_child(_caption)
	_title = K.title("", 20)
	v.add_child(_title)
	_text = K.label("", 15, K.TEXT, true)
	_text.custom_minimum_size.x = 346
	v.add_child(_text)
	var row := K.hbox(8)
	v.add_child(row)
	_next = K.button("Next", func() -> void: _advance(), "", K.BTN_GREEN)
	row.add_child(_next)
	row.add_child(K.button("End tutorial", finish, "You can replay it from the main menu", K.BTN_GREY))
	_marker = Panel.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mk := K.box(Color(1, 0.85, 0.2, 0.12), 14, Color(1.0, 0.85, 0.2))
	mk.set_border_width_all(4)
	_marker.add_theme_stylebox_override("panel", mk)
	_marker.visible = false
	(hud.root as Control).add_child(_marker)
	_arrow = Arrow.new()
	_arrow.visible = false
	(hud.root as Control).add_child(_arrow)
	_define_steps()
	city.tutorial_active = true
	city.events.enabled = false
	city.buildings.building_moved.connect(func(_b: Building) -> void: _snap["moved"] = true)
	visible = false
	_show_intro()


# ---------------------------------------------------------------- part 1: story cards
func _show_intro() -> void:
	city.clock.set_speed(0)
	_intro = Control.new()
	_intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	(hud.root as Control).add_child(_intro)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(dim)
	_build_card()


func _build_card() -> void:
	for c in _intro.get_children():
		if c is CenterContainer:
			c.queue_free()
	var data: Array = CARDS[_card]
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", K.paper())
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	var v := K.vbox(12)
	card.add_child(v)
	# Coloured banner with the title.
	var banner := PanelContainer.new()
	var bsb := K.box(data[3] as Color, 14, K.OUTLINE)
	bsb.set_border_width_all(3)
	bsb.content_margin_left = 16
	bsb.content_margin_top = 10
	bsb.content_margin_bottom = 10
	banner.add_theme_stylebox_override("panel", bsb)
	var bt := K.outlined(K.title(String(data[0]), 30, Color.WHITE), 7)
	banner.add_child(bt)
	v.add_child(banner)
	# Picture: a big icon on a soft disc.
	var pic := CenterContainer.new()
	pic.custom_minimum_size = Vector2(0, 150)
	v.add_child(pic)
	var icon: String = data[2]
	if icon.begins_with("@"):
		var holder := Panel.new()
		var hb := K.box((data[3] as Color).lightened(0.15), 70, K.OUTLINE)
		hb.set_border_width_all(4)
		holder.add_theme_stylebox_override("panel", hb)
		holder.custom_minimum_size = Vector2(140, 140)
		var tr := TextureRect.new()
		tr.texture = load("res://assets/ui/icons/%s.png" % icon.substr(1))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(30, 30)
		tr.size = Vector2(80, 80)
		holder.add_child(tr)
		pic.add_child(holder)
	else:
		var gi := GameIcon.new(icon, 140)
		if icon == "smile":
			gi.mood = 1.0
		pic.add_child(gi)
	var body := K.label(String(data[1]), 19, K.TEXT, true)
	body.custom_minimum_size.x = 520
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(body)
	# Page dots + buttons.
	var dots := K.hbox(8)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in CARDS.size():
		dots.add_child(K.swatch(K.ACCENT if i == _card else Color(0.75, 0.7, 0.62), Vector2(14 if i == _card else 10, 10)))
	v.add_child(dots)
	var row := K.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	if _card > 0:
		row.add_child(K.button("Back", func() -> void:
			_card -= 1
			_build_card(), "", K.BTN_GREY))
	var last := _card == CARDS.size() - 1
	var nb := K.button("Let's go!" if last else "Next", func() -> void:
		if last:
			_end_intro()
		else:
			_card += 1
			_build_card(), "", K.BTN_GREEN)
	nb.custom_minimum_size = Vector2(160, 48)
	nb.add_theme_font_size_override("font_size", 18)
	row.add_child(nb)
	row.add_child(K.button("Skip" if intro_only else "Skip tutorial", func() -> void:
		if intro_only:
			_end_intro()
		else:
			finish(), "You can replay the full tutorial from the main menu", K.BTN_GREY))
	# Pop-in animation.
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.scale = Vector2(0.9, 0.9)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sound.play("open" if _card > 0 else "event")


func _end_intro() -> void:
	if _intro:
		_intro.queue_free()
		_intro = null
	city.clock.set_speed(1)
	if intro_only:
		_end_intro_only()
		return
	visible = true
	_advance()


## Intro-only mode: no guided steps (and it doesn't touch the "tutorial done" setting).
func _end_intro_only() -> void:
	city.tutorial_active = false
	city.events.enabled = true
	_marker.queue_free()
	_arrow.queue_free()
	queue_free()


# ---------------------------------------------------------------- part 2: guided steps
func _define_steps() -> void:
	var bm: BuildMenu = hud.build_menu
	var T: Dictionary = ConstructionController.Tool
	_steps = [
		{"title": "Look around", "text": "Move the camera with W A S D or the arrow keys. Turn it with Q and E. Zoom with the mouse wheel.\n\nTry it now!",
			"start": func() -> void: _snap.cam = [city.camera_rig.target, city.camera_rig.yaw, city.camera_rig.distance],
			"done": func() -> bool:
				var c: Array = _snap.cam
				return (city.camera_rig.target as Vector3).distance_to(c[0]) > 10.0 or absf(city.camera_rig.yaw - float(c[1])) > 0.4 or absf(city.camera_rig.distance - float(c[2])) > 15.0},
		{"title": "Build a road", "text": "Tap ROADS, then press and drag on the grass, starting next to the street. Roads also carry power and water.",
			"target": func() -> Control: return bm._tool_buttons.get(T.ROAD),
			"start": func() -> void: _snap.roads = city.buildings.count(&"road"),
			"done": func() -> bool: return city.buildings.count(&"road") >= int(_snap.roads) + 3},
		{"title": "Build a home", "text": "Tap HOMES and pick the Family House. Tap next to your road to place it (press R to turn it). A builder gets to work: see the timer? When it is done, citizens move in.",
			"target": func() -> Control: return bm._tab_buttons.get("Homes"),
			"start": func() -> void: _snap.homes = _built(BuildingDef.Category.RESIDENTIAL),
			"done": func() -> bool: return _built(BuildingDef.Category.RESIDENTIAL) > int(_snap.homes)},
		{"title": "Open a shop", "text": "People need jobs and somewhere to shop. Tap BUSINESS and place a Corner Shop by a road. Businesses pay taxes: that's your income!",
			"target": func() -> Control: return bm._tab_buttons.get("Business"),
			"start": func() -> void: _snap.biz = _built(BuildingDef.Category.COMMERCIAL) + _built(BuildingDef.Category.INDUSTRIAL),
			"done": func() -> bool: return _built(BuildingDef.Category.COMMERCIAL) + _built(BuildingDef.Category.INDUSTRIAL) > int(_snap.biz)},
		{"title": "Keep the lights on", "text": "This is your SUPPLIES meter: power, water and food. Your region lends you a little, but a growing town needs its own. Tap SUPPLIES and build a power plant, or a water pump on the lake shore.",
			"target": func() -> Control: return bm._tab_buttons.get("Supplies"),
			"start": func() -> void: _snap.util = _built(BuildingDef.Category.UTILITIES),
			"done": func() -> bool: return _built(BuildingDef.Category.UTILITIES) > int(_snap.util)},
		{"title": "Upgrade with maths", "text": "See the green arrow above the Town Hall? Tap it and solve the foundation check: a builder starts the upgrade. Then tap the timer and solve one more to halve the time!",
			"target": func() -> Control: return _town_hall_bubble(),
			"start": func() -> void: _snap.answered = city.rewards.answered,
			"done": func() -> bool: return city.rewards.answered > int(_snap.answered)},
		{"title": "Speed up time", "text": "The green buttons at the top left pause and speed up time (or press Space, 1, 2, 3). Tap FAST to watch your town grow.",
			"target": func() -> Control: return hud._speed_buttons[2] if hud._speed_buttons.size() > 2 else null,
			"done": func() -> bool: return city.clock.speed >= 2},
		{"title": "You're ready!", "text": "Tap gold coins over your shops to collect money, keep your builders busy and level up the Town Hall. Follow the GOAL at the top left for rewards.\n\nGood luck, Mayor!",
			"done": Callable()},
	]


## Player-built buildings of a category (the starting houses don't count).
func _built(cat: BuildingDef.Category) -> int:
	var n := 0
	for b: Building in city.buildings.buildings.values():
		if b.def.category == cat and not b.private:
			n += 1
	return n


func _town_hall_bubble() -> Control:
	var bb: BuildingBubbles = hud.bubbles
	for key: String in bb._bubbles:
		if key.ends_with(":upgrade"):
			var b := city.buildings.buildings.get(int(key.get_slice(":", 0))) as Building
			if b and b.def.id == &"town_hall":
				return bb._bubbles[key]
	return null


func _advance() -> void:
	step += 1
	if step >= _steps.size():
		finish()
		return
	var s: Dictionary = _steps[step]
	if s.has("start"):
		(s.start as Callable).call()
	_caption.text = ("Tutorial · step %d of %d" % [step + 1, _steps.size()]).to_upper()
	_title.text = String(s.title).to_upper()
	_text.text = s.text
	var last := step == _steps.size() - 1
	_next.text = "Start playing" if last else ("Next" if not (s.done as Callable).is_valid() else "Skip step")
	_next.text = _next.text.to_upper()
	if step > 0:
		Sound.play("success")
	size = Vector2.ZERO
	reset_size()


func finish() -> void:
	city.tutorial_active = false
	city.events.enabled = true
	if city.clock.speed == 0:
		city.clock.set_speed(1)
	Game.tutorial_done = true
	Game.save_settings()
	if _intro:
		_intro.queue_free()
	_marker.queue_free()
	_arrow.queue_free()
	queue_free()


func _process(delta: float) -> void:
	if step < 0 or step >= _steps.size():
		return
	var s: Dictionary = _steps[step]
	# Glow box + bouncing arrow on the button to use.
	var target: Control = (s.target as Callable).call() if s.has("target") else null
	var show := target != null and is_instance_valid(target) and target.is_visible_in_tree()
	_marker.visible = show
	_arrow.visible = show
	if show:
		_pulse += delta * 5.0
		var r := target.get_global_rect().grow(5.0 + 2.0 * sin(_pulse))
		_marker.global_position = r.position
		_marker.size = r.size
		_marker.modulate.a = 0.65 + 0.35 * sin(_pulse)
		# Arrow above the target (below it when the target is near the top of the screen).
		var below := r.position.y < 140.0
		_arrow.down = not below
		var bob := absf(sin(_pulse * 0.8)) * 12.0
		var x := r.get_center().x - _arrow.size.x * 0.5
		_arrow.global_position = Vector2(x, r.end.y + 6.0 + bob) if below else Vector2(x, r.position.y - _arrow.size.y - 6.0 - bob)
		_arrow.queue_redraw()
	_timer += delta
	if _timer < 0.3:
		return
	_timer = 0.0
	if (s.done as Callable).is_valid() and bool((s.done as Callable).call()):
		_advance()


## Big yellow cartoon arrow.
class Arrow extends Control:
	var down := true

	func _init() -> void:
		size = Vector2(54, 62)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.32, 0), Vector2(w * 0.68, 0), Vector2(w * 0.68, h * 0.5), Vector2(w, h * 0.5),
			Vector2(w * 0.5, h), Vector2(0, h * 0.5), Vector2(w * 0.32, h * 0.5)])
		if not down:
			for i in pts.size():
				pts[i] = Vector2(pts[i].x, h - pts[i].y)
		var shadow := PackedVector2Array()
		for p in pts:
			shadow.append(p + Vector2(3, 4))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
		draw_colored_polygon(pts, Color(1.0, 0.82, 0.15))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.2, 0.12, 0.05), 3.0, true)
