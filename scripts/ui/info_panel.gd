class_name InfoPanel
extends PanelContainer
## Right-side panel for the selected building: status, numbers from the simulation, upgrade and demolish.

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City
var building: Building
## Walking citizen shown instead of a building (-1 = none).
var person_id := -1
var _body: VBoxContainer


func setup(p_city: City) -> void:
	city = p_city
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -372
	offset_right = -12
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	clip_contents = true
	offset_top = -250
	offset_bottom = -250
	custom_minimum_size = Vector2(360, 0)
	add_theme_stylebox_override("panel", K.paper())
	_body = K.vbox(6)
	add_child(_body)
	visible = false
	city.construction.selection_changed.connect(show_building)
	city.construction.person_selected.connect(show_person)
	city.builders.jobs_changed.connect(auto_refresh)


var _pending := false


## Periodic refresh: rebuilding the panel under the mouse would swallow clicks on its buttons,
## so wait until the pointer leaves it.
func auto_refresh() -> void:
	if not visible:
		return
	if get_global_rect().has_point(get_global_mouse_position()):
		_pending = true
	else:
		refresh()


func _process(_delta: float) -> void:
	if _pending and visible and not get_global_rect().has_point(get_global_mouse_position()):
		_pending = false
		refresh()


func show_person(id: int) -> void:
	person_id = id
	if id >= 0:
		building = null
		visible = true
		refresh()
	elif building == null:
		visible = false


func show_building(b: Building) -> void:
	if b != null:
		person_id = -1
	elif person_id >= 0:
		return
	building = b
	visible = b != null
	if visible:
		refresh()


## Long labels wrap at the panel width instead of stretching the panel off screen.
func _fit_labels() -> void:
	for n in _body.find_children("*", "Label", true, false):
		var l := n as Label
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text and l.get_parent() == _body:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 330


