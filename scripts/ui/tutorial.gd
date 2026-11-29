class_name Tutorial
extends PanelContainer
## Guided introduction for new mayors. A memo on the left walks through the basics one step
## at a time; each step finishes by itself when the player does the thing (or with "Next"),
## and a pulsing drafting mark points at the button to use. Events and rival envoys are held
## back until the tutorial ends. Started from the main menu or on the very first new city.

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City
var hud: Node
var step := -1
var _title: Label
var _text: Label
var _caption: Label
var _next: Button
var _marker: Panel
var _snap: Dictionary = {}
var _timer := 0.0
var _pulse := 0.0
var _steps: Array[Dictionary] = []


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
	_text = K.label("", 14, K.TEXT, true)
	_text.custom_minimum_size.x = 346
	v.add_child(_text)
	var row := K.hbox(8)
	v.add_child(row)
	_next = K.button("Next", func() -> void: _advance())
	row.add_child(_next)
	row.add_child(K.button("End tutorial", finish, "You can replay it from the main menu"))
	_marker = Panel.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mk := K.box(Color(0, 0, 0, 0), 0, K.WARN)
	mk.set_border_width_all(3)
	_marker.add_theme_stylebox_override("panel", mk)
	_marker.visible = false
	(hud.root as Control).add_child(_marker)
	_define_steps()
	city.tutorial_active = true
	city.events.enabled = false
	city.buildings.building_moved.connect(func(_b: Building) -> void: _snap["moved"] = true)
	_advance()


func _define_steps() -> void:
	var bm: BuildMenu = hud.build_menu
	var T: Dictionary = ConstructionController.Tool
	_steps = [
		{"title": "Welcome, Mayor", "text": "This is your city: a town hall, a few homes and a street that connects to the highway. Your job is to grow it into a metropolis — and to outshine three rival cities.\nThis short guide shows you the essentials. Press Next.",
			"done": Callable()},
		{"title": "Look around", "text": "Move the camera with W A S D (or the arrow keys).\nRotate with Q / E or by dragging with the right mouse button.\nZoom with the mouse wheel.\n\nTry it now.",
			"start": func() -> void: _snap.cam = [city.camera_rig.target, city.camera_rig.yaw, city.camera_rig.distance],
			"done": func() -> bool:
				var c: Array = _snap.cam
				return (city.camera_rig.target as Vector3).distance_to(c[0]) > 10.0 or absf(city.camera_rig.yaw - float(c[1])) > 0.4 or absf(city.camera_rig.distance - float(c[2])) > 15.0},
		{"title": "Build a road", "text": "Everything needs road access. Click ROADS (or press T), then press and drag on the ground, starting next to the existing street. Roads also carry power and water.",
			"target": func() -> Control: return bm._tool_buttons.get(T.ROAD),
			"start": func() -> void: _snap.roads = city.buildings.count(&"road"),
			"done": func() -> bool: return city.buildings.count(&"road") >= int(_snap.roads) + 3},
		{"title": "Zone homes", "text": "You don't build every house yourself. Open ZONES, choose Residential and drag over empty land next to your road. Developers will build homes there when people want to move in (watch the R bar, bottom right).",
			"target": func() -> Control: return bm._tab_buttons.get("Zones"),
			"start": func() -> void: _snap.zoned = _zoned(),
			"done": func() -> bool: return _zoned() >= int(_snap.zoned) + 4},
		{"title": "Place a building your way", "text": "Open PARKS & GREEN and pick the Pocket Park. Before you click to place it, press R to turn it — you choose exactly where and which way every building goes. Red means the spot is blocked.",
			"target": func() -> Control: return bm._tab_buttons.get("Parks & green"),
			"start": func() -> void: _snap.built = _player_buildings(),
			"done": func() -> bool: return _player_buildings() > int(_snap.built)},
		{"title": "Move & rotate", "text": "Changed your mind? Click any building (SELECT tool) to open its sheet. ROTATE turns it where it stands (or press R). MOVE (or press M) picks it up so you can put it somewhere else.\n\nMove or rotate a building now.",
			"target": func() -> Control: return bm._tool_buttons.get(T.SELECT),
			"start": func() -> void: _snap.moved = false,
			"done": func() -> bool: return bool(_snap.get("moved", false))},
		{"title": "Power & water", "text": "The top bar shows POWER and WATER: used / produced. The region lends you a little of each, but a growing city needs its own. Under UTILITIES build a power plant, and water pumps on the river bank. Shortages switch buildings off!",
			"target": func() -> Control: return bm._tab_buttons.get("Utilities"),
			"start": func() -> void: _snap.util = _count_cat(BuildingDef.Category.UTILITIES),
			"done": func() -> bool: return _count_cat(BuildingDef.Category.UTILITIES) > int(_snap.util)},
		{"title": "Time & the dashboard", "text": "Pause with Space, speed up with the >> buttons (or 1 2 3).\nThe DASHBOARD (Tab) explains everything: money and taxes, why people are unhappy, resources, research and land. Open it now.",
			"target": func() -> Control: return hud.dashboard_button,
			"done": func() -> bool: return hud.dashboard.visible},
		{"title": "Wonders & rivals", "text": "Valoria, Korvath and Lumen grow on the horizon. In the dashboard, CULTURE shows the race for world wonders, and RIVALS lets you trade, sign pacts — or go to war. Open one of those pages.",
			"target": func() -> Control: return hud.dashboard._tabs.get("Rivals"),
			"done": func() -> bool: return hud.dashboard.visible and hud.dashboard.page in ["Rivals", "Culture"]},
		{"title": "You're ready", "text": "Follow the OBJECTIVE at the top left for rewards, keep people happy and the budget positive, and build wonders before your rivals do.\nGood luck, Mayor!",
			"done": Callable()},
	]


func _zoned() -> int:
	var n := 0
	for c: Vector2i in city.zoning.zones:
		if city.zoning.zones[c] == ZoningManager.Zone.RESIDENTIAL:
			n += 1
	return n


func _player_buildings() -> int:
	var n := 0
	for b: Building in city.buildings.buildings.values():
		if not b.private and not b.def.is_road():
			n += 1
	return n


func _count_cat(cat: BuildingDef.Category) -> int:
	return city.buildings.buildings.values().filter(func(b: Building) -> bool: return b.def.category == cat).size()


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
	Game.tutorial_done = true
	Game.save_settings()
	_marker.queue_free()
	queue_free()


func _process(delta: float) -> void:
	if step < 0 or step >= _steps.size():
		return
	var s: Dictionary = _steps[step]
	# Pointer on the button to use.
	var target: Control = (s.target as Callable).call() if s.has("target") else null
	_marker.visible = target != null and target.is_visible_in_tree()
	if _marker.visible:
		_pulse += delta * 4.0
		var r := target.get_global_rect().grow(4.0 + 2.0 * sin(_pulse))
		_marker.global_position = r.position
		_marker.size = r.size
		_marker.modulate.a = 0.6 + 0.4 * sin(_pulse)
	_timer += delta
	if _timer < 0.3:
		return
	_timer = 0.0
	if (s.done as Callable).is_valid() and bool((s.done as Callable).call()):
		_advance()
