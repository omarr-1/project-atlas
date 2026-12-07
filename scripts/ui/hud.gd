class_name HUD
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
var _refresh_queued := false
var _builders: Label
var _xp_level: Label
var _xp_bar: ProgressBar
var _xp_star: Control
var _supplies: Label
var _supplies_box: Control
var _layers_box: Control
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
var bubbles: BuildingBubbles


func setup(p_city: City) -> void:
	city = p_city
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = K.theme()
	add_child(root)
	bubbles = BuildingBubbles.new()
	root.add_child(bubbles)
	bubbles.setup(city, self)
	_build_top_bar()
	_build_goal_tracker()
	_build_feed()
	_build_overlay_bar()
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
	elif not city.showcase and Game.new_game_intro:
		# Every new game opens with the story cards; only the tutorial adds the guided steps.
		start_tutorial(true)
	Game.new_game_intro = false
	Game.tutorial_requested = false
	city.notified.connect(_on_notified)
	city.construction.hover_info.connect(_on_hover_info)
	city.construction.feedback.connect(func(t: String, ok: bool) -> void: _on_notified(t, "good" if ok else "error"))
	city.clock.speed_changed.connect(func(_s: int) -> void: _refresh_speed())
	# Refresh a few frames after the day tick, not on the same (already busy) frame.
	city.clock.day_passed.connect(func(_d: int) -> void:
		if not _refresh_queued:
			_refresh_queued = true
			get_tree().create_timer(0.06).timeout.connect(func() -> void:
				_refresh_queued = false
				refresh()))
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
	_on_notified("Welcome to %s! Build homes and shops, connect roads and keep supplies at 100%%." % city.city_name, "info")


# ---------------------------------------------------------------- maths
## Upgrading asks a maths problem first. Right answer: upgrade + part of the price back.
## Wrong answer: nothing is spent; try another problem whenever you like.
func foundation_check(b: Building) -> void:
	if b == null or not is_instance_valid(b):
		return
	var info := city.construction.upgrade_info(b)
	if info.has("error"):
		city.notify(String(info.error), "error")
		return
	var cost := float(info.cost)
	if not city.economy.can_afford(cost):
		city.notify("Not enough money for this upgrade (%s)" % City.fmt_money(cost), "error")
		return
	if city.builders.free_count() <= 0:
		city.notify("All builders are busy. Tap a timer to speed it up, or build a Builder's Hut.", "error")
		return
	var p := city.rewards.new_problem(b.def.display_name, b.level)
	dialogs.show_math(p, {
		"title": "Foundation check", "color": K.BTN_ORANGE,
		"intro": "Level %d %s: %s, %s of builder work. Get the foundation right and get %d%% back!" % [int(info.level), b.def.display_name,
			City.fmt_money(cost), TownHallRules.time_text(float(info.time)), roundi(RewardsManager.FOUNDATION_REFUND * 100)],
		"on_answer": func(ok: bool) -> String:
			var mult := city.rewards.record(ok)
			if not ok:
				return "No money was spent. The foundation must be right before we build!"
			var why := city.construction.upgrade(b)
			if why != "":
				return why
			var back := roundf(cost * RewardsManager.FOUNDATION_REFUND * mult)
			city.economy.earn(back, "other")
			return "A builder is on it! Perfect foundation: %s back%s. Tap the timer to speed it up." % [City.fmt_money(back),
				" (streak bonus!)" if mult > 1.0 else ""],
		"on_retry": func() -> void: foundation_check(b)})


## The builder timer: a maths problem that halves the time left.
func speed_up(b: Building) -> void:
	if b == null or not is_instance_valid(b) or city.builders.job_of(b).is_empty():
		return
	var p := city.rewards.new_problem(b.def.display_name, b.level)
	var left := float(city.builders.job_of(b).left)
	dialogs.show_math(p, {
		"title": "Speed it up!", "color": K.BTN_GREEN,
		"intro": "The builders need a quick calculation. Right answer: %s left becomes %s!" % [
			TownHallRules.time_text(left), TownHallRules.time_text(left * 0.5 if left >= 15.0 else 0.0)],
		"on_answer": func(ok: bool) -> String:
			city.rewards.record(ok)
			if not ok:
				return "Not quite. The builders keep working at normal speed."
			var saved := city.builders.speed_up(b)
			return "Great work! You saved %s." % TownHallRules.time_text(saved),
		"on_retry": func() -> void: speed_up(b)})