func refresh() -> void:
	if person_id >= 0:
		_refresh_person()
		return
	if building == null or not is_instance_valid(building):
		visible = false
		return
	K.clear(_body)
	var d := building.def
	var head := K.hbox(8)
	head.add_child(K.swatch(d.category_color(), Vector2(6, 28)))
	var shown_name := ("Avenue" if building.level >= 2 else "Road") if d.is_road() else d.display_name
	var title := K.title(shown_name, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(K.button("X", func() -> void: city.construction.select_building(null)))
	_body.add_child(head)
	_body.add_child(K.caption("%s%s  ·  ref %04d" % [d.category_name(), "  ·  private" if building.private else "", building.uid], 11))
	if not d.is_road():
		# Level stars, Clash-style: "Level 3 / 5" (max set by the Town Hall).
		var top := TownHallRules.max_level(d, city.town_hall_level())
		var lv := K.hbox(6)
		lv.add_child(K.stamp("LEVEL %d" % building.level, K.BTN_PURPLE, 0.0))
		lv.add_child(K.caption("max %d at Town Hall %d" % [top, city.town_hall_level()] if d.id != &"town_hall" else "Town Hall %d of %d" % [building.level, TownHallRules.MAX_TH], 12))
		_body.add_child(lv)
	var job := city.builders.job_of(building)
	if not job.is_empty():
		var prog := 1.0 - float(job.left) / maxf(float(job.total), 0.001)
		_body.add_child(K.stat_row("Builder", "%s in %s" % ["Ready" if String(job.kind) == "build" else "Level %d" % (building.level + 1),
			TownHallRules.time_text(float(job.left))], K.WARN))
		_body.add_child(K.bar(prog, 1.0, K.GOOD, 300.0))
		_body.add_child(K.button("Speed up with maths", func() -> void: (city.hud as HUD).speed_up(building), "Solve a problem: the time left is halved", K.BTN_GREEN))
	if building.store_cap > 0.0:
		_body.add_child(K.stat_row("Takings", "%s / %s" % [City.fmt_money(building.stored), City.fmt_money(building.store_cap)], K.GOOD))
		if building.stored >= 1.0:
			_body.add_child(K.button("Collect %s" % City.fmt_money(building.stored), func() -> void:
				var got := city.economy.collect(building)
				if got > 0.0:
					Sound.play("money")
					city.notify("Collected %s" % City.fmt_money(got), "good")
				else:
					city.notify("The vaults are full! Upgrade the Town Hall or build a Treasury.", "error")
				refresh(), "", K.BTN_YELLOW))
	var st := building.state
	var ok := st == Building.State.OPERATING
	if ok:
		_body.add_child(K.caption("Status · operating", 13, K.GOOD))
	else:
		_body.add_child(K.stamp(Building.STATE_TEXT[st], K.BAD, -3.0))
	if st == Building.State.CONSTRUCTION:
		var prog := 1.0 - float(building.construction_left) / maxf(d.build_days, 1)
		_body.add_child(K.stat_row("Progress", "%d%%  ·  %d days left" % [int(prog * 100), building.construction_left]))
		_body.add_child(K.bar(prog, 1.0, K.ACCENT, 300.0))
	elif not ok:
		_body.add_child(K.label(_fix_hint(st), 14, K.WARN, true))
	_body.add_child(K.label(d.description, 14, K.TEXT, true))
	_body.add_child(HSeparator.new())
	var lvl := building.power()
	if not d.is_road():
		_body.add_child(K.stat_row("Size", "%d x %d cells" % [building.area().x, building.area().y]))
	_body.add_child(K.stat_row("Upkeep", "free (private)" if building.private else "%s / month" % City.fmt_money(d.maintenance * lvl)))
	if d.is_road():
		var r := city.commute.ratio_at(building.origin)
		var cap := TrafficManager.capacity_of(building)
		_body.add_child(K.stat_row("Traffic", "%s / %s cars a day" % [K.num(float(city.commute.volume.get(building.origin, 0.0))), K.num(cap)]))
		_body.add_child(K.bar(minf(r, 1.5), 1.5, Traffic.congestion_color(r), 336.0))
		_body.add_child(K.label(["Free-flowing.", "Busy at rush hour.", "Jammed: workplaces here lose productivity and commutes get longer."][0 if r < 0.6 else (1 if r < 1.0 else 2)], 13, K.MUTED if r < 1.0 else K.BAD, true))
		if building.level < 2:
			var ab := K.button("Upgrade to avenue (%s)" % City.fmt_money(ConstructionController.AVENUE_COST), func() -> void:
				if city.economy.spend(ConstructionController.AVENUE_COST, "construction"):
					city.buildings.upgrade_road(building)
					Sound.play("road")
				refresh(), "Four lanes with a median: carries 2.5× more traffic, a bit faster. Drag the AVENUE tool to upgrade a whole street.")
			ab.disabled = not city.economy.can_afford(ConstructionController.AVENUE_COST)
			_body.add_child(ab)
	if d.housing > 0:
		var occ := city.population.occupancy
		_body.add_child(K.stat_row("Residents", "%d / %d" % [roundi(d.housing * lvl * occ), int(d.housing * lvl)]))
	if d.jobs > 0:
		_body.add_child(K.stat_row("Workers", "%d / %d" % [roundi(d.jobs * lvl * city.population.staffing_of(building)), int(d.jobs * lvl)]))
	var f := city.resources.output_factor(building) if ok else 0.0
	for r: String in d.produces:
		var rd: ResourceDef = Catalog.resources.get(StringName(r))
		var amount := float(d.produces[r]) * f * city.mods.mult(r + "_production")
		_body.add_child(K.stat_row("Produces " + (rd.display_name if rd else r), "%s %s/day" % [K.num(amount, 1), rd.unit if rd else ""], K.GOOD))
	for r: String in d.consumes:
		var rd: ResourceDef = Catalog.resources.get(StringName(r))
		_body.add_child(K.stat_row("Uses " + (rd.display_name if rd else r), "%s %s/day" % [K.num(float(d.consumes[r]) * lvl, 1), rd.unit if rd else ""]))
	if d.service != &"" and d.service_radius > 0:
		_body.add_child(K.stat_row(String(d.service).capitalize() + " coverage", "radius %d cells" % d.service_radius))
	if d.service == &"waste":
		_body.add_child(K.stat_row("Waste processing", "%d t / month" % d.capacity))
	if d.research > 0:
		_body.add_child(K.stat_row("Research", "%s points/day" % K.num(d.research * lvl, 1)))
	if d.pollution > 0:
		_body.add_child(K.stat_row("Pollution", K.num(d.pollution * lvl, 1), K.WARN))
	if d.green > 0:
		_body.add_child(K.stat_row("Greenery", "+" + K.num(d.green, 1), K.GOOD))
	if d.culture > 0:
		_body.add_child(K.stat_row("Culture", "+%s / day" % K.num(d.culture * lvl, 1), K.GOOD))
	for k: String in d.effects:
		_body.add_child(K.stat_row("Effect", CultureManager.effect_text(k, float(d.effects[k])), K.GOOD))
	_body.add_child(HSeparator.new())
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	var up := city.construction.upgrade_info(building)
	if up.has("cost"):
		var label := "Upgrade to level %d" % int(up.level)
		var ub := K.button("%s · %s · %s" % [label, City.fmt_money(float(up.cost)), TownHallRules.time_text(float(up.time))], func() -> void:
			(city.hud as HUD).foundation_check(building)
			refresh(), "Solve the foundation check: a builder starts the upgrade (and you get 15% back)", K.BTN_GREEN)
		ub.disabled = not city.economy.can_afford(float(up.cost)) or city.builders.free_count() <= 0
		row.add_child(ub)
	else:
		var l := K.label(String(up.error), 13, K.MUTED, true)
		l.custom_minimum_size.x = 200
		row.add_child(l)
	_body.add_child(row)
	row = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	if not d.is_road():
		row.add_child(K.button("Rotate", func() -> void:
			var why := city.construction.rotate_in_place(building)
			if why != "":
				city.notify(why, "error")
			refresh(), "Turn it 90° where it stands (free) · R"))
		var mb := K.button("Move (%s)" % City.fmt_money(BuildingManager.move_price(d)), func() -> void:
			city.construction.start_move(building), "Pick it up and place it somewhere else · M")
		mb.disabled = not city.economy.can_afford(BuildingManager.move_price(d))
		row.add_child(mb)
	if not d.unique:
		row.add_child(K.button("Demolish", func() -> void:
			var why := city.buildings.demolish(building.uid)
			if why != "":
				city.notify(why, "error")
			else:
				Sound.play("demolish")
				city.construction.select_building(null), "", K.BTN_RED))
	_body.add_child(row)
	# Wrapped labels need a known width before the panel can size itself to its content.
	for c in _body.get_children():
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(c as Label).custom_minimum_size.x = 336
	size = Vector2.ZERO
	_fit_labels()
	reset_size()
	_shrink.call_deferred()


func _shrink() -> void:
	size = Vector2.ZERO
	reset_size()


static func _fix_hint(st: Building.State) -> String:
	match st:
		Building.State.NO_ROAD:
			return "Connect it to the road network (roads lead to the highway at the map edge)."
		Building.State.NO_POWER:
			return "Not enough electricity: build power plants or reduce demand."
		Building.State.NO_WATER:
			return "Not enough water: build water pumps next to the lake or river."
		Building.State.NO_WORKERS:
			return "Not enough workers: build more homes."
	return ""


# ---------------------------------------------------------------- citizen sheet
func _refresh_person() -> void:
	var p := city.pedestrians.person(person_id)
	if p.is_empty():
		person_id = -1
		visible = false
		return
	K.clear(_body)
	var npc_id: StringName = p.get("npc", &"")
	var head := K.hbox(8)
	var c: Dictionary = NpcManager.character(npc_id) if npc_id != &"" else {}
	head.add_child(K.swatch(p.shirt, Vector2(6, 28)))
	var title := K.title(c.name if not c.is_empty() else String(p.who.name), 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(K.button("X", func() -> void:
		city.pedestrians.select(-1)
		city.camera_rig.follow = Callable()
		show_person(-1)))
	_body.add_child(head)
	var follow_btn := K.button("Stop following" if city.camera_rig.follow.is_valid() else "Follow", func() -> void:
		if city.camera_rig.follow.is_valid():
			city.camera_rig.follow = Callable()
		else:
			var id := person_id
			city.camera_rig.follow = func() -> Variant: return city.pedestrians.position_of(id)
			city.camera_rig.focus(city.pedestrians.position_of(id), 30.0)
		refresh(), "Keep the camera on this person")
	if not c.is_empty():
		_npc_sheet(c, follow_btn)
		return
	var who: Dictionary = p.who
	_body.add_child(K.caption("Citizen file  ·  no. %05d" % (int(who.seed) % 100000), 11))
	_body.add_child(K.stat_row("Age", str(who.age)))
	_body.add_child(K.stat_row("Occupation", city.npcs.occupation(who)))
	_body.add_child(K.stat_row("Home", city.npcs.home_text(who)))
	var mood := roundf(city.npcs.mood_of(who))
	var col := K.GOOD if mood >= 60 else (K.WARN if mood >= 40 else K.BAD)
	_body.add_child(K.stat_row("Mood", "%d%%  ·  %s" % [roundi(mood), "happy" if mood >= 60 else ("okay" if mood >= 40 else "unhappy")], col))
	_body.add_child(K.bar(mood, 100.0, col, 336.0))
	_body.add_child(K.caption("Thinks", 11))
	_body.add_child(K.label("\"%s\"" % city.npcs.thought_for(who), 15, K.TEXT, true))
	_body.add_child(follow_btn)
	_fit()


func _npc_sheet(c: Dictionary, follow_btn: Button) -> void:
	_body.add_child(K.caption(String(c.role), 12, K.WARN))
	var s: Dictionary = city.npcs.state[c.id]
	var offer: Dictionary = s.offer
	var active: Dictionary = s.active
	if not offer.is_empty():
		_body.add_child(K.stamp("Request", K.WARN, -3.0))
		_body.add_child(K.label("\"%s\"" % offer.text, 15, K.TEXT, true))
		_body.add_child(K.stat_row("Reward", "%s + happier citizens" % City.fmt_money(float(offer.reward)), K.GOOD))
		var row := K.hbox(8)
		row.add_child(K.button("I'll do it", func() -> void:
			city.npcs.accept(c.id)
			refresh(), "", K.BTN_GREEN))
		row.add_child(K.button("Not now", func() -> void:
			city.npcs.decline(c.id)
			refresh(), "They'll ask again later", K.BTN_GREY))
		_body.add_child(row)
	elif not active.is_empty():
		_body.add_child(K.caption("Request accepted", 13, K.ACCENT))
		_body.add_child(K.label("\"%s\"" % active.text, 15, K.TEXT, true))
		_body.add_child(K.stat_row("Progress", city.npcs.progress_text(active)))
		_body.add_child(K.stat_row("Reward", City.fmt_money(float(active.reward)), K.GOOD))
	else:
		_body.add_child(K.label("\"%s\"" % c.hello, 15, K.TEXT, true))
		_body.add_child(K.caption("Requests completed: %d" % (s.done as Array).size(), 11))
	_body.add_child(follow_btn)
	_fit()


func _fit() -> void:
	for ch in _body.get_children():
		if ch is Label and (ch as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(ch as Label).custom_minimum_size.x = 336
	size = Vector2.ZERO
	_fit_labels()
	reset_size()
	_shrink.call_deferred()
