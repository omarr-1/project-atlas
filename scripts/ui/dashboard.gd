class_name Dashboard
extends PanelContainer
## City management dashboard (Tab): Economy, Population, Resources, Infrastructure, Environment,
## Research, Land and Goals. Pages are rebuilt from live system data while open.

const K := preload("res://scripts/ui/ui_kit.gd")
const PAGES := ["Economy", "Population", "Resources", "Infrastructure", "Environment", "Research", "Culture", "Rivals", "Land", "Goals"]

var city: City
var page := "Economy"
var _content: VBoxContainer
var _tabs: Dictionary = {}
var _timer := 0.0


func setup(p_city: City) -> void:
	city = p_city
	# Fits between the top bar and the build bar at any window height (it used to be a fixed
	# 700 px tall and slid under the bottom buttons on small screens).
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -600
	offset_right = 600
	offset_top = 72
	offset_bottom = -112
	add_theme_stylebox_override("panel", K.paper())
	var v := K.vbox(10)
	add_child(v)
	var head := K.hbox(6)
	v.add_child(head)
	for p: String in PAGES:
		var pp := p
		var b := K.button(p, func() -> void: open_page(pp))
		_tabs[p] = b
		head.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(K.button("Close", func() -> void:
		visible = false
		Sound.play("close"), "Close (Tab / Esc)", K.BTN_RED))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1176, 200)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_content = K.vbox(8)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	visible = false


func toggle() -> void:
	visible = not visible
	Sound.play("open" if visible else "close")
	if visible:
		_rebuild()


func open_page(p: String) -> void:
	page = p
	if not visible:
		Sound.play("open")
	visible = true
	_rebuild()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer > 1.0:
		_timer = 0.0
		# Pages with sliders are not rebuilt (would interrupt dragging).
		if page != "Economy" and page != "Rivals":
			_rebuild()


func _rebuild() -> void:
	for p: String in _tabs:
		K.set_active(_tabs[p] as Button, p == page)
	K.clear(_content)
	call("_page_" + page.to_lower())


func _title(t: String, sub: String = "") -> void:
	var h := K.hbox(12)
	h.add_child(K.title(t, 26))
	h.add_child(K.caption("Detail %02d · %s" % [PAGES.find(page) + 1, city.clock.date_text()], 11))
	_content.add_child(h)
	if sub != "":
		_content.add_child(K.label(sub, 14, K.MUTED, true))


func _columns() -> Array[VBoxContainer]:
	var h := K.hbox(24)
	_content.add_child(h)
	var cols: Array[VBoxContainer] = []
	for i in 2:
		var c := K.vbox(6)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
		cols.append(c)
	return cols