## The "?" bubble: an optional maths problem with a cash reward.
func brain_teaser(b: Building) -> void:
	var lv := city.rewards.level(b.level)
	var p := city.rewards.new_problem(b.def.display_name, b.level)
	var reward := city.rewards.teaser_reward(lv)
	dialogs.show_math(p, {
		"title": "Brain teaser", "color": K.BTN_BLUE,
		"intro": "Solve it for %s (×1.25 on a streak of 3)." % City.fmt_money(reward),
		"on_answer": func(ok: bool) -> String:
			var money := city.rewards.finish_teaser(ok, lv)
			return "You earned %s!" % City.fmt_money(money) if ok else "The teaser is gone, but another one will appear soon."})


func start_tutorial(intro_only: bool = false) -> void:
	if tutorial and is_instance_valid(tutorial):
		return
	tutorial = Tutorial.new()
	tutorial.intro_only = intro_only
	root.add_child(tutorial)
	tutorial.setup(city, self)


# ---------------------------------------------------------------- top bar
const PILL_BAD := Color(1.0, 0.5, 0.45)
const PILL_WARN := Color(1.0, 0.85, 0.35)
const PILL_GOOD := Color(0.65, 1.0, 0.5)
var _happy_icon: GameIcon


func _build_top_bar() -> void:
	# Left: city badge (name, date and time) and the speed buttons.
	var left := K.hbox(10)
	left.position = Vector2(12, 10)
	root.add_child(left)
	var badge := PanelContainer.new()
	var bsb := K.button_box(K.BTN_BLUE)
	bsb.content_margin_left = 14
	bsb.content_margin_right = 16
	badge.add_theme_stylebox_override("panel", bsb)
	var bh := K.hbox(8)
	badge.add_child(bh)
	# Mayor level: a star with the level number, XP bar under the name.
	var star := Control.new()
	star.custom_minimum_size = Vector2(38, 38)
	star.add_child(GameIcon.new("star", 38))
	_xp_level = K.outlined(K.title("1", 15), 5)
	_xp_level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xp_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star.add_child(_xp_level)
	star.tooltip_text = "Mayor level"
	_xp_star = star
	bh.add_child(star)
	var bv := K.vbox(-2)
	bv.add_child(K.outlined(K.title(city.city_name, 17), 6))
	_date = K.outlined(K.label("", 14), 5)
	bv.add_child(_date)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(130, 7)
	_xp_bar.max_value = 1.0
	var bg := K.box(Color(0.1, 0.1, 0.2, 0.6), 3)
	var fg := K.box(Color(0.55, 0.9, 1.0), 3)
	_xp_bar.add_theme_stylebox_override("background", bg)
	_xp_bar.add_theme_stylebox_override("fill", fg)
	bv.add_child(_xp_bar)
	city.xp.changed.connect(_refresh_xp)
	bh.add_child(bv)
	left.add_child(badge)
	var speeds := ["", "", "", ""]
	var speed_icons := ["pause", "right", "fastForward", "next"]
	for i in 4:
		var s := i
		var b := K.button(speeds[i], func() -> void: city.clock.set_speed(s), ["Pause (Space)", "Normal speed (1)", "Fast (2)", "Very fast (3)"][i], K.BTN_GREEN)
		b.custom_minimum_size = Vector2(46, 46)
		K.with_icon(b, speed_icons[i], 22)
		_speed_buttons.append(b)
		left.add_child(b)
	# Right: resource pills, then the dashboard and menu buttons.
	var right := K.hbox(4)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.position = Vector2(-12, 10)
	right.offset_left = -1200
	right.offset_right = -12
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	_money = _pill(right, "coin", 150, "Your budget. Click for the finance dashboard.", func() -> void: dashboard.open_page("Economy"))
	_money_rate = K.outlined(K.label("", 12), 4)
	_money_rate.position = Vector2(44, 40)
	_money.get_parent().get_parent().add_child(_money_rate)
	_pop = _pill(right, "citizen", 128, "Citizens / homes. Click for the population dashboard.", func() -> void: dashboard.open_page("Population"))
	_happy = _pill(right, "smile", 92, "Happiness. Click to see why.", func() -> void: dashboard.open_page("Population"))
	_happy_icon = _happy.get_parent().get_parent().get_child(1) as GameIcon
	# One "Supplies" meter instead of power / water / food: the share of needs that is met.
	_supplies = _pill(right, "crate", 108, "Supplies: power, water and food.", func() -> void: dashboard.open_page("Resources"))
	_supplies_box = _supplies.get_parent()
	# Builders: free / total (Clash-style). Click: look at the next building being worked on.
	_builders = _pill(right, "hammer", 84, "Builders: free / total. Each build or upgrade needs one.", func() -> void:
		if not city.builders.jobs.is_empty():
			var b: Building = city.buildings.buildings.get(int(city.builders.jobs[0].uid))
			if b:
				city.camera_rig.focus(b.global_position, -1.0, false)
		else:
			city.notify("All builders are free. Build or upgrade something!", "info"))
	city.builders.jobs_changed.connect(func() -> void: _refresh_builders())
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	right.add_child(gap)
	dashboard_button = K.button("Dashboard", func() -> void: dashboard.toggle(), "City dashboard (Tab)", K.BTN_ORANGE)
	dashboard_button.custom_minimum_size.y = 46
	K.with_icon(dashboard_button, "barsVertical", 18)
	right.add_child(dashboard_button)
	var mb := K.button("Menu", func() -> void: dialogs.show_pause_menu(), "Pause menu (Esc)", K.BTN_GREY)
	mb.custom_minimum_size.y = 46
	K.with_icon(mb, "menuGrid", 18)
	right.add_child(mb)


