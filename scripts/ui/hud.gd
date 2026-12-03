extends CanvasLayer
## In-game interface: top status bar, construction menu, building info, dashboard, events,
## notifications, cursor tooltip and menus. Reads city state; sends commands to the systems.

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City
var root: Control
var _money: Label
var _money_rate: Label
var _pop: Label
var _happy: Label
var _power: Label
var _water: Label
var _food: Label
var _date: Label
var _speed_buttons: Array[Button] = []
var _goal: RichTextLabel
var _tooltip: PanelContainer
var _tooltip_label: Label
var _feed: VBoxContainer
var _overlay_mode := ""
var _overlay_buttons: Dictionary = {}

var build_menu: BuildMenu
var info_panel: InfoPanel
var dashboard: Dashboard
var dialogs: Dialogs
var dashboard_button: Button
var tutorial: Tutorial


func setup(p_city: City) -> void:
	city = p_city
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = K.theme()
	add_child(root)
	_build_top_bar()
	_build_goal_tracker()
	_build_feed()
	_build_overlay_bar()
	var dm := DraftMarks.new()
	root.add_child(dm)
	dm.setup(city)
	build_menu = BuildMenu.new()
	root.add_child(build_menu)
	build_menu.setup(city)
	info_panel = InfoPanel.new()
	root.add_child(info_panel)
	info_panel.setup(city)
	dashboard = Dashboard.new()
	root.add_child(dashboard)
	dashboard.setup(city)
	dialogs = Dialogs.new()
	root.add_child(dialogs)
	dialogs.setup(city, self)
	_build_tooltip()
	if not city.showcase and (Game.tutorial_requested or (not Game.tutorial_done and city.clock.day == 0)):
		start_tutorial()
	Game.tutorial_requested = false
	city.notified.connect(_on_notified)
	city.construction.hover_info.connect(_on_hover_info)
	city.construction.feedback.connect(func(t: String, ok: bool) -> void: _on_notified(t, "good" if ok else "error"))
	city.clock.speed_changed.connect(func(_s: int) -> void: _refresh_speed())
	city.clock.day_passed.connect(func(_d: int) -> void: refresh())
	city.economy.money_changed.connect(func(_m: float) -> void: _refresh_money())
	city.economy.month_closed.connect(func(r: Dictionary) -> void:
		_on_notified("Monthly report: %s net" % K.signed_money(r.net), "good" if float(r.net) >= 0 else "warning"))
	city.events.event_started.connect(dialogs.show_event)
	city.game_over.connect(dialogs.show_game_over)
	city.diplomacy.proposal.connect(dialogs.show_proposal)
	city.culture.culture_victory.connect(dialogs.show_victory)
	Sound.play_music()
	refresh()
	_refresh_speed()
	_on_notified("Welcome to %s! Zone homes, connect roads and keep the lights on." % city.city_name, "info")


func start_tutorial() -> void:
	if tutorial and is_instance_valid(tutorial):
		return
	tutorial = Tutorial.new()
	root.add_child(tutorial)
	tutorial.setup(city, self)