# ---------------------------------------------------------------- Economy
func _page_economy() -> void:
	var e := city.economy
	_title("Economy", "Taxes are collected daily. Higher taxes = more money but unhappier citizens and fewer businesses.")
	var cols := _columns()
	var l := cols[0]
	l.add_child(K.label("Tax rates", 18))
	for kind: String in ["residential", "commercial", "industrial"]:
		var k := kind
		var row := K.hbox(10)
		var name := K.label(kind.capitalize(), 15, K.MUTED)
		name.custom_minimum_size.x = 110
		row.add_child(name)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 25
		s.step = 1
		s.value = roundi(float(e.tax[kind]) * 100.0)
		s.custom_minimum_size.x = 220
		var val := K.label("%d%%" % roundi(s.value), 15)
		s.value_changed.connect(func(v: float) -> void:
			e.set_tax(k, v / 100.0)
			val.text = "%d%%" % roundi(v))
		row.add_child(s)
		row.add_child(val)
		l.add_child(row)
	l.add_child(K.label("9% is neutral. Each point above costs residents' happiness and business demand.", 13, K.MUTED, true))
	l.add_child(HSeparator.new())
	l.add_child(K.label("Monthly estimate", 18))
	var rates := e.income_rates()
	var inc := 0.0
	for k: String in rates:
		l.add_child(K.stat_row("%s tax" % k.capitalize(), City.fmt_money(float(rates[k])), K.GOOD))
		inc += float(rates[k])
	var maint := e.maintenance_rate()
	l.add_child(K.stat_row("Maintenance", City.fmt_money(-maint), K.BAD))
	var loans := e.loans.size() * EconomyManager.LOAN_PAYMENT
	if loans > 0:
		l.add_child(K.stat_row("Loan repayments", City.fmt_money(-loans), K.BAD))
	var dc := city.mods.add("daily_cost") * 30.0
	if dc > 0:
		l.add_child(K.stat_row("Event costs", City.fmt_money(-dc), K.BAD))
	var net := inc - maint - loans - dc
	l.add_child(K.stat_row("Net (before trade)", K.signed_money(net), K.GOOD if net >= 0 else K.BAD))
	l.add_child(HSeparator.new())
	var loan_row := K.hbox(10)
	loan_row.add_child(K.label("Loans: %d / %d" % [e.loans.size(), EconomyManager.MAX_LOANS], 15))
	var lb := K.button("Take loan (+%s)" % City.fmt_money(EconomyManager.LOAN_AMOUNT), func() -> void:
		if e.take_loan():
			Sound.play("money")
			city.notify("Loan taken: %s, repaid %s/month for %d months." % [City.fmt_money(EconomyManager.LOAN_AMOUNT), City.fmt_money(EconomyManager.LOAN_PAYMENT), EconomyManager.LOAN_MONTHS], "info")
		_rebuild(), "Repay %s per month for %d months" % [City.fmt_money(EconomyManager.LOAN_PAYMENT), EconomyManager.LOAN_MONTHS])
	lb.disabled = e.loans.size() >= EconomyManager.MAX_LOANS
	loan_row.add_child(lb)
	l.add_child(loan_row)
	var imp := CheckBox.new()
	imp.text = "Import food automatically when stores run out"
	imp.button_pressed = e.auto_import
	imp.toggled.connect(func(on: bool) -> void: e.auto_import = on)
	l.add_child(imp)
	# Right: this month + history
	var r := cols[1]
	r.add_child(K.label("This month so far", 18))
	for k: String in e.month_income:
		if float(e.month_income[k]) > 0.5:
			r.add_child(K.stat_row(k, City.fmt_money(float(e.month_income[k])), K.GOOD))
	for k: String in e.month_expense:
		if float(e.month_expense[k]) > 0.5:
			r.add_child(K.stat_row(k, City.fmt_money(-float(e.month_expense[k])), K.BAD))
	r.add_child(HSeparator.new())
	r.add_child(K.label("Net result, last 12 months", 18))
	r.add_child(_history_chart())
	if not e.history.is_empty():
		var last: Dictionary = e.history[-1]
		r.add_child(K.stat_row("Last month (%s)" % last.date, K.signed_money(float(last.net)), K.GOOD if float(last.net) >= 0 else K.BAD))


func _history_chart() -> Control:
	var h := K.hbox(4)
	h.custom_minimum_size = Vector2(440, 130)
	h.alignment = BoxContainer.ALIGNMENT_END
	var hist := city.economy.history
	var mx := 1.0
	for m: Dictionary in hist:
		mx = maxf(mx, absf(float(m.net)))
	if hist.is_empty():
		h.add_child(K.label("No months completed yet.", 14, K.MUTED))
		return h
	for m: Dictionary in hist:
		var v := K.vbox(0)
		v.custom_minimum_size = Vector2(30, 130)
		v.tooltip_text = "%s: income %s, expenses %s, net %s" % [m.date, City.fmt_money(float(m.total_income)), City.fmt_money(float(m.total_expense)), K.signed_money(float(m.net))]
		var net := float(m.net)
		var hgt := 60.0 * absf(net) / mx
		var top := Control.new()
		top.custom_minimum_size = Vector2(26, 60.0 - (hgt if net >= 0 else 0.0))
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		v.add_child(K.swatch(K.GOOD if net >= 0 else K.BAD, Vector2(26, maxf(hgt, 1.0))))
		h.add_child(v)
	return h