func _refresh_builders() -> void:
	if _builders == null:
		return
	var f := city.builders.free_count()
	_builders.text = "%d/%d" % [f, city.builders.total()]
	_builders.add_theme_color_override("font_color", PILL_GOOD if f > 0 else PILL_WARN)


func _refresh_xp() -> void:
	if _xp_level == null:
		return
	_xp_level.text = str(city.xp.level)
	_xp_bar.value = city.xp.progress()
	_xp_star.tooltip_text = "Mayor level %d · %d / %d XP to the next level.\nBuild, upgrade, collect and solve maths to earn XP." % [
		city.xp.level, city.xp.xp, MayorXP.needed(city.xp.level)]


## How well power, water and food needs are met (0..1, the worst of the three) + a summary.
func supplies() -> Dictionary:
	var r := city.resources
	var e: Dictionary = r.stats[&"electricity"]
	var w: Dictionary = r.stats[&"water"]
	var power := 1.0 - clampf(float(e.shortage), 0.0, 1.0)
	var water := 1.0 - clampf(float(w.shortage), 0.0, 1.0)
	var food := 1.0 - clampf(r.food_unmet, 0.0, 1.0)
	var lines := PackedStringArray([
		"Power %d%%  (%s of %s MW used)" % [roundi(power * 100.0), K.num(e.demand), K.num(e.production)],
		"Water %d%%  (%s of %s m³)" % [roundi(water * 100.0), K.num(w.demand), K.num(w.production)],
		"Food %d%%  (%s t stored)" % [roundi(food * 100.0), K.num((r.stats[&"food"] as Dictionary).stock)]])
	var worst := "power" if power <= minf(water, food) else ("water" if water <= food else "food")
	return {"level": minf(power, minf(water, food)), "text": "\n".join(lines), "worst": worst}