# ---------------------------------------------------------------- top bar
func _build_top_bar() -> void:
	var bar := K.panel()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 58
	root.add_child(bar)
	var h := K.hbox(16)
	bar.add_child(h)
	var tb := K.vbox(0)
	tb.add_child(K.title("Project Atlas", 20))
	tb.add_child(K.caption("Sheet 01 · " + city.city_name, 11))
	h.add_child(tb)
	h.add_child(VSeparator.new())
	_money = _stat(h, "MONEY", "Your budget. Click for the finance dashboard.", func() -> void: dashboard.open_page("Economy"))
	_money_rate = K.mono("", 13, K.MUTED)
	h.add_child(_money_rate)
	_pop = _stat(h, "CITIZENS", "Population / housing.", func() -> void: dashboard.open_page("Population"))
	_happy = _stat(h, "HAPPINESS", "Citizen satisfaction. Click to see why.", func() -> void: dashboard.open_page("Population"))
	_power = _stat(h, "POWER", "Electricity used / produced (MW per day).", func() -> void: dashboard.open_page("Resources"))
	_water = _stat(h, "WATER", "Water used / produced (m³ per day).", func() -> void: dashboard.open_page("Resources"))
	_food = _stat(h, "FOOD", "Food in storage (t).", func() -> void: dashboard.open_page("Resources"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spacer)
	_date = K.mono("", 16, K.TEXT)
	h.add_child(_date)
	var speeds := ["II", ">", ">>", ">>>"]
	for i in 4:
		var s := i
		var b := K.button(speeds[i], func() -> void: city.clock.set_speed(s), ["Pause (Space)", "Normal speed (1)", "Fast (2)", "Very fast (3)"][i])
		b.custom_minimum_size.x = 44
		_speed_buttons.append(b)
		h.add_child(b)
	dashboard_button = K.button("Dashboard", func() -> void: dashboard.toggle(), "City dashboard (Tab)")
	h.add_child(dashboard_button)
	h.add_child(K.button("Menu", func() -> void: dialogs.show_pause_menu(), "Pause menu (Esc)"))


func _stat(parent: HBoxContainer, caption: String, tip: String, on_click: Callable) -> Label:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(on_click)
	var v := K.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := K.caption(caption, 11)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	var val := K.mono("-", 16, K.TEXT)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(val)
	b.add_child(v)
	b.custom_minimum_size = Vector2(86, 38)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(b)
	return val


func refresh() -> void:
	if city == null:
		return
	_refresh_money()
	var p := city.population
	_pop.text = "%s / %s" % [K.num(p.population), K.num(p.housing)]
	_happy.text = "%d%%" % roundi(p.satisfaction)
	_happy.add_theme_color_override("font_color", K.GOOD if p.satisfaction >= 60 else (K.WARN if p.satisfaction >= 40 else K.BAD))
	var e: Dictionary = city.resources.stats[&"electricity"]
	_power.text = "%s / %s" % [K.num(e.demand), K.num(e.production)]
	_power.add_theme_color_override("font_color", K.BAD if float(e.shortage) > 0.01 else K.TEXT)
	var w: Dictionary = city.resources.stats[&"water"]
	_water.text = "%s / %s" % [K.num(w.demand), K.num(w.production)]
	_water.add_theme_color_override("font_color", K.BAD if float(w.shortage) > 0.01 else K.TEXT)
	var f: Dictionary = city.resources.stats[&"food"]
	_food.text = "%s t" % K.num(f.stock)
	_food.add_theme_color_override("font_color", K.BAD if city.resources.food_unmet > 0.01 else K.TEXT)
	_date.text = "%s  %s" % [city.clock.date_text(), city.daynight.clock_text()]
	_refresh_goal()
	if info_panel and info_panel.visible:
		info_panel.refresh()
	if _overlay_mode != "" and city.clock.day % 5 == 0:
		_apply_overlay()


func _refresh_money() -> void:
	var e := city.economy
	_money.text = City.fmt_money(e.money)
	_money.add_theme_color_override("font_color", K.BAD if e.money < 0 else K.TEXT)
	var rates := e.income_rates()
	var inc := 0.0
	for k: String in rates:
		inc += float(rates[k])
	var net := inc - e.maintenance_rate()
	_money_rate.text = "%s/mo" % K.signed_money(net)
	_money_rate.add_theme_color_override("font_color", K.GOOD if net >= 0 else K.BAD)


func _refresh_speed() -> void:
	for i in _speed_buttons.size():
		var on := city.clock.speed == i
		_speed_buttons[i].add_theme_stylebox_override("normal", K.box(Color(0.55, 0.88, 1.0, 0.28) if on else Color(0, 0, 0, 0), 0, K.LINE if on else K.LINE_DIM))


# ---------------------------------------------------------------- goal + feed + tooltip
func _build_goal_tracker() -> void:
	var p := K.panel()
	p.position = Vector2(12, 70)
	p.custom_minimum_size = Vector2(340, 0)
	root.add_child(p)
	_goal = K.rich("", 15)
	_goal.custom_minimum_size = Vector2(320, 0)
	p.add_child(_goal)


func _refresh_goal() -> void:
	var g := city.progression.current_goal()
	if g.is_empty():
		_goal.text = "[b]OBJECTIVES COMPLETE[/b]  Keep growing your metropolis."
		return
	var prog := ""
	if g.check == "pop":
		prog = " (%s / %s)" % [K.num(city.population.population), K.num(float(g.value))]
	_goal.text = "[color=#8fdcff][b]OBJECTIVE %02d[/b][/color]   [b]%s[/b]\n%s[code]%s[/code]\n[color=#9fb9d6]Reward [code]%s[/code]  ·  %d / %d complete[/color]" % [city.progression.completed.size() + 1,
		g.title, g.text, prog, City.fmt_money(g.reward), city.progression.completed.size(), Progression.GOALS.size()]


func _build_feed() -> void:
	_feed = K.vbox(6)
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.offset_left = -430
	_feed.offset_right = -12
	_feed.offset_top = 70
	_feed.custom_minimum_size = Vector2(418, 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)


func _on_notified(text: String, kind: String) -> void:
	var colors := {"good": K.GOOD, "warning": K.WARN, "error": K.BAD, "info": K.ACCENT}
	var c: Color = colors.get(kind, K.ACCENT)
	var p := K.panel()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := K.hbox(10)
	var tag := K.caption({"good": "Note", "warning": "Check", "error": "Error", "info": "Memo"}.get(kind, "Memo"), 11, c)
	tag.custom_minimum_size.x = 44
	h.add_child(tag)
	var l := K.label(text, 15, K.TEXT, true)
	l.custom_minimum_size.x = 340
	h.add_child(l)
	p.add_child(h)
	_feed.add_child(p)
	_feed.move_child(p, 0)
	while _feed.get_child_count() > 5:
		var old := _feed.get_child(_feed.get_child_count() - 1)
		_feed.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(7.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)
	if kind == "warning":
		Sound.play("warning")
	elif kind == "good":
		Sound.play("notify")


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.add_theme_stylebox_override("panel", K.box(K.PAPER_DARK, 0, K.LINE))
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label = K.mono("", 14)
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)
	_tooltip.visible = false
	root.add_child(_tooltip)