# ---------------------------------------------------------------- Population
func _page_population() -> void:
	var p := city.population
	_title("Population", "People move in when there are homes, jobs, services and a pleasant environment.")
	var cols := _columns()
	var l := cols[0]
	l.add_child(K.stat_row("Population", K.num(p.population)))
	l.add_child(K.stat_row("Housing capacity", K.num(p.housing)))
	l.add_child(K.stat_row("Growth today", "%s people" % K.num(p.growth_today, 1), K.GOOD if p.growth_today >= 0 else K.BAD))
	l.add_child(K.stat_row("Workforce", K.num(p.workforce)))
	l.add_child(K.stat_row("Jobs", K.num(p.jobs)))
	l.add_child(K.stat_row("Employed", K.num(p.employed)))
	l.add_child(K.stat_row("Unemployment", "%d%%" % roundi(p.unemployment * 100), K.BAD if p.unemployment > 0.12 else K.TEXT))
	l.add_child(K.stat_row("Job vacancies filled", "%d%%" % roundi(p.staffing * 100), K.WARN if p.staffing < 0.9 else K.TEXT))
	for cat: String in p.jobs_by_category:
		if int(p.jobs_by_category[cat]) == 0:
			continue
		l.add_child(K.stat_row("   jobs in " + cat, K.num(float(p.jobs_by_category[cat]))))
	l.add_child(HSeparator.new())
	l.add_child(K.label("What people want", 18))
	for k: String in p.demand:
		var row := K.hbox(10)
		var n := K.label({"residential": "More homes", "commercial": "More shops", "industrial": "More jobs"}.get(k, k.capitalize()), 15, K.MUTED)
		n.custom_minimum_size.x = 110
		row.add_child(n)
		row.add_child(K.bar(float(p.demand[k]), 100, {"residential": Color(0.35, 0.9, 0.4), "commercial": Color(0.3, 0.6, 1.0), "industrial": Color(1.0, 0.75, 0.25)}[k], 220))
		l.add_child(row)
	var r := cols[1]
	r.add_child(K.label("Satisfaction: %d%%  (heading to %d%%)" % [roundi(p.satisfaction), roundi(p.satisfaction_target)], 18))
	for k: String in p.breakdown:
		var v := float(p.breakdown[k])
		r.add_child(K.stat_row(k, ("+" if v >= 0 else "") + K.num(v, 1), K.GOOD if v > 0.05 else (K.BAD if v < -0.05 else K.MUTED)))
	r.add_child(HSeparator.new())
	r.add_child(K.label("Service coverage (share of residents)", 18))
	for s: String in p.coverage:
		var row := K.hbox(10)
		var n := K.label(s.capitalize(), 15, K.MUTED)
		n.custom_minimum_size.x = 110
		row.add_child(n)
		row.add_child(K.bar(float(p.coverage[s]) * 100.0, 100, K.ACCENT, 200))
		row.add_child(K.label("%d%%" % roundi(float(p.coverage[s]) * 100.0), 14))
		r.add_child(row)


# ---------------------------------------------------------------- Resources
func _page_resources() -> void:
	_title("Resources", "Per day. Electricity and water can't be stored (water towers keep a small reserve); food, materials and goods are stored and surplus is exported.")
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	_content.add_child(grid)
	for h: String in ["Resource", "Production", "Demand", "Balance", "Stored", "Traded", "Status"]:
		grid.add_child(K.label(h, 14, K.MUTED))
	for id in Catalog.resource_ids():
		var rd: ResourceDef = Catalog.resources[id]
		var s: Dictionary = city.resources.stats[id]
		var bal := float(s.production) - float(s.demand)
		var name := K.hbox(6)
		name.add_child(K.swatch(rd.color, Vector2(10, 10)))
		name.add_child(K.label(rd.display_name, 15))
		grid.add_child(name)
		grid.add_child(K.label("%s %s" % [K.num(s.production, 1), rd.unit], 15))
		grid.add_child(K.label("%s %s" % [K.num(s.demand, 1), rd.unit], 15))
		grid.add_child(K.label(("+" if bal >= 0 else "") + K.num(bal, 1), 15, K.GOOD if bal >= 0 else K.BAD))
		grid.add_child(K.label("%s / %s" % [K.num(s.stock), K.num(s.capacity)] if float(s.capacity) > 0 else "-", 15))
		var traded := ""
		if float(s.exported) > 0:
			traded = "sold %s" % K.num(s.exported, 1)
		elif float(s.imported) > 0:
			traded = "bought %s" % K.num(s.imported, 1)
		grid.add_child(K.label(traded if traded != "" else "-", 15, K.MUTED))
		var sh := float(s.shortage)
		grid.add_child(K.label("SHORTAGE %d%%" % roundi(sh * 100) if sh > 0.01 else "OK", 15, K.BAD if sh > 0.01 else K.GOOD))
	_content.add_child(HSeparator.new())
	var reg := city.mods.add("electricity_import")
	_content.add_child(K.label("Regional grid supplies %s MW and %s m³ water per day (included above)." % [K.num(reg), K.num(city.mods.add("water_import"))], 14, K.MUTED, true))
	var off := 0
	for b: Building in city.buildings.buildings.values():
		if b.state in [Building.State.NO_POWER, Building.State.NO_WATER]:
			off += 1
	_content.add_child(K.label("Buildings switched off by shortages: %d" % off, 15, K.BAD if off > 0 else K.TEXT))


