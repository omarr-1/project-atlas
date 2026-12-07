extends Node
const K := preload("res://scripts/ui/ui_kit.gd")
## Dev tool: renders screenshots.
##   godot --path . res://tools/shot.tscn -- <menu|city|play> <out.png> [days]
## "play" runs a scripted city for N days (zones, power, water, services) and prints statistics.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "city"
	var out: String = args[1] if args.size() > 1 else "/tmp/atlas.png"
	var days := int(args[2]) if args.size() > 2 else 0
	await get_tree().process_frame
	if mode == "menu":
		var m: Node = load("res://scenes/main/main_menu.tscn").instantiate()
		get_tree().root.add_child(m)
		await _wait(1.5)
		await _save(out)
		get_tree().quit()
		return
	# Modes that grow a city with the bot start from the empty map (the bot builds on fixed spots).
	City.starter_town = mode in ["start", "newcity", "menu"]
	var city: City = load("res://scenes/city/city.tscn").instantiate()
	get_tree().root.add_child(city)
	await get_tree().process_frame
	city.clock.set_speed(0)
	city.events.enabled = false
	if mode == "play" or mode == "bot":
		var t := Time.get_ticks_msec()
		CityBot.new(city).run(days)
		print("simulated %d days in %d ms" % [days, Time.get_ticks_msec() - t])
		city.hud.refresh()
		if mode == "bot":
			for r in city.diplomacy.rivals:
				print("%s pop %d culture %d mil %d rel %d war %s target %s" % [r.id, int(r.population), int(r.culture_total), int(r.military), int(r.relation), r.at_war, r.wonder_target])
			print("claimed ", city.culture.claimed)
			var cm := city.commute
			print("commute: %d commuters, avg %.1f min, jammed %d, worst %.2f, sat effect %.1f, breakdown %s" % [cm.commuters, cm.avg_commute, cm.congested_cells, cm.worst_ratio, cm.satisfaction_effect(), city.population.breakdown])
			print("player culture %d rate %.1f tourism %.1f defense %.0f score %d" % [city.culture.culture_total, city.culture.culture_rate, city.culture.tourism_rate, city.diplomacy.player_defense(), city.diplomacy.player_score()])
			get_tree().quit()
			return
	if mode == "math":
		CityBot.new(city).run(days)
		if city.hud.tutorial:
			city.hud.tutorial.finish()
		if city.hud.dialogs.is_open():
			city.hud.dialogs.close()
		city.diplomacy._last_proposal_month = 999999
		city.economy.money = 60000
		var n := 0
		for b: Building in city.buildings.buildings.values():
			if b.def.category in [BuildingDef.Category.COMMERCIAL, BuildingDef.Category.INDUSTRIAL] and n < 6:
				city.rewards.coins[b.uid] = 120.0
				n += 1
		var th: Building = null
		for b: Building in city.buildings.buildings.values():
			if b.def.id == &"town_hall":
				th = b
		city.rewards.teaser_uid = th.uid
		city.rewards.changed.emit()
		city.clock.set_speed(1)
		var cam = city.camera_rig
		cam.target = th.global_position
		cam._target_goal = th.global_position
		cam.distance = 70.0
		cam._distance_goal = 70.0
		await _wait(2.0)
		await _save(out)
		var svc: Building = null
		for b: Building in city.buildings.buildings.values():
			if not b.private and not b.def.is_road() and not city.construction.upgrade_info(b).has("error"):
				svc = b
		Game.math_level = int(OS.get_environment("MATH_LEVEL")) if OS.get_environment("MATH_LEVEL") != "" else 1
		city.hud.foundation_check(svc)
		await _wait(0.6)
		await _save(out.replace(".png", "_check.png"))
		city.hud.dialogs.close()
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 3
		for kind in ["slab", "pillars", "lshape"]:
			var pr: Dictionary = {"slab": MathProblems._slab_volume, "pillars": MathProblems._pillars, "lshape": MathProblems._l_area}[kind].call(rng2, 2, "school")
			pr["level"] = 2 if kind == "pillars" else 1
			MathProblems._finish(pr, rng2)
			city.hud.dialogs.show_math(pr, {"title": "Brain teaser", "color": K.BTN_BLUE, "on_answer": func(ok: bool) -> String: return "You earned $600!" if ok else "", "on_retry": func() -> void: pass})
			await _wait(0.4)
			if kind == "pillars":
				# press a wrong answer to show the worked solution
				var grid: GridContainer = city.hud.dialogs._body.find_children("*", "GridContainer", true, false)[0]
				(grid.get_child((int(pr.correct) + 1) % 4) as Button).pressed.emit()
				await _wait(0.4)
			await _save(out.replace(".png", "_%s.png" % kind))
			city.hud.dialogs.close()
		get_tree().quit()
		return
	if mode == "traffic":
		CityBot.new(city).run(days)
		if city.hud.tutorial:
			city.hud.tutorial.finish()
		if city.hud.dialogs.is_open():
			city.hud.dialogs.close()
		city.diplomacy._last_proposal_month = 999999
		city.clock.set_speed(1)
		# Upgrade the busiest street to an avenue.
		for e: Dictionary in city.commute.worst(6):
			var rb := city.buildings.building_at(e.cell)
			if rb and rb.def.is_road():
				city.buildings.upgrade_road(rb)
		city.commute.daily()
		city.daynight.time_of_day = 8.2 / 24.0
		var cam = city.camera_rig
		var w: Dictionary = city.commute.worst(1)[0] if not city.commute.worst(1).is_empty() else {"cell": Vector2i(45, 44)}
		var tgt: Vector3 = city.buildings.grid.cell_to_world(w.cell)
		cam.target = tgt
		cam._target_goal = tgt
		cam.distance = 60.0
		cam._distance_goal = 60.0
		await _wait(3.0)
		await _save(out)
		city.hud.set_overlay("Traffic")
		cam.distance = 130.0
		cam._distance_goal = 130.0
		await _wait(1.0)
		await _save(out.replace(".png", "_layer.png"))
		city.hud.set_overlay("")
		city.hud.dashboard.open_page("Infrastructure")
		await _wait(0.5)
		await _save(out.replace(".png", "_dash.png"))
		city.hud.dashboard.visible = false
		city.daynight.time_of_day = 18.2 / 24.0
		cam.distance = 75.0
		cam._distance_goal = 75.0
		await _wait(0.6)
		await _save(out.replace(".png", "_dusk.png"))
		city.daynight.time_of_day = 21.5 / 24.0
		await _wait(0.6)
		await _save(out.replace(".png", "_night.png"))
		get_tree().quit()
		return
	if mode == "people":
		CityBot.new(city).run(days)
		city.clock.set_speed(1)
		Game.tutorial_done = false
		if city.hud.dialogs.is_open():
			city.hud.dialogs.close()
		city.diplomacy._last_proposal_month = 999999
		city.hud.start_tutorial()
		if mode == "people" and OS.get_cmdline_user_args().size() > 3:
			# "people <out> <days> intro": screenshot the story cards.
			for k in int(OS.get_cmdline_user_args()[3]):
				city.hud.tutorial._card += 1
			city.hud.tutorial._build_card()
			await _wait(1.0)
			await _save(out.replace(".png", "_intro.png"))
		city.hud.tutorial._end_intro()
		for i in 5:
			city.hud.tutorial._advance()
		var cam = city.camera_rig
		var tgt: Vector3 = city.buildings.grid.cell_to_world(Vector2i(45, 44))
		cam.target = tgt
		cam._target_goal = tgt
		cam.distance = 34.0
		cam._distance_goal = 34.0
		var th: Building = null
		for b: Building in city.buildings.buildings.values():
			if b.def.id == &"town_hall":
				th = b
		city.construction.select_building(th)
		for i in 40:
			await get_tree().process_frame
		await _wait(2.0)
		await _save(out)
		city.hud.tutorial.finish()
		for id in city.npcs.state:
			city.npcs.state[id].cooldown = 0
		city.npcs.daily()
		city.construction.select_building(null)
		# Gather the named characters near the camera so they're in the shot.
		var k := 0
		for wp in city.pedestrians._people:
			if wp.has("npc"):
				city.pedestrians._respawn(wp)
				wp.from = Vector2i(45, 41 + k)
				wp.to = Vector2i(45, 42 + k)
				wp.pos = city.buildings.grid.cell_to_world(wp.from)
				k += 1
		await _wait(1.0)
		city.pedestrians._bubble_timer = 0.0
		await _wait(0.3)
		city.pedestrians._bubble_timer = 0.0
		await _wait(0.5)
		var nid := -1
		for wp in city.pedestrians._people:
			if wp.has("npc") and nid < 0:
				nid = int(wp.id)
		city.pedestrians.select(nid)
		city.construction.person_selected.emit(nid)
		await _wait(0.6)
		await _save(out.replace(".png", "_npc.png"))
		var cid := -1
		for wp in city.pedestrians._people:
			if wp.has("who"):
				cid = int(wp.id)
		city.pedestrians.select(cid)
		city.construction.person_selected.emit(cid)
		await _wait(0.6)
		await _save(out.replace(".png", "_citizen.png"))
		city.construction.start_move(th)
		city.construction._update_hover(Vector2i(50, 40), true)
		await _wait(0.5)
		await _save(out.replace(".png", "_move.png"))
		get_tree().quit()
		return
	if mode == "tech":
		CityBot.new(city).run(days)
		city.population.population = 6000
		city.economy.money = 400000
		for i in [2, 10]:
			city.progression.buy_plot(i)
		city.hud.dialogs.visible = false
		var ids := [&"startup_hub", &"research_lab", &"data_center", &"satellite_station", &"tech_campus",
			&"villa", &"condo", &"cafe", &"bank", &"hotel", &"shopping_mall", &"robotics_factory"]
		# Street along row 60 east of the river bend, buildings on both sides.
		var road := Catalog.get_building(&"road")
		for x in range(20, 58):
			city.buildings.place(road, Vector2i(x, 62), 0, false, true)
		for x in range(20, 58):
			city.buildings.place(road, Vector2i(x, 54), 0, false, true)
		var x0 := 20
		for id: StringName in ids:
			var d := Catalog.get_building(id)
			var at := Vector2i(x0, 63)
			if true:
				var bb := city.buildings.place(d, at, 2, false, true)
				if bb:
					bb.state = Building.State.OPERATING
					x0 += d.footprint.x
		city.daynight.time_of_day = 0.42
		var cam := city.camera_rig
		cam.focus(city.buildings.grid.cell_to_world(Vector2i(26, 64)), 60.0, true)
		cam.set_view(0, 32, 60)
		await _wait(1.5)
		await _save(out)
		cam.focus(city.buildings.grid.cell_to_world(Vector2i(44, 64)), 60.0, true)
		cam.set_view(0, 32, 60)
		await _wait(1.0)
		await _save(out.replace(".png", "_props.png"))
		cam.focus(city.buildings.grid.cell_to_world(Vector2i(48, 48)), -1.0, true)
		cam.set_view(30, 40, 320)
		await _wait(1.5)
		await _save(out.replace(".png", "_wide.png"))
		get_tree().quit()
		return
	if mode == "start":
		# The starting town: what's in it, does it run, and how does it look.
		Game.tutorial_done = true
		var cats := {}
		for x in city.buildings.buildings.values():
			var xb := x as Building
			if not xb.def.is_road():
				cats[xb.def.id] = int(cats.get(xb.def.id, 0)) + 1
		print("START buildings ", cats)
		print("START housing %d pop %d jobs %d" % [city.population.housing, city.population.population, city.population.jobs])
		var m0 := city.economy.money
		city.sync_simulation = true
		for d in 30:
			city.clock.day += 1
			city._on_day(city.clock.day)
		city.sync_simulation = false
		var sup: Dictionary = city.hud.supplies()
		print("START after 30 days: pop %d happy %.0f%% supplies %.0f%% (%s) money %+d" % [city.population.population,
			city.population.satisfaction * 100.0, float(sup.level) * 100.0, sup.worst, int(city.economy.money - m0)])
		print("START ", String(sup.text).replace("\n", " | "))
		var stored := 0.0
		for x in city.buildings.buildings.values():
			stored += (x as Building).stored
		print("START coins waiting %d" % int(stored))
		var states := {}
		for x in city.buildings.buildings.values():
			var xb := x as Building
			if xb.state != Building.State.OPERATING and not xb.def.is_road():
				var k := "%s:%s" % [xb.def.id, Building.State.keys()[xb.state]]
				states[k] = int(states.get(k, 0)) + 1
		print("START not working ", states)
		city.clock.set_speed(1)
		city.camera_rig.focus(city.buildings.grid.cell_to_world(Vector2i(44, 50)), 120.0, true)
		await _wait(1.5)
		await _save(out)
		city.camera_rig.focus(city.buildings.grid.cell_to_world(Vector2i(43, 46)), 55.0, true)
		await _wait(1.0)
		await _save(out.replace(".png", "_close.png"))
		get_tree().quit()
		return
	if mode == "ui":
		# Every main screen, for checking text that overflows its box.
		Game.tutorial_done = true
		CityBot.new(city).run(days)
		city.hud.dialogs.visible = false
		city.clock.set_speed(0)
		var bm := city.buildings
		var th: Building = null
		var shop: Building = null
		var road: Building = null
		var tower: Building = null
		for x in bm.buildings.values():
			var xb := x as Building
			if xb.def.id == &"town_hall":
				th = xb
			elif shop == null and xb.def.category == BuildingDef.Category.COMMERCIAL:
				shop = xb
			elif road == null and xb.def.is_road():
				road = xb
			elif tower == null and xb.def.category == BuildingDef.Category.RESIDENTIAL and xb.def.footprint.x >= 2:
				tower = xb
		th.level = 3
		city.economy.money = 90000
		city.builders.start_upgrade(th)
		shop.stored = 250.0
		shop.store_cap = 600.0
		var n := 0
		var shots := []
		for b: Building in [th, shop, road, tower]:
			if b == null:
				continue
			city.construction.select_building(b)
			await _wait(0.5)
			await _save(out.replace(".png", "_info%d.png" % n))
			n += 1
		city.construction.select_building(null)
		city.pedestrians.select(0)
		city.construction.person_selected.emit(0)
		await _wait(0.5)
		await _save(out.replace(".png", "_person.png"))
		city.hud.info_panel.visible = false
		for tab: String in BuildMenu.TABS:
			city.hud.build_menu._toggle_tab(tab)
			await _wait(0.4)
			await _save(out.replace(".png", "_tab_%s.png" % tab))
		city.hud.build_menu._close_tray()
		for page: String in Dashboard.PAGES:
			city.hud.dashboard.open_page(page)
			await _wait(0.4)
			await _save(out.replace(".png", "_dash_%s.png" % page))
		city.hud.dashboard.visible = false
		city.hud.dialogs.visible = true
		city.hud.foundation_check(shop)
		await _wait(0.5)
		await _save(out.replace(".png", "_math.png"))
		city.hud.dialogs.show_settings()
		await _wait(0.4)
		await _save(out.replace(".png", "_settings.png"))
		city.hud.dialogs.show_pause_menu()
		await _wait(0.4)
		await _save(out.replace(".png", "_pause.png"))
		get_tree().quit()
		return
	if mode == "clash":
		Game.tutorial_done = true
		city.clock.set_speed(1)
		var bm := city.buildings
		var th: Building = null
		var homes: Array[Building] = []
		for x in bm.buildings.values():
			var xb := x as Building
			if xb.def.id == &"town_hall":
				th = xb
			elif xb.def.category == BuildingDef.Category.RESIDENTIAL:
				homes.append(xb)
		# Level showcase on the starting houses: 3, 5, 7, 9.
		var lv := [3, 5, 7, 9, 2, 4]
		for i in mini(homes.size(), lv.size()):
			homes[i].level = lv[i]
			homes[i]._rebuild_model()
		# A shop full of coins, a builder upgrading the Town Hall, another building a shop.
		var shop := Catalog.get_building(&"corner_shop")
		var spot := Vector2i(-1, -1)
		for y in range(44, 54):
			for x in range(36, 46):
				if spot.x < 0 and city.construction.placement_problem(shop, Vector2i(x, y), 0) == "":
					spot = Vector2i(x, y)
		var full := bm.place(shop, spot, 0, false, true)
		full.store_cap = 400.0
		full.stored = 400.0
		city.construction.upgrade(th)
		var spot2 := Vector2i(-1, -1)
		for y in range(44, 54):
			for x in range(36, 46):
				if spot2.x < 0 and city.construction.placement_problem(shop, Vector2i(x, y), 0) == "":
					spot2 = Vector2i(x, y)
		var nb := bm.place(shop, spot2, 0, false)
		city.builders.start_build(nb)
		city.builders.advance(14.0)
		city.hud.bubbles._dirty = true
		city.camera_rig.focus(th.global_position + Vector3(-12, 0, 6), 62.0, true)
		await _wait(1.5)
		await _save(out)
		# Finish the Town Hall upgrade: confetti.
		city.builders.finish_all()
		await _wait(0.5)
		await _save(out.replace(".png", "_done.png"))
		get_tree().quit()
		return
	if mode == "newcity":
		# What a new player sees: story card, then the guided steps with the arrow.
		city.clock.set_speed(1)
		city.hud.start_tutorial()
		await _wait(1.0)
		await _save(out.replace(".png", "_card.png"))
		city.hud.tutorial._end_intro()
		city.hud.tutorial._advance()
		city.hud.tutorial._advance()
		await _wait(1.0)
		await _save(out)
		city.hud.build_menu._toggle_tab("Homes")
		await _wait(0.6)
		await _save(out.replace(".png", "_homes.png"))
		city.hud.build_menu._close_tray()
		city.hud.tutorial._advance()
		city.hud.tutorial._advance()
		await _wait(0.8)
		await _save(out.replace(".png", "_supplies.png"))
		get_tree().quit()
		return
	if mode == "perf":
		# Grow a city, then measure frames at the default camera, close up and zoomed out.
		CityBot.new(city).run(days)
		city.hud.dialogs.visible = false
		city.clock.set_speed(1)
		var cam := city.camera_rig
		for view: Array in [["default", 90.0], ["close", 35.0], ["far", 300.0]]:
			cam.focus(city.buildings.grid.cell_to_world(Vector2i(48, 48)), float(view[1]), true)
			await _wait(1.0)
			var t0 := Time.get_ticks_usec()
			var frames := 0
			var proc := 0.0
			while Time.get_ticks_usec() - t0 < 3000000:
				await get_tree().process_frame
				frames += 1
				proc += Performance.get_monitor(Performance.TIME_PROCESS)
			var vp := get_viewport().get_viewport_rid()
			print("PERF %s: %.1f fps, process %.2f ms, draw calls %d, objects %d, primitives %d" % [view[0], frames / 3.0, proc / frames * 1000.0,
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
			print("   shadow draw calls %d" % RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		var groups := {}
		for n in city.find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			if not gi.is_visible_in_tree():
				continue
			var top: Node = gi
			while top.get_parent() != city and top.get_parent() != null:
				top = top.get_parent()
			var k := top.name
			if top.name == "Buildings":
				var b: Node = gi
				while b.get_parent() != top:
					b = b.get_parent()
				k = "Buildings/" + str((b as Building).def.id if b is Building else b.name)
			groups[k] = int(groups.get(k, 0)) + 1
		var keys := groups.keys()
		keys.sort_custom(func(a, b) -> bool: return int(groups[a]) > int(groups[b]))
		for k in keys.slice(0, 18):
			print("   ", k, ": ", groups[k])
		print("nodes ", get_tree().get_node_count(), " buildings ", city.buildings.buildings.size(), " walkers ", city.pedestrians._people.size())
		get_tree().quit()
		return
	if mode == "civ":
		CityBot.new(city).run(days)
		city.population.peak_population = 5000
		city.economy.money = 200000
		var pyr := Catalog.get_building(&"great_pyramid")
		var placed := 0
		for wid in [&"great_pyramid", &"colosseum"]:
			var w := Catalog.get_building(wid)
			for y in range(30, 66, 2):
				if placed > 0 and wid == &"great_pyramid":
					break
				for x in range(30, 66, 2):
					if city.construction.placement_problem(w, Vector2i(x, y), 0) == "":
						var b := city.buildings.place(w, Vector2i(x, y), 0, false)
						if wid == &"great_pyramid":
							b.construction_left = 0
							city.culture._complete(b)
						else:
							b.construction_left = 30
						b._rebuild_model()
						placed += 1
						break
				if placed > (0 if wid == &"great_pyramid" else 1):
					break
		city.diplomacy.toggle_deal(&"valoria", "export deal")
		city.diplomacy.declare_war(&"korvath")
		for i in 3:
			city.diplomacy.monthly()
		city.terrain.update_rival_skylines(city.diplomacy.rivals)
		city._refresh_all()
		city.hud.refresh()
		await _wait(1.0)
		var dl: Control = city.hud.dialogs
		print("dialog open ", dl.is_open(), " win ", dl._window.size, " pos ", dl._window.position)
		for c in dl._body.get_children():
			print("  ", c.get_class(), " ", (c as Control).size, " ", c.get("text") if c is Label else "")
		await _save(out.replace(".png", "_memo.png"))
		dl.close()
		await _wait(0.3)
		await _save(out)
		city.hud.dashboard.open_page("Culture")
		await _wait(0.4)
		await _save(out.replace(".png", "_culture.png"))
		city.hud.dashboard.open_page("Rivals")
		await _wait(0.4)
		await _save(out.replace(".png", "_rivals.png"))
		city.hud.dashboard.visible = false
		city.hud.build_menu._toggle_tab("Wonders")
		await _wait(0.4)
		await _save(out.replace(".png", "_wonders.png"))
		city.hud.build_menu._close_tray()
		var cam := city.get_node_or_null("CameraRig")
		if cam:
			cam.set_process(false)
			cam.set_physics_process(false)
			var c3: Camera3D = cam.get_node("Camera3D")
			var a := deg_to_rad(270.0)
			c3.global_position = Vector3(48 * 4, 60, 48 * 4)
			c3.look_at(c3.global_position + Vector3(sin(a), -0.08, -cos(a)) * 100.0)
			c3.fov = 50
		await _wait(1.0)
		await _save(out.replace(".png", "_far.png"))
		get_tree().quit()
		return
	await _wait(1.0)
	await _save(out)
	if mode == "play":
		city.hud.dashboard.open_page("Population")
		await _wait(0.3)
		await _save(out.replace(".png", "_dash.png"))
		city.hud.dashboard.visible = false
		city.hud.build_menu._toggle_tab("Utilities")
		city.construction.start_build(Catalog.get_building(&"coal_plant"))
		city.construction._update_hover(Vector2i(40, 36), true)
		await _wait(0.3)
		await _save(out.replace(".png", "_menu.png"))
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("saved ", file)
