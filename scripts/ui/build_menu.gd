class_name BuildMenu
extends Control
## Bottom construction bar: tools (select / roads / bulldoze), category tabs and a tray of
## building cards with price, size, key numbers and lock reasons. Also shows R/C/I demand.

const K := preload("res://scripts/ui/ui_kit.gd")
const TABS := ["Zones", "Residential", "Commercial", "Industrial", "Public services", "Parks & green", "Utilities", "Tech", "Wonders"]

var city: City
var _tray: PanelContainer
var _cards: HBoxContainer
var _tab_buttons: Dictionary = {}
var _tool_buttons: Dictionary = {}
var _current_tab := ""
var _demand_bars: Dictionary = {}


func setup(p_city: City) -> void:
	city = p_city
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -72
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := PanelContainer.new()
	var bsb := K.box(Color(0.1, 0.08, 0.07, 0.55), 16)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 10
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", bsb)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_bottom = -6
	add_child(bar)
	var h := K.hbox(6)
	bar.add_child(h)
	for t: Array in [["Select", ConstructionController.Tool.SELECT, "Inspect buildings (Esc)"],
			["Roads", ConstructionController.Tool.ROAD, "Drag to build roads (T)"],
			["Avenue", ConstructionController.Tool.AVENUE, "Drag along a street to make it a four-lane avenue: 2.5× the traffic"],
			["Bulldoze", ConstructionController.Tool.DEMOLISH, "Click or drag to demolish (X)"]]:
		var tool: int = t[1]
		var tool_color: Color = {ConstructionController.Tool.SELECT: K.BTN_BLUE, ConstructionController.Tool.DEMOLISH: K.BTN_RED}.get(t[1], K.BTN_GREY)
		var b := K.button(t[0], func() -> void:
			if tool == ConstructionController.Tool.AVENUE:
				city.construction.start_avenue()
			elif tool == ConstructionController.Tool.ROAD:
				city.construction.start_build(Catalog.get_building(&"road"))
			else:
				city.construction.select_tool(tool)
			_close_tray(), t[2], tool_color)
		var tool_icon: String = {ConstructionController.Tool.SELECT: "zoomIn", ConstructionController.Tool.DEMOLISH: "trashcan"}.get(t[1], "")
		if tool_icon != "":
			K.with_icon(b, tool_icon, 18)
		_tool_buttons[tool] = b
		h.add_child(b)
	h.add_child(VSeparator.new())
	for tab: String in TABS:
		var tb := tab
		var short := {"Public services": "Services", "Parks & green": "Parks", "Residential": "Homes", "Commercial": "Shops", "Industrial": "Industry"}
		var tab_colors := {"Zones": K.BTN_PURPLE, "Residential": K.BTN_GREEN, "Commercial": K.BTN_BLUE, "Industrial": K.BTN_ORANGE,
			"Public services": Color(0.4, 0.55, 0.95), "Parks & green": Color(0.3, 0.72, 0.38), "Utilities": Color(0.95, 0.75, 0.15), "Tech": Color(0.2, 0.72, 0.72), "Wonders": Color(0.85, 0.55, 0.15)}
		var b := K.button(String(short.get(tab, tab)), func() -> void: _toggle_tab(tb), "", tab_colors.get(tab, K.BTN_BLUE))
		_tab_buttons[tab] = b
		h.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spacer)
	h.add_child(_demand_widget())
	_tray = K.panel()
	_tray.position = Vector2(10, -190)
	_tray.visible = false
	add_child(_tray)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1180, 158)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.add_child(scroll)
	_cards = K.hbox(8)
	scroll.add_child(_cards)
	city.construction.tool_changed.connect(func(_t: int, _d: BuildingDef) -> void: _refresh_tools())
	city.clock.day_passed.connect(func(_d: int) -> void: _refresh_demand())
	_refresh_tools()
	_refresh_demand()