# ---------------------------------------------------------------- Infrastructure
func _page_infrastructure() -> void:
	var inf := city.infrastructure
	_title("Infrastructure", "Power lines and water pipes run along roads. Every road network must connect to the highway at the edge of the map.")
	var cols := _columns()
	var l := cols[0]
	l.add_child(K.stat_row("Road tiles", K.num(inf.road_count)))
	l.add_child(K.stat_row("Connected to the highway", "%d%%" % roundi(inf.connected_ratio() * 100)))
	l.add_child(K.stat_row("Buildings without road access", K.num(inf.disconnected_buildings), K.BAD if inf.disconnected_buildings > 0 else K.GOOD))
	var counts := {}
	for b: Building in city.buildings.buildings.values():
		var k := b.def.category_name()
		counts[k] = int(counts.get(k, 0)) + 1
	l.add_child(HSeparator.new())
	l.add_child(K.label("Buildings by type", 18))
	for k: String in counts:
		l.add_child(K.stat_row(k, K.num(float(counts[k]))))
	var r := cols[1]
	r.add_child(K.label("Problems", 18))
	var problems := {}
	for b: Building in city.buildings.buildings.values():
		if b.state != Building.State.OPERATING:
			var k: String = Building.STATE_TEXT[b.state]
			problems[k] = int(problems.get(k, 0)) + 1
	if problems.is_empty():
		r.add_child(K.label("Everything is running.", 15, K.GOOD))
	for k: String in problems:
		r.add_child(K.stat_row(k, K.num(float(problems[k])), K.BAD))
	r.add_child(K.label("Tip: use the Roads view on the left to find disconnected buildings.", 14, K.MUTED, true))
	_content.add_child(HSeparator.new())
	_content.add_child(K.label("Traffic & commuting", 18))
	var tc := _columns()
	var cm := city.commute
	tc[0].add_child(K.stat_row("Commuters", "%s a day" % K.num(cm.commuters)))
	var mins := cm.avg_commute
	tc[0].add_child(K.stat_row("Average commute", "%d min" % roundi(mins), K.GOOD if mins < 10 else (K.WARN if mins < 18 else K.BAD)))
	tc[0].add_child(K.stat_row("Jammed road tiles", K.num(float(cm.congested_cells)), K.BAD if cm.congested_cells > 0 else K.GOOD))
	tc[0].add_child(K.stat_row("Happiness from traffic", "%+d" % roundi(cm.satisfaction_effect()), K.BAD if cm.satisfaction_effect() < 0 else K.GOOD))
	tc[1].add_child(K.label("Busiest roads", 15, K.MUTED))
	for e: Dictionary in cm.worst(5):
		var row := K.hbox(8)
		var c: Vector2i = e.cell
		row.add_child(K.mono("tile %d,%d" % [c.x, c.y], 13))
		row.add_child(K.bar(minf(float(e.ratio), 1.5), 1.5, Traffic.congestion_color(float(e.ratio)), 220.0))
		row.add_child(K.mono("%d%%" % roundi(float(e.ratio) * 100), 13))
		tc[1].add_child(row)
	tc[1].add_child(K.label("Jams? Build a second route, upgrade busy streets to avenues (AVENUE tool), or move jobs closer to homes. The Traffic view on the left shows every street.", 13, K.MUTED, true))


