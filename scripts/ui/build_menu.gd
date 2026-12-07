class_name BuildMenu
extends Control
## Bottom construction bar: tools (select / roads / bulldoze), category tabs and a tray of
## building cards with price, size, key numbers and lock reasons. Also shows R/C/I demand.

const K := preload("res://scripts/ui/ui_kit.gd")
## Big Clash-style tabs; each groups one or more building categories.
const TABS := ["Homes", "Business", "Supplies", "Services", "Fun"]
const TAB_CATEGORIES := {
	"Homes": [BuildingDef.Category.RESIDENTIAL],
	"Business": [BuildingDef.Category.COMMERCIAL, BuildingDef.Category.TECH, BuildingDef.Category.INDUSTRIAL],
	"Supplies": [BuildingDef.Category.UTILITIES],
	"Services": [BuildingDef.Category.SERVICES],
	"Fun": [BuildingDef.Category.PARKS, BuildingDef.Category.WONDERS],
}
const TAB_ICONS := {"Homes": "home", "Business": "shoppingCart", "Supplies": "wrench", "Services": "information", "Fun": "star"}
const TAB_TIPS := {"Homes": "Houses and apartments: room for citizens", "Business": "Shops, offices, factories and tech: jobs and taxes",
	"Supplies": "Power, water, food and waste: keep the city running", "Services": "Schools, clinics, police and fire",
	"Fun": "Parks, culture and wonders: happier citizens and tourists"}

var city: City
var _tray: PanelContainer
var _cards: HBoxContainer
var _tab_buttons: Dictionary = {}
var _tool_buttons: Dictionary = {}
var _current_tab := ""


func setup(p_city: City) -> void:
	city = p_city
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -96
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Centred row of chunky buttons (no full-width bar): tools on the left, tabs on the right.
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	for t: Array in [["Select", ConstructionController.Tool.SELECT, "Tap buildings and people to see them (Esc)", "zoomIn", K.BTN_BLUE],
			["Roads", ConstructionController.Tool.ROAD, "Drag to build roads (T)", "menuGrid", K.BTN_GREY],
			["Bulldoze", ConstructionController.Tool.DEMOLISH, "Tap or drag to demolish (X)", "trashcan", K.BTN_RED]]:
		var tool: int = t[1]
		var b := K.button(t[0], func() -> void:
			if tool == ConstructionController.Tool.ROAD:
				city.construction.start_build(Catalog.get_building(&"road"))
			else:
				city.construction.select_tool(tool)
			_close_tray(), t[2], t[4])
		_big(b, t[3])
		_tool_buttons[tool] = b
		h.add_child(b)
	var gap := Control.new()
	gap.custom_minimum_size.x = 18
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	var tab_colors := {"Homes": K.BTN_GREEN, "Business": K.BTN_BLUE, "Supplies": Color(0.95, 0.72, 0.12),
		"Services": Color(0.45, 0.5, 0.95), "Fun": K.BTN_PURPLE}
	for tab: String in TABS:
		var tb := tab
		var b := K.button(tab, func() -> void: _toggle_tab(tb), TAB_TIPS[tab], tab_colors[tab])
		_big(b, TAB_ICONS[tab])
		_tab_buttons[tab] = b
		h.add_child(b)
	_tray = K.panel()
	_tray.position = Vector2(10, -190)
	_tray.visible = false
	add_child(_tray)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1180, 150)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.add_child(scroll)
	_cards = K.hbox(8)
	scroll.add_child(_cards)
	city.construction.tool_changed.connect(func(_t: int, _d: BuildingDef) -> void: _refresh_tools())
	_refresh_tools()