## A resource "pill": round icon over the left end of a dark bar holding the value.
func _pill(parent: HBoxContainer, icon: String, width: float, tip: String, on_click: Callable) -> Label:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, 46)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := Button.new()
	bar.focus_mode = Control.FOCUS_NONE
	bar.tooltip_text = tip
	bar.pressed.connect(func() -> void:
		Sound.play("click")
		on_click.call())
	var sb := K.box(Color(0.1, 0.08, 0.07, 0.72), 12, K.OUTLINE)
	sb.set_border_width_all(2)
	for st in ["normal", "hover", "pressed"]:
		var x := sb.duplicate() as StyleBoxFlat
		if st == "hover":
			x.bg_color = Color(0.2, 0.16, 0.13, 0.85)
		bar.add_theme_stylebox_override(st, x)
	bar.position = Vector2(16, 8)
	bar.size = Vector2(width - 18, 32)
	holder.add_child(bar)
	holder.add_child(GameIcon.new(icon, 40))
	var val := K.outlined(K.title("-", 13), 5)
	val.position = Vector2(30, 7)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(val)
	parent.add_child(holder)
	return val


func refresh() -> void:
	if city == null:
		return
	_refresh_money()
	var p := city.population
	_pop.text = "%s/%s" % [K.num(p.population), K.num(p.housing)]
	_happy.text = "%d%%" % roundi(p.satisfaction)
	_happy.add_theme_color_override("font_color", PILL_GOOD if p.satisfaction >= 60 else (PILL_WARN if p.satisfaction >= 40 else PILL_BAD))
	if _happy_icon:
		_happy_icon.mood = p.satisfaction / 100.0
		_happy_icon.queue_redraw()
	_refresh_builders()
	_refresh_xp()
	var cap := city.economy.money_cap()
	_money.get_parent().tooltip_text = "Money: %s of %s the vaults can hold.\nTown Hall level and Treasuries raise the limit. Click for the finance dashboard." % [
		City.fmt_money(city.economy.money), City.fmt_money(cap)]
	if city.economy.money >= cap * 0.98:
		_money.add_theme_color_override("font_color", PILL_WARN)
	var sup := supplies()
	_supplies.text = "%d%%" % roundi(float(sup.level) * 100.0)
	_supplies.add_theme_color_override("font_color", PILL_GOOD if float(sup.level) >= 0.99 else (PILL_WARN if float(sup.level) >= 0.8 else PILL_BAD))
	_supplies_box.tooltip_text = "Supplies %d%%\n%s\nClick for details." % [roundi(float(sup.level) * 100.0), sup.text]
	_date.text = "%s  ·  %s" % [city.clock.date_text(), city.daynight.clock_text()]
	_refresh_goal()
	if info_panel and info_panel.visible:
		info_panel.auto_refresh()
	if _overlay_mode != "" and city.clock.day % 5 == 0:
		_apply_overlay()


func _refresh_money() -> void:
	var e := city.economy
	_money.text = City.fmt_money(e.money)
	_money.add_theme_color_override("font_color", PILL_BAD if e.money < 0 else Color.WHITE)
	var rates := e.income_rates()
	var inc := 0.0
	for k: String in rates:
		inc += float(rates[k])
	var net := inc - e.maintenance_rate()
	_money_rate.text = "%s/mo" % K.signed_money(net)
	_money_rate.add_theme_color_override("font_color", PILL_GOOD if net >= 0 else PILL_BAD)


func _refresh_speed() -> void:
	for i in _speed_buttons.size():
		var on := city.clock.speed == i
		K.set_active(_speed_buttons[i], on)


# ---------------------------------------------------------------- goal + feed + tooltip
func _build_goal_tracker() -> void:
	var p := K.panel()
	p.position = Vector2(12, 76)
	p.custom_minimum_size = Vector2(340, 0)
	root.add_child(p)
	_goal = K.rich("", 15)
	_goal.custom_minimum_size = Vector2(320, 0)
	p.add_child(_goal)