func _demand_widget() -> Control:
	var h := K.hbox(6)
	h.tooltip_text = "Demand for Residential, Commercial and Industrial zones.\nZone land where demand is high and developers will build."
	h.add_child(K.outlined(K.caption("Demand", 11), 4))
	for k: Array in [["R", "residential", Color(0.35, 0.9, 0.4)], ["C", "commercial", Color(0.3, 0.6, 1.0)], ["I", "industrial", Color(1.0, 0.75, 0.25)]]:
		var v := K.vbox(2)
		var pb := ProgressBar.new()
		pb.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		pb.max_value = 100
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(16, 34)
		var fill := K.box(k[2], 3)
		fill.content_margin_top = 0
		fill.content_margin_bottom = 0
		fill.content_margin_left = 0
		fill.content_margin_right = 0
		pb.add_theme_stylebox_override("fill", fill)
		pb.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(pb)
		var l := K.outlined(K.title(k[0], 11), 4, k[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		_demand_bars[k[1]] = pb
		h.add_child(v)
	return h


func _refresh_demand() -> void:
	for k: String in _demand_bars:
		(_demand_bars[k] as ProgressBar).value = float(city.population.demand[k])


func _refresh_tools() -> void:
	var c := city.construction
	for t: int in _tool_buttons:
		var active := c.tool == t
		K.set_active(_tool_buttons[t] as Button, active)


func _toggle_tab(tab: String) -> void:
	if _current_tab == tab and _tray.visible:
		_close_tray()
		return
	_current_tab = tab
	for k: String in _tab_buttons:
		K.set_active(_tab_buttons[k] as Button, k == tab)
	K.clear(_cards)
	if tab == "Zones":
		for z: int in ZoningManager.ZONES:
			_cards.add_child(_zone_card(z))
		_cards.add_child(_zone_card(ZoningManager.Zone.NONE))
	else:
		var cat: int = BuildingDef.CATEGORY_NAMES.find_key(tab)
		for d in Catalog.in_category(cat):
			_cards.add_child(_card(d))
	_tray.visible = true
	_tray.reset_size()
	_tray.position.y = -_tray.size.y - 6


func _close_tray() -> void:
	_tray.visible = false
	_current_tab = ""
	for k: String in _tab_buttons:
		(_tab_buttons[k] as Button).remove_theme_stylebox_override("normal")


func _card(d: BuildingDef) -> Control:
	var locked := not city.is_available(d) or city.culture.wonder_problem(d) != ""
	var b := Button.new()
	b.custom_minimum_size = Vector2(176, 146)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = _tooltip(d)
	b.pressed.connect(func() -> void:
		if locked:
			Sound.play("error")
			return
		Sound.play("click")
		city.construction.start_build(d)
		_close_tray())
	var v := K.vbox(3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_top = 8
	v.offset_right = -10
	b.add_child(v)
	v.add_child(K.swatch(d.category_color() if not locked else Color(0.35, 0.35, 0.4), Vector2(156, 5)))
	var name := K.title(d.display_name, 15, K.TEXT if not locked else K.MUTED)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name)
	v.add_child(K.mono("%s  %dx%d" % [City.fmt_money(d.build_cost), d.footprint.x, d.footprint.y], 14, K.ACCENT if not locked else K.MUTED))
	v.add_child(K.label(_key_stats(d), 13, K.MUTED, true))
	if locked:
		var why := city.lock_reason(d)
		if why == "":
			why = city.culture.wonder_problem(d)
		v.add_child(K.label("LOCKED · " + why.to_upper(), 12, K.BAD, true))
	elif d.category == BuildingDef.Category.WONDERS:
		var racing := PackedStringArray()
		for r in city.diplomacy.rivals:
			if r.wonder_target == d.id:
				racing.append("%s %d%%" % [(r.def as RivalDef).city_name, int(float(r.wonder_progress) * 100)])
		if not racing.is_empty():
			v.add_child(K.label("RACE · " + ", ".join(racing).to_upper(), 12, K.WARN, true))
	for c in v.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _zone_card(z: int) -> Control:
	var info: Dictionary = ZoningManager.ZONES.get(z, {"name": "Remove zoning", "color": Color(0.6, 0.6, 0.6)})
	var b := Button.new()
	b.custom_minimum_size = Vector2(176, 146)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		Sound.play("click")
		city.construction.start_zoning(z)
		_close_tray())
	var v := K.vbox(3)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_top = 8
	v.offset_right = -10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(K.swatch(info.color, Vector2(156, 5)))
	v.add_child(K.title(info.name, 15))
	var desc: String = {
		ZoningManager.Zone.RESIDENTIAL: "Developers build homes here when people want to move in.",
		ZoningManager.Zone.COMMERCIAL: "Shops and markets appear when residents need them.",
		ZoningManager.Zone.INDUSTRIAL: "Workshops and warehouses appear when workers need jobs.",
		ZoningManager.Zone.PUBLIC: "Reserve land for future public buildings.",
		ZoningManager.Zone.GREEN: "Reserve land for parks; keeps developers away.",
	}.get(z, "Clear zoning from land.")
	v.add_child(K.label("%s / cell · drag" % City.fmt_money(ZoningManager.COST_PER_CELL) if z != ZoningManager.Zone.NONE else "Free · drag", 14, K.ACCENT))
	v.add_child(K.label(desc, 13, K.MUTED, true))
	for c in v.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _key_stats(d: BuildingDef) -> String:
	var parts := PackedStringArray()
	if d.housing > 0:
		parts.append("%d homes" % d.housing)
	if d.jobs > 0:
		parts.append("%d jobs" % d.jobs)
	for r: String in d.produces:
		var rd: ResourceDef = Catalog.resources.get(StringName(r))
		parts.append("+%s %s" % [UIKit.num(float(d.produces[r])), rd.unit if rd else r])
	if d.service != &"" and d.service != &"waste":
		parts.append("%s r%d" % [String(d.service).capitalize(), d.service_radius])
	if d.service == &"waste":
		parts.append("waste %d t/mo" % d.capacity)
	if d.green > 0:
		parts.append("green +%d" % int(d.green))
	for k: String in d.effects:
		parts.append(CultureManager.effect_text(k, float(d.effects[k])))
	if d.culture > 0:
		parts.append("culture +%s" % UIKit.num(d.culture, 1))
	if d.build_days > 0:
		parts.append("%d days to build" % d.build_days)
	if d.pollution > 0:
		parts.append("pollution %d" % int(d.pollution))
	return ", ".join(parts)


func _tooltip(d: BuildingDef) -> String:
	var lines := PackedStringArray([d.display_name, d.description, ""])
	lines.append("Cost: %s + %d t materials   Upkeep: %s / month" % [City.fmt_money(d.build_cost), d.material_cost, City.fmt_money(d.maintenance)])
	if not d.produces.is_empty():
		lines.append("Produces per day: " + _res_list(d.produces))
	if not d.consumes.is_empty():
		lines.append("Uses per day: " + _res_list(d.consumes))
	if not d.storage.is_empty():
		lines.append("Storage: " + _res_list(d.storage))
	if d.placement == BuildingDef.Placement.NEAR_WATER:
		lines.append("Must be built next to the river.")
	if d.needs_road:
		lines.append("Needs a road connection.")
	return "\n".join(lines)


static func _res_list(dict: Dictionary) -> String:
	var parts := PackedStringArray()
	for r: String in dict:
		var rd: ResourceDef = Catalog.resources.get(StringName(r))
		parts.append("%s %s %s" % [UIKit.num(float(dict[r]), 1 if float(dict[r]) < 10 else 0), rd.unit if rd else "", rd.display_name if rd else r])
	return ", ".join(parts)