## Chunky square button: icon on top, label underneath.
func _big(b: Button, icon: String) -> void:
	b.custom_minimum_size = Vector2(88, 70)
	b.add_theme_font_size_override("font_size", 14)
	K.with_icon(b, icon, 28)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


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
	# Available buildings first, then the locked ones (greyed out) so players see what's next.
	var open: Array[BuildingDef] = []
	var locked: Array[BuildingDef] = []
	for cat: int in TAB_CATEGORIES[tab]:
		for d in Catalog.in_category(cat):
			if d.is_road():
				continue
			if city.is_available(d) and city.culture.wonder_problem(d) == "":
				open.append(d)
			else:
				locked.append(d)
	for d in open + locked:
		_cards.add_child(_card(d))
	_tray.visible = true
	_tray.reset_size()
	_tray.position = Vector2((size.x - _tray.size.x) * 0.5, -_tray.size.y - 6)


func _close_tray() -> void:
	_tray.visible = false
	_current_tab = ""
	for k: String in _tab_buttons:
		K.set_active(_tab_buttons[k] as Button, false)


func _card(d: BuildingDef) -> Control:
	var at_limit := city.count_problem(d) != ""
	var locked := not city.is_available(d) or city.culture.wonder_problem(d) != "" or at_limit
	var b := Button.new()
	b.custom_minimum_size = Vector2(176, 158)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = _tooltip(d)
	# Cream cards with dark text (readable); locked ones are greyed out.
	K.color_button(b, Color(0.99, 0.96, 0.88) if not locked else Color(0.8, 0.78, 0.74))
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
	# Title shrinks until it fits the card.
	var fs := 16
	while fs > 11 and UIKit.font_title().get_string_size(d.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 154.0:
		fs -= 1
	var name := K.title(d.display_name, fs, K.TEXT if not locked else K.MUTED)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.clip_text = true
	name.custom_minimum_size.x = 154
	v.add_child(name)
	v.add_child(K.mono("%s  %dx%d" % [City.fmt_money(d.build_cost), d.footprint.x, d.footprint.y], 14, K.ACCENT if not locked else K.MUTED))
	v.add_child(K.label(_short_stats(d), 13, K.MUTED, true))
	var limit := TownHallRules.max_count(d, city.town_hall_level())
	var bt := TownHallRules.build_time(d)
	if limit >= 0 or bt > 0.0:
		v.add_child(K.mono("%s%s" % ["built %d/%d" % [city.buildings.count_owned(d.id), limit] if limit >= 0 else "",
			("   ⏱ " + TownHallRules.time_text(bt)) if bt > 0.0 and d.build_days <= 0 else ""], 12, K.MUTED))
	if at_limit and city.is_available(d):
		v.add_child(K.label("LIMIT REACHED", 13, K.BAD, true))
	elif locked:
		var why := city.lock_reason(d)
		if why == "":
			why = city.culture.wonder_problem(d)
		v.add_child(K.label(why.to_upper(), 13, K.BAD, true))
	elif d.category == BuildingDef.Category.WONDERS:
		var racing := PackedStringArray()
		for r in city.diplomacy.rivals:
			if r.wonder_target == d.id:
				racing.append("%s %d%%" % [(r.def as RivalDef).city_name, int(float(r.wonder_progress) * 100)])
		if not racing.is_empty():
			v.add_child(K.label("RACE · " + ", ".join(racing).to_upper(), 12, K.WARN, true))
	# Every line wraps inside the card instead of running over its edge.
	for c in v.get_children():
		if c is Label:
			var l := c as Label
			if l != name:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = 154
				l.max_lines_visible = 2
	for c in v.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## The two most important numbers for a card (the tooltip has everything).
static func _short_stats(d: BuildingDef) -> String:
	var parts := _key_stats(d).split(", ")
	return ", ".join(parts.slice(0, 2))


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
		lines.append("Must be built next to water (the lake or the river).")
	if d.needs_road:
		lines.append("Needs a road connection.")
	return "\n".join(lines)


static func _res_list(dict: Dictionary) -> String:
	var parts := PackedStringArray()
	for r: String in dict:
		var rd: ResourceDef = Catalog.resources.get(StringName(r))
		parts.append("%s %s %s" % [UIKit.num(float(dict[r]), 1 if float(dict[r]) < 10 else 0), rd.unit if rd else "", rd.display_name if rd else r])
	return ", ".join(parts)