# ---------------------------------------------------------------- Environment
func _page_environment() -> void:
	var env := city.environment
	_title("Environment", "Industry and power plants pollute nearby blocks. Parks clean the air. Waste needs landfills or recycling.")
	var cols := _columns()
	var l := cols[0]
	l.add_child(K.stat_row("Environmental quality", "%d / 100" % roundi(env.quality), K.GOOD if env.quality > 70 else (K.WARN if env.quality > 45 else K.BAD)))
	l.add_child(K.stat_row("Air pollution (city average)", K.num(env.air_pollution, 2)))
	l.add_child(K.stat_row("Pollution where people live", K.num(env.pollution_at_homes(), 2), K.BAD if env.pollution_at_homes() > 6 else K.TEXT))
	l.add_child(K.stat_row("Industrial emissions", K.num(env.industrial_pollution, 1)))
	l.add_child(K.stat_row("Green space", K.num(env.green_space, 1), K.GOOD))
	var r := cols[1]
	r.add_child(K.label("Waste", 18))
	r.add_child(K.stat_row("Produced", "%s t/day" % K.num(env.waste_produced, 1)))
	r.add_child(K.stat_row("Processing capacity", "%s t/day" % K.num(env.waste_capacity + 4.0, 1)))
	r.add_child(K.stat_row("Unprocessed", "%d%%" % roundi(env.waste_unhandled * 100), K.BAD if env.waste_unhandled > 0.05 else K.GOOD))


# ---------------------------------------------------------------- Research
func _page_research() -> void:
	var rs := city.research
	_title("Research", "Starting a project costs money. Research points come from the town hall, schools and universities.")
	_content.add_child(K.stat_row("Research points per day", K.num(rs.points_per_day, 1)))
	var cur := rs.current_def()
	if cur:
		var row := K.hbox(10)
		row.add_child(K.label("Researching %s" % cur.display_name, 16, K.ACCENT))
		row.add_child(K.bar(rs.progress, cur.points, K.ACCENT, 260))
		var days := ceili((cur.points - rs.progress) / maxf(rs.points_per_day, 0.01))
		row.add_child(K.label("%d / %d  (~%d days)" % [roundi(rs.progress), roundi(cur.points), days], 14, K.MUTED))
		_content.add_child(row)
	_content.add_child(HSeparator.new())
	var ids: Array = Catalog.techs.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return (Catalog.techs[a] as TechDef).points < (Catalog.techs[b] as TechDef).points)
	for id: StringName in ids:
		var t: TechDef = Catalog.techs[id]
		var p := K.panel(K.BG_LIGHT)
		var h := K.hbox(12)
		p.add_child(h)
		h.add_child(K.swatch(t.color, Vector2(6, 54)))
		var v := K.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(K.label(t.display_name, 17))
		v.add_child(K.label(t.description, 14, K.MUTED, true))
		var req := PackedStringArray()
		for r in t.requires:
			req.append((Catalog.techs[r] as TechDef).display_name if Catalog.techs.has(r) else String(r))
		v.add_child(K.label("%s  ·  %d points%s" % [City.fmt_money(t.cost), roundi(t.points), ("  ·  needs " + ", ".join(req)) if req.size() > 0 else ""], 13, K.ACCENT))
		h.add_child(v)
		if rs.done.has(id):
			h.add_child(K.label("Done", 16, K.GOOD))
		elif rs.current == id:
			h.add_child(K.label("In progress", 16, K.ACCENT))
		else:
			var why := rs.check_start(t)
			var tid := id
			var b := K.button("Research", func() -> void:
				var err := rs.start(tid)
				if err != "":
					city.notify(err, "error")
				else:
					city.notify("Research started: %s" % t.display_name, "info")
				_rebuild(), why)
			b.disabled = why != ""
			h.add_child(b)
		_content.add_child(p)