func _refresh_goal() -> void:
	var g := city.progression.current_goal()
	if g.is_empty():
		_goal.text = "[b]All goals complete![/b]  Keep growing your metropolis."
		return
	var prog := ""
	if g.check == "pop":
		prog = " (%s / %s)" % [K.num(city.population.population), K.num(float(g.value))]
	_goal.text = "[color=#2a7fd8][b]Goal %d[/b][/color]   [b]%s[/b]\n%s[code]%s[/code]\n[color=#3d9b28]Reward [code]%s[/code][/color]  [color=#80705f]·  %d / %d done[/color]" % [city.progression.completed.size() + 1,
		g.title, g.text, prog, City.fmt_money(g.reward), city.progression.completed.size(), Progression.GOALS.size()]


func _build_feed() -> void:
	_feed = K.vbox(6)
	# News pops up at the top centre, under the resource pills.
	_feed.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_feed.offset_left = -230
	_feed.offset_right = 230
	_feed.offset_top = 76
	_feed.custom_minimum_size = Vector2(460, 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)


func _on_notified(text: String, kind: String) -> void:
	var colors := {"good": K.GOOD, "warning": K.WARN, "error": K.BAD, "info": K.ACCENT}
	var c: Color = colors.get(kind, K.ACCENT)
	var p := K.panel()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := K.hbox(10)
	var tag := K.stamp({"good": "Nice!", "warning": "Heads up", "error": "Oops", "info": "News"}.get(kind, "News"), c, 0.0)
	tag.custom_minimum_size.x = 96
	h.add_child(tag)
	var l := K.label(text, 15, K.TEXT, true)
	l.custom_minimum_size.x = 300
	h.add_child(l)
	p.add_child(h)
	_feed.add_child(p)
	_feed.move_child(p, 0)
	while _feed.get_child_count() > 3:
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
	_tooltip.add_theme_stylebox_override("panel", K.box(K.PAPER, 10, K.LINE))
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label = K.mono("", 14)
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)
	_tooltip.visible = false
	root.add_child(_tooltip)


func _on_hover_info(text: String, ok: bool) -> void:
	_tooltip.visible = text != ""
	_tooltip_label.text = text
	_tooltip_label.add_theme_color_override("font_color", K.TEXT if ok else K.BAD)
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
	v.offset_top = 0
	root.add_child(v)
	var lb := K.button("Layers", func() -> void:
		_layers_box.visible = not _layers_box.visible
		if not _layers_box.visible:
			set_overlay(""), "Map layers: traffic, pollution, services...", K.BTN_GREY)
	K.with_icon(lb, "zoomIn", 18)
	lb.custom_minimum_size = Vector2(130, 44)
	v.add_child(lb)
	var list := K.vbox(4)
	list.visible = false
	_layers_box = list
	v.add_child(list)
	for mode: String in ["Traffic", "Pollution", "Services", "Roads", "Land value"]:
		var m := mode
		var b := K.button(mode, func() -> void: set_overlay("" if _overlay_mode == m else m),
			{"Traffic": "Show congestion on every street: green free, red jammed", "Pollution": "Show air pollution", "Services": "Show health/education/safety/fire coverage",
			"Roads": "Show road connection: red = no access", "Land value": "Show how attractive each area is"}[mode])
		b.custom_minimum_size.x = 130
		K.color_button(b, K.BTN_GREY)
		_overlay_buttons[mode] = b
		list.add_child(b)


func set_overlay(mode: String) -> void:
	_overlay_mode = mode
	for k: String in _overlay_buttons:
		var on := k == mode
		K.set_active(_overlay_buttons[k] as Button, on)
	_apply_overlay()


func _apply_overlay() -> void:
	city.traffic.show_overlay(_overlay_mode == "Traffic")
	var values := {}
	var color := Color(1.0, 0.3, 0.1)
	var g := city.buildings.grid
	match _overlay_mode:
		"Pollution":
			for y in range(g.origin.y, g.origin.y + g.size.y):
				for x in range(g.origin.x, g.origin.x + g.size.x):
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
			for y in range(g.origin.y, g.origin.y + g.size.y):
				for x in range(g.origin.x, g.origin.x + g.size.x):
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