func _on_hover_info(text: String, ok: bool) -> void:
	_tooltip.visible = text != ""
	_tooltip_label.text = text
	_tooltip_label.add_theme_color_override("font_color", K.TEXT if ok else Color(1, 0.7, 0.66))
	_tooltip.reset_size()


func _process(_delta: float) -> void:
	if _tooltip and _tooltip.visible:
		var m := root.get_local_mouse_position()
		_tooltip.position = (m + Vector2(22, 18)).clamp(Vector2.ZERO, root.size - _tooltip.size)


# ---------------------------------------------------------------- overlays
func _build_overlay_bar() -> void:
	var v := K.vbox(4)
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.offset_left = 12
	v.offset_top = -80
	root.add_child(v)
	v.add_child(K.caption("Map layers", 11))
	for mode: String in ["Traffic", "Pollution", "Services", "Roads", "Land value"]:
		var m := mode
		var b := K.button(mode, func() -> void: set_overlay("" if _overlay_mode == m else m),
			{"Traffic": "Show congestion on every street: green free, red jammed", "Pollution": "Show air pollution", "Services": "Show health/education/safety/fire coverage",
			"Roads": "Show road connection: red = no access", "Land value": "Show how attractive each area is"}[mode])
		b.custom_minimum_size.x = 130
		b.add_theme_stylebox_override("normal", K.box(Color(K.PAPER, 0.75), 0, K.LINE_DIM))
		_overlay_buttons[mode] = b
		v.add_child(b)


func set_overlay(mode: String) -> void:
	_overlay_mode = mode
	for k: String in _overlay_buttons:
		var on := k == mode
		(_overlay_buttons[k] as Button).add_theme_stylebox_override("normal", K.box(Color(0.55, 0.88, 1.0, 0.28) if on else Color(K.PAPER, 0.75), 0, K.LINE if on else K.LINE_DIM))
	_apply_overlay()


func _apply_overlay() -> void:
	city.traffic.show_overlay(_overlay_mode == "Traffic")
	var values := {}
	var color := Color(1.0, 0.3, 0.1)
	var g := city.buildings.grid
	match _overlay_mode:
		"Pollution":
			for y in g.size.y:
				for x in g.size.x:
					var v := city.environment.pollution_at_cell(Vector2i(x, y)) / 12.0
					if v > 0.02:
						values[Vector2i(x, y)] = v
		"Services":
			color = Color(0.3, 0.7, 1.0)
			for b: Building in city.buildings.buildings.values():
				if b.def.service in [&"health", &"education", &"safety", &"fire"] and b.state == Building.State.OPERATING:
					var c := Vector2(b.origin) + Vector2(b.area()) * 0.5
					var r := b.def.service_radius
					for y in range(int(c.y) - r, int(c.y) + r + 1):
						for x in range(int(c.x) - r, int(c.x) + r + 1):
							if g.in_map(Vector2i(x, y)) and c.distance_to(Vector2(x, y) + Vector2(0.5, 0.5)) <= r:
								values[Vector2i(x, y)] = minf(float(values.get(Vector2i(x, y), 0.0)) + 0.25, 1.0)
		"Roads":
			color = Color(1.0, 0.2, 0.2)
			for b: Building in city.buildings.buildings.values():
				var bad := not city.infrastructure.has_access(b) if not b.def.is_road() else not city.infrastructure.connected.has(b.origin)
				for c in b.cells():
					values[c] = 1.0 if bad else 0.05
		"Land value":
			color = Color(0.2, 0.6, 1.0)
			for y in g.size.y:
				for x in g.size.x:
					var c := Vector2i(x, y)
					if not g.is_owned(c):
						continue
					values[c] = land_value(c)
	city.terrain.set_overlay(values, color)


## 0..1 attractiveness: services nearby + greenery - pollution + road access.
func land_value(c: Vector2i) -> float:
	var v := 0.35 - city.environment.pollution_at_cell(c) * 0.05
	var bi := city.environment._index(Vector2(c) / EnvironmentManager.BLOCK)
	v += minf(city.environment.green[bi] * 0.08, 0.3)
	if city.infrastructure.is_cell_connected_road_adjacent(c):
		v += 0.15
	return clampf(v, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_TAB:
			dashboard.toggle()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("sim_pause"):
		city.clock.toggle_pause()
	elif event.is_action_pressed("sim_speed_1"):
		city.clock.set_speed(1)
	elif event.is_action_pressed("sim_speed_2"):
		city.clock.set_speed(2)
	elif event.is_action_pressed("sim_speed_3"):
		city.clock.set_speed(3)
	elif event.is_action_pressed("cancel"):
		var c := city.construction
		if c.tool != ConstructionController.Tool.SELECT or c.selected:
			c.cancel()
		elif dashboard.visible:
			dashboard.visible = false
		elif not dialogs.is_open():
			dialogs.show_pause_menu()
		get_viewport().set_input_as_handled()