# ---------------------------------------------------------------- Land
func _page_land() -> void:
	_title("Land", "Buy neighbouring land to expand. Bigger plots need a bigger population first.")
	for i in Progression.PLOTS.size():
		var plot: Dictionary = Progression.PLOTS[i]
		var p := K.panel(K.BG_LIGHT)
		var h := K.hbox(12)
		p.add_child(h)
		var v := K.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(K.label(plot.name, 17))
		var rect: Rect2i = plot.rect
		v.add_child(K.label("%d x %d cells  ·  %s  ·  needs %s citizens" % [rect.size.x, rect.size.y, City.fmt_money(plot.price), K.num(float(plot.pop))], 14, K.MUTED))
		h.add_child(v)
		if city.progression.plots_owned.has(i):
			h.add_child(K.label("Owned", 16, K.GOOD))
		else:
			var why := city.progression.check_plot(i)
			var idx := i
			var b := K.button("Buy", func() -> void:
				var err := city.progression.buy_plot(idx)
				if err != "":
					city.notify(err, "error")
				else:
					Sound.play("money")
				_rebuild(), why)
			b.disabled = why != ""
			h.add_child(b)
		_content.add_child(p)


# ---------------------------------------------------------------- Culture
func _page_culture() -> void:
	var cm := city.culture
	_title("Culture & wonders", "Culture draws tourists (daily income) and leads to a culture victory at %s points. Each wonder is unique in the whole region: whoever finishes it first owns it." % K.num(CultureManager.CULTURE_VICTORY))
	var cols := _columns()
	cols[0].add_child(K.stat_row("Culture per day", K.num(cm.culture_rate, 1)))
	cols[0].add_child(K.stat_row("Tourism income", "%s / day" % City.fmt_money(cm.tourism_rate)))
	cols[0].add_child(K.stat_row("Wonders owned", str(cm.wonders_of(CultureManager.PLAYER))))
	cols[1].add_child(K.label("Race to %s culture" % K.num(CultureManager.CULTURE_VICTORY), 15, K.MUTED))
	var racers: Array = [[city.city_name, cm.culture_total, K.ACCENT]]
	for r in city.diplomacy.rivals:
		racers.append([(r.def as RivalDef).city_name, float(r.culture_total), (r.def as RivalDef).color])
	for e: Array in racers:
		var h := K.hbox(8)
		var n := K.label(e[0], 14)
		n.custom_minimum_size.x = 110
		h.add_child(n)
		h.add_child(K.bar(minf(float(e[1]), CultureManager.CULTURE_VICTORY), CultureManager.CULTURE_VICTORY, e[2], 260.0))
		h.add_child(K.mono(K.num(float(e[1])), 13, K.MUTED))
		cols[1].add_child(h)
	if cm.winner != &"":
		cols[1].add_child(K.stamp("Victory · " + (city.city_name if cm.winner == CultureManager.PLAYER else city.diplomacy.rival_name(cm.winner)), K.GOOD if cm.winner == CultureManager.PLAYER else K.BAD, -4.0))
	_content.add_child(HSeparator.new())
	_content.add_child(K.label("World wonders", 18))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	for w in Catalog.in_category(BuildingDef.Category.WONDERS):
		var p := K.panel(K.BG_LIGHT)
		p.custom_minimum_size = Vector2(380, 0)
		var v := K.vbox(3)
		p.add_child(v)
		v.add_child(K.title(w.display_name, 16))
		var fx := PackedStringArray()
		for k: String in w.effects:
			fx.append(CultureManager.effect_text(k, float(w.effects[k])))
		fx.append("Culture +%s" % K.num(w.culture, 1))
		v.add_child(K.label(", ".join(fx), 13, K.GOOD, true))
		v.add_child(K.mono("%s · %d days · %s citizens" % [City.fmt_money(w.build_cost), w.build_days, K.num(w.unlock_population)], 12, K.MUTED))
		var status := ""
		var col := K.MUTED
		if cm.claimed.has(w.id):
			var owner: StringName = cm.claimed[w.id]
			status = "Built by you" if owner == CultureManager.PLAYER else "Built by " + city.diplomacy.rival_name(owner)
			col = K.GOOD if owner == CultureManager.PLAYER else K.BAD
		else:
			var prog := cm.player_progress(w.id)
			if prog >= 0.0:
				status = "Under construction · %d%%" % int(prog * 100)
				col = K.ACCENT
			else:
				status = "Available" if city.is_available(w) else city.lock_reason(w)
			for r in city.diplomacy.rivals:
				if r.wonder_target == w.id:
					status += "  ·  %s racing %d%%" % [(r.def as RivalDef).city_name, int(float(r.wonder_progress) * 100)]
					col = K.WARN if col == K.MUTED else col
		v.add_child(K.label(status, 13, col, true))
		grid.add_child(p)


# ---------------------------------------------------------------- Rivals
func _page_rivals() -> void:
	var dip := city.diplomacy
	_title("Rival cities", "Three neighbouring civilizations compete with you for wonders, culture and wealth. Trade, sign pacts, threaten or fight.")
	if not dip.noticed():
		_content.add_child(K.label("Your town is still small: the rival cities will start paying attention (deals, demands, wars) at %d citizens." % int(DiplomacyManager.NOTICE_POPULATION), 15, K.WARN, true))
	var top := K.hbox(18)
	_content.add_child(top)
	top.add_child(RegionMap.new(city))
	var sc := K.vbox(4)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sc)
	sc.add_child(K.label("Standings", 16))
	var rows: Array = [[city.city_name, dip.player_score(), city.population.population, city.culture.wonders_of(CultureManager.PLAYER), dip.player_defense()]]
	for r in dip.rivals:
		rows.append([(r.def as RivalDef).city_name, dip.rival_score(r), float(r.population), city.culture.wonders_of(r.id), float(r.military)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 22)
	sc.add_child(g)
	for h in ["#", "City", "Score", "Pop.", "Wonders", "Military"]:
		g.add_child(K.caption(h, 11))
	for i in rows.size():
		var e: Array = rows[i]
		var me: bool = e[0] == city.city_name
		g.add_child(K.mono(str(i + 1), 14, K.ACCENT if me else K.MUTED))
		g.add_child(K.label(e[0], 15, K.ACCENT if me else K.TEXT))
		g.add_child(K.mono(str(e[1]), 14))
		g.add_child(K.mono(K.num(float(e[2])), 14))
		g.add_child(K.mono(str(e[3]), 14))
		g.add_child(K.mono(K.num(float(e[4])), 14))
	sc.add_child(K.label("Your defense comes from Defense Commands (Public services), plus police stations.", 13, K.MUTED, true))
	_content.add_child(HSeparator.new())
	for r in dip.rivals:
		_content.add_child(_rival_panel(r))


func _rival_panel(r: Dictionary) -> Control:
	var dip := city.diplomacy
	var d: RivalDef = r.def
	var id: StringName = r.id
	var p := K.panel(K.BG_LIGHT)
	var v := K.vbox(6)
	p.add_child(v)
	var head := K.hbox(10)
	head.add_child(K.swatch(d.color, Vector2(6, 30)))
	var tv := K.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(K.title(d.city_name, 20))
	tv.add_child(K.caption("%s · %s" % [d.leader, String(d.personality).capitalize()], 11))
	head.add_child(tv)
	var rel := float(r.relation)
	if r.at_war:
		head.add_child(K.stamp("At war", K.BAD, -6.0))
	elif r.embargo:
		head.add_child(K.stamp("Embargo", K.WARN, -6.0))
	var rc := K.vbox(2)
	rc.add_child(K.mono("%s  %+d" % [dip.relation_text(rel).to_upper(), roundi(rel)], 14, K.GOOD if rel >= 25 else (K.BAD if rel < -10 else K.TEXT)))
	rc.add_child(K.bar(rel + 100.0, 200.0, K.GOOD if rel >= 25 else (K.BAD if rel < -10 else K.MUTED), 200.0))
	head.add_child(rc)
	v.add_child(head)
	v.add_child(K.label(d.description, 13, K.MUTED, true))
	var info := "Population %s  ·  wealth %s  ·  culture %s/day  ·  military %s" % [K.num(float(r.population)), City.fmt_money(float(r.wealth)), K.num(float(r.culture_rate), 1), K.num(float(r.military))]
	if r.wonder_target != &"":
		info += "  ·  building %s (%d%%)" % [Catalog.get_building(r.wonder_target).display_name, int(float(r.wonder_progress) * 100)]
	v.add_child(K.mono(info, 13))
	var row := K.hbox(6)
	v.add_child(row)
	var act := func(label: String, f: Callable, tip: String, active: bool = false) -> void:
		var b := K.button(label, func() -> void:
			var why: String = f.call()
			if why != "":
				city.notify(why, "error")
				Sound.play("error")
			else:
				Sound.play("click")
			_rebuild(), tip, K.BTN_RED if label in ["Declare war", "Embargo"] else (K.BTN_GREEN if label.begins_with("Gift") or label.begins_with("Propose") else K.BTN_BLUE))
		if active:
			K.set_active(b, true)
		row.add_child(b)
	if r.at_war:
		act.call("Propose peace", func() -> String: return dip.propose_peace(id), "They may refuse. Easier after a few months, or if you are stronger.")
		act.call("Pay reparations (%s)" % City.fmt_money(dip.peace_price(r)), func() -> String: return dip.buy_peace(id), "Peace guaranteed.")
	else:
		act.call("Gift $2k", func() -> String: return dip.gift(id), "Relations +10.")
		for kind: String in ["power deal", "water deal"]:
			var k := kind
			var on := dip.has_deal(r, k)
			act.call(("Cancel " if on else "Buy ") + ("power" if k == "power deal" else "water"), func() -> String: return dip.toggle_deal(id, k),
				"%s %d %s/day for %s/day." % ["Import" if not on else "Stop importing", int(DiplomacyManager.DEAL_POWER), "MW" if k == "power deal" else "m³", City.fmt_money(dip.deal_price(r, k))], on)
		var exp_on := dip.has_deal(r, "export deal")
		act.call("Export contract", func() -> String: return dip.toggle_deal(id, "export deal"), "Your exports sell for more while active.", exp_on)
		act.call("Research pact", func() -> String: return dip.research_pact(id), "$3,000: research +25% for 180 days (needs relations 20+).", dip.has_deal(r, "research pact"))
		act.call("Open borders", func() -> String: return dip.tourism_pact(id), "Tourism +30% while active (needs relations 10+).", dip.has_deal(r, "open borders"))
		act.call("Lift embargo" if r.embargo else "Embargo", func() -> String: return dip.toggle_embargo(id), "Cancels all deals and hurts their economy. Relations -30.", r.embargo)
		act.call("Declare war", func() -> String: return dip.declare_war(id), "Monthly battles: your defense vs their military. Winner takes supplies.")
	return p


# ---------------------------------------------------------------- Goals
func _page_goals() -> void:
	_title("Goals", "Milestones for your city. Each one pays a reward from the regional government.")
	var reqs := city.npcs.open_requests()
	if not reqs.is_empty():
		_content.add_child(K.label("Citizen requests", 18))
		for e: Dictionary in reqs:
			var h := K.hbox(12)
			h.add_child(K.label("[..]" if e.accepted else "[ !]", 16, K.ACCENT if e.accepted else K.WARN))
			var v := K.vbox(0)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(K.label("%s · %s" % [e.npc.name, e.npc.role], 17))
			v.add_child(K.label(String(e.q.text) + ("   (%s)" % city.npcs.progress_text(e.q) if e.accepted else "   — click them in the street to accept"), 14, K.MUTED, true))
			h.add_child(v)
			h.add_child(K.label(City.fmt_money(float(e.q.reward)), 15, K.ACCENT))
			_content.add_child(h)
		_content.add_child(HSeparator.new())
		_content.add_child(K.label("Milestones", 18))
	for g: Dictionary in Progression.GOALS:
		var done := city.progression.completed.has(g.id)
		var h := K.hbox(12)
		h.add_child(K.label("[x]" if done else "[  ]", 16, K.GOOD if done else K.MUTED))
		var v := K.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(K.label(g.title, 17, K.TEXT if not done else K.GOOD))
		v.add_child(K.label(g.text, 14, K.MUTED))
		h.add_child(v)
		h.add_child(K.label(City.fmt_money(g.reward), 15, K.ACCENT))
		_content.add_child(h)
	_content.add_child(HSeparator.new())
	_content.add_child(K.label("Recent events", 18))
	var entries := city.events.history_log
	if entries.is_empty():
		_content.add_child(K.label("Nothing has happened yet.", 14, K.MUTED))
	for i in range(entries.size() - 1, maxi(entries.size() - 8, 0) - 1, -1):
		_content.add_child(K.label("Day %d — %s: %s" % [int(entries[i].day), entries[i].title, entries[i].choice], 14))
