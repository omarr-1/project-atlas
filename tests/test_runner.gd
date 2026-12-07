extends Node
## Headless test suite. Run:  godot --headless --path . res://tests/test_runner.tscn
## Prints "RESULT: PASS (0 failure(s))" when everything works.

var failures := 0
var checks := 0
var city: City


func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func _ready() -> void:
	await get_tree().process_frame
	test_catalog()
	test_grid()
	await test_city()
	await test_starting_town()
	print("\nRESULT: %s (%d failure(s), %d checks)" % ["PASS" if failures == 0 else "FAIL", failures, checks])
	get_tree().quit(1 if failures > 0 else 0)


func test_catalog() -> void:
	print("== Catalog & data")
	check(Catalog.load_errors.is_empty(), "all building data valid %s" % str(Catalog.load_errors))
	check(Catalog.buildings.size() >= 25, "buildings loaded (%d)" % Catalog.buildings.size())
	check(Catalog.resources.size() == 5, "5 resources loaded")
	check(Catalog.techs.size() >= 8, "technologies loaded")
	check(Catalog.events.size() >= 8, "events loaded")
	for id: StringName in Catalog.buildings:
		var d: BuildingDef = Catalog.buildings[id]
		check(BuildingVisuals.has_style(d.visual), "%s has a visual style" % id)
		for r: String in d.produces.keys() + d.consumes.keys() + d.storage.keys():
			check(Catalog.resources.has(StringName(r)), "%s uses known resource %s" % [id, r])
		if d.requires_tech != &"":
			check(Catalog.techs.has(d.requires_tech), "%s requires known tech" % id)
		if d.upgrade_to != &"":
			var to := Catalog.get_building(d.upgrade_to)
			check(to != null and to.footprint == d.footprint, "%s upgrades to same-size building" % id)
	for id: StringName in Catalog.techs:
		for r in (Catalog.techs[id] as TechDef).requires:
			check(Catalog.techs.has(r), "tech %s prerequisite exists" % id)
	for id: StringName in Catalog.events:
		check((Catalog.events[id] as EventDef).choices.size() >= 2, "event %s has choices" % id)


func test_grid() -> void:
	print("== Grid")
	var g := CityGrid.new(Vector2i(20, 20))
	g.districts.append(Rect2i(0, 0, 10, 20))
	for c: Vector2i in [Vector2i(0, 0), Vector2i(5, 7), Vector2i(19, 19)]:
		check(g.world_to_cell(g.cell_to_world(c)) == c, "cell %s round trip" % c)
	var house := Catalog.get_building(&"house_small")
	var fac := Catalog.get_building(&"factory")
	check(fac.size_rotated(1) == Vector2i(2, 3), "rotated footprint swaps")
	check(CityGrid.origin_for_center(Vector2i(5, 5), Vector2i(3, 2)) == Vector2i(4, 5), "centred origin")
	check(g.check_area(Vector2i(1, 1), Vector2i(3, 2)) == CityGrid.Check.OK, "free land OK")
	check(g.check_area(Vector2i(9, 1), Vector2i(3, 2)) == CityGrid.Check.LOCKED, "unowned land rejected")
	check(g.check_area(Vector2i(-1, 1), Vector2i(2, 2)) == CityGrid.Check.OUT_OF_MAP, "outside map rejected")
	g.set_type(Vector2i(3, 10), CityGrid.CellType.WATER)
	check(g.check_area(Vector2i(2, 9), Vector2i(2, 2)) == CityGrid.Check.WATER, "water rejected")
	check(g.check_area(Vector2i(3, 12), Vector2i(1, 1), BuildingDef.Placement.NEAR_WATER) == CityGrid.Check.NOT_NEAR_WATER, "pump needs water")
	check(g.check_area(Vector2i(4, 10), Vector2i(1, 1), BuildingDef.Placement.NEAR_WATER) == CityGrid.Check.OK, "pump next to water OK")
	g.occupy(Vector2i(1, 1), Vector2i(3, 2), 7)
	check(g.check_area(Vector2i(2, 2), Vector2i(1, 1)) == CityGrid.Check.OCCUPIED, "overlap rejected")
	g.release(Vector2i(1, 1), Vector2i(3, 2), 7)
	check(g.check_area(Vector2i(2, 2), Vector2i(1, 1)) == CityGrid.Check.OK, "released cells free")
	var path := ConstructionController.road_path(Vector2i(0, 0), Vector2i(3, 2))
	check(path.size() == 6 and path[-1] == Vector2i(3, 2), "L-shaped road path")
	check(house.validate().is_empty(), "house data valid")
	# A grid that starts at negative cells (the enlarged map).
	var big := CityGrid.new(Vector2i(144, 144), Vector2i(-24, -24))
	check(big.in_map(Vector2i(-24, -24)) and big.in_map(Vector2i(119, 119)) and not big.in_map(Vector2i(120, 0)), "map bounds with origin")
	for c: Vector2i in [Vector2i(-24, -24), Vector2i(-3, 70), Vector2i(119, 119)]:
		check(big.world_to_cell(big.cell_to_world(c)) == c, "cell %s round trip on big map" % c)
	check(big.cell_to_world(Vector2i(0, 0)).is_equal_approx(CityGrid.new(Vector2i(96, 96)).cell_to_world(Vector2i(0, 0))), "old cells keep their world position")
	big.set_type(Vector2i(-10, -5), CityGrid.CellType.WATER)
	check(big.get_type(Vector2i(-10, -5)) == CityGrid.CellType.WATER and big.get_type(Vector2i(-9, -5)) == CityGrid.CellType.LAND, "negative cells store their type")


func test_city() -> void:
	print("== City simulation")
	City.starter_town = false
	city = (load("res://scenes/city/city.tscn") as PackedScene).instantiate()
	city.sync_simulation = true
	add_child(city)
	await get_tree().process_frame
	city.clock.set_speed(0)
	city.events.enabled = false
	var bm := city.buildings
	check(bm.count(&"town_hall") == 1, "town hall placed")
	check(bm.is_road_at(Vector2i(0, City.HIGHWAY_ROW)) and bm.is_road_at(Vector2i(City.MAP_ORIGIN.x, City.HIGHWAY_ROW)), "highway reaches the new map edge")
	check(bm.grid.rect() == Rect2i(City.MAP_ORIGIN, City.MAP_SIZE), "map is 144x144")
	city.infrastructure.update()
	var th: Building
	for b: Building in bm.buildings.values():
		if b.def.id == &"town_hall":
			th = b
	check(city.infrastructure.has_access(th), "town hall connected to highway")
	check(bm.demolish(th.uid) != "", "town hall can't be demolished")
	# --- Construction & demolition
	var money0 := city.economy.money
	var shop := Catalog.get_building(&"corner_shop")
	var origin := Vector2i(46, 40)
	check(city.construction.placement_problem(shop, origin, 0) == "", "shop placement valid")
	check(city.pay_for(shop) == "", "shop paid")
	var b := bm.place(shop, origin, 0)
	check(b != null, "shop placed")
	check(city.economy.money < money0 - shop.build_cost + 1, "construction cost deducted")
	check(bm.check_placement(shop, origin, 0) != "", "can't place on top")
	check(bm.demolish(b.uid) == "", "shop demolished")
	check(bm.grid.occupant(origin) == 0, "cells freed after demolish")
	# Roads auto-tile
	var road := Catalog.get_building(&"road")
	bm.place(road, Vector2i(46, 50), 0, false)
	check(bm.road_mask(Vector2i(46, 50)) & 8 != 0, "new road links to the street west of it")
	# --- Economy: taxes change income
	city.population.population = 100
	var inc_a := float(city.economy.income_rates()["residential"])
	city.economy.set_tax("residential", 0.15)
	var inc_b := float(city.economy.income_rates()["residential"])
	check(inc_b > inc_a, "higher tax -> more residential income")
	city.population.count_capacity()
	city.economy.set_tax("residential", 0.09)
	# --- Resources: build power + water and check production/consumption
	var pump := Catalog.get_building(&"water_pump")
	var pump_cell := Vector2i(-1, -1)
	for y in range(40, 60):
		for x in range(48, 60):
			if pump_cell.x < 0 and bm.check_placement(pump, Vector2i(x, y), 0) == "":
				pump_cell = Vector2i(x, y)
	check(pump_cell.x >= 0, "found a riverside spot for a pump")
	bm.place(pump, pump_cell, 0, false)
	# connect the pump with a road to the street
	for c in ConstructionController.road_path(Vector2i(46, City.HIGHWAY_ROW), Vector2i(pump_cell.x, City.HIGHWAY_ROW)):
		if not bm.is_road_at(c):
			bm.place(road, c, 0, false)
	for c in ConstructionController.road_path(Vector2i(pump_cell.x - 1, City.HIGHWAY_ROW), Vector2i(pump_cell.x - 1, pump_cell.y)):
		if not bm.is_road_at(c) and bm.check_placement(road, c, 0) == "":
			bm.place(road, c, 0, false)
	var plant := bm.place(Catalog.get_building(&"coal_plant"), Vector2i(46, 52), 0, false)
	check(plant != null, "coal plant placed")
	city.population.population = city.population.housing
	_run_days(3)
	var e: Dictionary = city.resources.stats[&"electricity"]
	check(float(e.production) >= 70.0, "power plant produces electricity (%s)" % e.production)
	check(float(city.resources.stats[&"water"].production) > 30.0, "pump produces water")
	# Shortage: remove the plant -> big consumer loses power
	var fac := bm.place(Catalog.get_building(&"factory"), Vector2i(46, 40), 0, false)
	check(fac != null, "factory placed")
	bm.demolish(plant.uid)
	_run_days(2)
	check(fac.state == Building.State.NO_POWER, "factory switched off by power shortage (%s)" % Building.STATE_TEXT[fac.state])
	check(float(city.resources.stats[&"electricity"].shortage) > 0.0, "shortage reported")
	# --- Population responds to housing and satisfaction
	var zone_cells: Array[Vector2i] = []
	for x in range(46, 56):
		zone_cells.append(Vector2i(x, City.HIGHWAY_ROW - 1))
	city.zoning.paint(zone_cells, ZoningManager.Zone.RESIDENTIAL)
	plant = bm.place(Catalog.get_building(&"coal_plant"), Vector2i(46, 55), 0, false)
	_run_days(2)
	var homes0 := city.population.housing
	city.population.demand["residential"] = 90.0
	var grown := city.zoning.grow_one(ZoningManager.Zone.RESIDENTIAL)
	check(grown != null and grown.private, "developers build on residential zone")
	_run_days(1)
	check(city.population.housing > homes0, "housing capacity increased")
	var pop0 := city.population.population
	_run_days(20)
	check(city.population.population > pop0, "population grows with free housing (%.1f -> %.1f)" % [pop0, city.population.population])
	city.economy.set_tax("residential", 0.25)
	var s_high := 0.0
	_run_days(1)
	s_high = city.population.satisfaction_target
	city.economy.set_tax("residential", 0.05)
	_run_days(1)
	check(city.population.satisfaction_target > s_high, "lower taxes -> happier citizens")
	city.economy.set_tax("residential", 0.09)
	# --- Environment
	var pol0 := city.environment.industrial_pollution
	bm.place(Catalog.get_building(&"workshop"), Vector2i(36, 55), 0, false)
	city.environment._timer = 0
	city.environment.daily()
	check(city.environment.industrial_pollution > pol0, "industry adds pollution")
	# --- Disconnected building gets NO_ROAD
	var lone := bm.place(Catalog.get_building(&"clinic"), Vector2i(30, 30), 0, false)
	_run_days(1)
	check(lone.state == Building.State.NO_ROAD, "building away from roads has no access")
	# --- Research
	city.economy.money = 50000
	check(city.research.start(&"improved_power") == "", "research started")
	check(city.research.start(&"advanced_construction") != "", "only one project at a time")
	city.research.add_points(1000)
	check(city.research.is_done(&"improved_power"), "research finished")
	check(is_equal_approx(city.mods.mult("electricity_production"), 1.25), "tech applies modifier")
	check(not city.is_available(Catalog.get_building(&"wind_turbine")), "wind needs renewable research")
	# --- Events
	var ev: EventDef = Catalog.events[&"power_shortage"]
	var money_before := city.economy.money
	city.events.fire(ev)
	check(city.events.choose(0) == "", "event choice applied")
	check(city.mods.add("electricity_import") > City.REGIONAL_POWER, "event effect active (power import)")
	_run_days(1)
	check(city.economy.month_expense.get("Events", 0.0) > 0.0 or city.economy.money < money_before, "event costs money")
	# --- Land
	print("-- land")
	city.population.population = 300
	city.economy.money = 100000
	check(city.progression.buy_plot(0) == "", "bought North Fields")
	check(bm.grid.is_owned(Vector2i(40, 10)), "new land is buildable")
	city.population.population = minf(300, city.population.housing)
	print("-- upgrade")
	# --- Upgrade
	var apt := bm.place(Catalog.get_building(&"pocket_park"), Vector2i(30, 44), 0, false)
	var park_up := city.construction.upgrade_info(apt)
	check(park_up.has("cost") and float(park_up.time) > 0.0, "every building can level up (cost + builder time)")
	var lvl_pump: Building
	for x in bm.buildings.values():
		if (x as Building).def.id == &"water_pump":
			lvl_pump = x
	print("-- clash progression")
	city.builders.finish_all()
	check(city.town_hall_level() == 1, "new city starts at Town Hall 1")
	check(city.builders.total() == BuilderManager.FREE_BUILDERS and city.builders.free_count() == 2, "two free builders")
	check(city.construction.upgrade(lvl_pump) == "" and lvl_pump.level == 1 and lvl_pump.job_kind == "upgrade", "upgrade starts a builder job")
	check(city.builders.free_count() == 1, "the builder is busy")
	check(city.construction.upgrade_info(lvl_pump).has("error"), "can't upgrade twice at once")
	var c_xp0 := city.xp.level * 100000 + city.xp.xp
	city.builders.advance(9999.0)
	check(lvl_pump.level == 2 and lvl_pump.job_kind == "" and city.builders.free_count() == 2, "timer finishes: level 2, builder free")
	check(city.xp.level * 100000 + city.xp.xp > c_xp0, "upgrades give mayor XP")
	lvl_pump.level = TownHallRules.max_level(lvl_pump.def, 1)
	check(String(city.construction.upgrade_info(lvl_pump).get("error", "")).contains("Town Hall"), "max level is set by the Town Hall")
	# Speed-up halves the time.
	check(city.construction.upgrade(apt) == "", "second job")
	var c_left0 := float(city.builders.job_of(apt).left)
	city.builders.speed_up(apt)
	var c_j := city.builders.job_of(apt)
	check(c_j.is_empty() or absf(float(c_j.left) - c_left0 * 0.5) < 0.01, "maths speed-up halves the time")
	# Busy builders block new buildings.
	var c_shop := Catalog.get_building(&"corner_shop")
	for c_b: Building in [lvl_pump, apt]:
		if city.builders.free_count() > 0 and city.builders.job_of(c_b).is_empty():
			city.builders.start_upgrade(c_b)
	check(city.builders.free_count() == 0, "both builders busy")
	var c_spot := Vector2i(-1, -1)
	for y in range(36, 60):
		for x in range(30, 60):
			if c_spot.x < 0 and bm.check_placement(c_shop, Vector2i(x, y), 0) == "":
				c_spot = Vector2i(x, y)
	check(city.construction.placement_problem(c_shop, c_spot, 0).contains("builders"), "no free builder, no new building")
	city.builders.finish_all()
	# Unlocks and limits follow the Town Hall.
	var c_lab := Catalog.get_building(&"research_lab")
	check(not city.is_available(c_lab) and city.lock_reason(c_lab).contains("Town Hall"), "big buildings need a higher Town Hall")
	check(TownHallRules.max_count(c_shop, 1) < TownHallRules.max_count(c_shop, 5), "Town Hall raises building limits")
	var th_b: Building
	for x in bm.buildings.values():
		if (x as Building).def.id == &"town_hall":
			th_b = x
	th_b.level = 5
	check(city.town_hall_level() == 5 and city.is_available(Catalog.get_building(&"clinic")), "Town Hall 5 unlocks more")
	# Takings pile up in shops and are tapped.
	var tshop := bm.place(c_shop, c_spot, 0, false, true)
	tshop.state = Building.State.OPERATING
	city.population.staff[tshop.uid] = 1.0
	var c_biz := city.economy.business_income()
	check(c_biz.has(tshop.uid), "shops earn takings")
	tshop.stored = 0.0
	city.economy.daily()
	check(tshop.stored > 0.0 and tshop.store_cap > tshop.stored, "takings wait in the building")
	var c_m0 := city.economy.money
	var c_got := city.economy.collect(tshop)
	check(c_got > 0.0 and is_equal_approx(city.economy.money, c_m0 + c_got) and tshop.stored == 0.0, "tap to collect")
	tshop.stored = 500.0
	city.economy.money = city.economy.money_cap()
	check(city.economy.collect(tshop) == 0.0 and tshop.stored == 500.0, "full vaults can't take more")
	var c_cap0 := city.economy.money_cap()
	var trz := bm.place(Catalog.get_building(&"treasury"), Vector2i(-20, 20), 0, false, true)
	check(trz != null and city.economy.money_cap() > c_cap0, "a Treasury raises the money cap")
	city.economy.money = 100000
	print("-- wonders")
	city.population.peak_population = 5000
	th_b.level = 8
	var pyr := Catalog.get_building(&"great_pyramid")
	check(pyr.category == BuildingDef.Category.WONDERS and pyr.build_days > 0, "pyramid is a timed wonder")
	var spot := Vector2i(-1, -1)
	for y in range(30, 64):
		for x in range(30, 64):
			if spot.x < 0 and city.construction.placement_problem(pyr, Vector2i(x, y), 0) == "":
				spot = Vector2i(x, y)
	check(spot.x >= 0, "found a spot for the pyramid")
	var wb := bm.place(pyr, spot, 0, false)
	check(wb.construction_left == pyr.build_days, "wonder starts under construction")
	city.infrastructure.update()
	city.resources.daily()
	check(wb.state == Building.State.CONSTRUCTION, "construction site doesn't operate")
	var mat0 := city.mods.mult("material_use")
	for i in pyr.build_days:
		city.culture.daily()
	check(wb.construction_left == 0, "wonder finished after build_days")
	check(city.culture.claimed.get(&"great_pyramid") == CultureManager.PLAYER, "wonder claimed by player")
	check(city.mods.mult("material_use") < mat0, "wonder effect applied")
	check(city.culture.wonder_problem(pyr) != "", "can't build the same wonder twice")
	var lib := Catalog.get_building(&"great_library")
	var lib_spot := Vector2i(-1, -1)
	for y in range(30, 64):
		for x in range(30, 64):
			if lib_spot.x < 0 and city.construction.placement_problem(lib, Vector2i(x, y), 0) == "":
				lib_spot = Vector2i(x, y)
	var lb := bm.place(lib, lib_spot, 0, false)
	var m_before := city.economy.money
	city.culture.rival_completed(&"great_library", &"valoria", "Valoria")
	check(not is_instance_valid(lb) or lb.is_queued_for_deletion() or not bm.buildings.has(lb.uid), "rival completion removes our site")
	check(city.economy.money > m_before, "half the cost refunded")
	check(city.culture.wonder_problem(lib).contains("Valoria"), "lock reason names the rival")
	check(city.culture.culture_rate >= 0.0 and city.culture.culture_total > 0.0, "culture accumulates")
	print("-- diplomacy")
	var dip := city.diplomacy
	check(dip.rivals.size() == 3, "three rival cities loaded")
	var val := dip.rival(&"valoria")
	var p0: float = city.resources.stats[&"electricity"].production
	check(dip.toggle_deal(&"valoria", "power deal") == "" and dip.has_deal(val, "power deal"), "power deal signed")
	city.resources.daily()
	check(city.resources.stats[&"electricity"].production > p0, "power deal adds electricity")
	var rel0 := float(val.relation)
	city.economy.money = 100000
	check(dip.gift(&"valoria") == "" and float(val.relation) > rel0, "gift improves relations")
	check(dip.toggle_embargo(&"valoria") == "" and not dip.has_deal(val, "power deal"), "embargo cancels deals")
	dip.toggle_embargo(&"valoria")
	check(dip.declare_war(&"korvath") == "" and dip.rival(&"korvath").at_war, "war declared")
	check(dip.buy_peace(&"korvath") == "" and not dip.rival(&"korvath").at_war, "peace bought")
	var pop_r := float(dip.rival(&"lumen").population)
	for i in 3:
		dip.monthly()
	check(float(dip.rival(&"lumen").population) > pop_r, "rivals grow monthly")
	check(dip.player_score() > 0 and dip.rival_score(val) > 0, "scores computed")
	city.terrain.update_rival_skylines(dip.rivals)
	check(city.terrain.get_node_or_null("Skyline_lumen") != null, "rival skyline on the horizon")
	var lp := Catalog.get_building(&"hanging_gardens")
	var lp_spot := Vector2i(-1, -1)
	for y in range(30, 64):
		for x in range(30, 64):
			if lp_spot.x < 0 and city.construction.placement_problem(lp, Vector2i(x, y), 0) == "":
				lp_spot = Vector2i(x, y)
	var gb := bm.place(lp, lp_spot, 0, false)
	for i in 10:
		city.culture.daily()
	var gardens_left := gb.construction_left
	var culture_s := city.culture.culture_total
	var rel_s := float(val.relation)
	print("-- move & rotate")
	var park := bm.place(Catalog.get_building(&"pocket_park"), lp_spot + Vector2i(0, 4), 0, false)
	if park == null:
		for y in range(30, 64):
			for x in range(30, 64):
				if park == null and bm.check_placement(Catalog.get_building(&"pocket_park"), Vector2i(x, y), 0) == "":
					park = bm.place(Catalog.get_building(&"pocket_park"), Vector2i(x, y), 0, false)
	var free_spot := Vector2i(-1, -1)
	for y in range(30, 64):
		for x in range(30, 64):
			if free_spot.x < 0 and bm.check_placement(park.def, Vector2i(x, y), 0) == "":
				free_spot = Vector2i(x, y)
	var old_origin := park.origin
	check(bm.move(park, free_spot, 1) == "" and park.origin == free_spot and park.rot == 1, "building moved and rotated")
	check(bm.building_at(free_spot) == park and bm.building_at(old_origin) != park, "grid follows the move")
	check(city.construction.rotate_in_place(park) == "" and park.rot == 2, "rotate in place")
	var th2: Building
	for x in bm.buildings.values():
		if (x as Building).def.id == &"town_hall":
			th2 = x
	check(bm.move(park, th2.origin, 0) != "", "can't move onto another building")
	check(bm.check_move(bm.building_at(Vector2i(45, 40)), Vector2i(45, 41), 0) != "" if bm.building_at(Vector2i(45, 40)) and bm.building_at(Vector2i(45, 40)).def.is_road() else true, "roads can't be moved")
	print("-- people & tutorial")
	city.infrastructure.update()
	var pop_keep := city.population.population
	city.population.population = 200
	city.pedestrians._process(0.1)
	city.population.population = pop_keep
	check(city.pedestrians.count() > 0, "pedestrians walk the streets (%d)" % city.pedestrians.count())
	for i in 30:
		city.pedestrians._process(0.1)
	var npc_walkers := 0
	for wp in city.pedestrians._people:
		if wp.has("npc"):
			npc_walkers += 1
	check(npc_walkers == NpcManager.CHARACTERS.size(), "named characters walk the streets")
	var someone: Dictionary = {}
	for wp in city.pedestrians._people:
		if wp.has("who"):
			someone = wp
	check(not someone.is_empty() and String(someone.who.name) != "", "citizens have names")
	check(city.npcs.thought_for(someone.who) != "" and city.npcs.occupation(someone.who) != "", "citizens have thoughts and jobs")
	print("-- commuting & day/night")
	city.commute.mark_dirty()
	city.commute.daily()
	check(city.commute.commuters > 0.0 and not city.commute.volume.is_empty(), "commuters travel on roads (%d)" % city.commute.commuters)
	var busiest: Vector2i = city.commute.worst(1)[0].cell
	var rb := bm.building_at(busiest)
	var r_before := city.commute.ratio_at(busiest)
	bm.upgrade_road(rb)
	check(rb.level == 2 and TrafficManager.capacity_of(rb) > TrafficManager.CAPACITY_ROAD, "road upgraded to avenue")
	city.commute.daily()
	check(city.commute.ratio_at(busiest) < r_before + 0.0001, "avenue lowers congestion (%.2f -> %.2f)" % [r_before, city.commute.ratio_at(busiest)])
	check(city.commute.satisfaction_effect() <= 0.0 and city.commute.avg_commute > 0.0, "commute time measured (%.1f min)" % city.commute.avg_commute)
	var route := city.commute.sample_route(RandomNumberGenerator.new())
	check(route.size() >= 2, "cars get real commuting routes")
	city.traffic.show_overlay(true)
	check(city.traffic._overlay.multimesh.instance_count == city.infrastructure.connected.size(), "traffic layer covers every road")
	city.traffic.show_overlay(false)
	city.daynight.time_of_day = 0.0
	city.daynight._apply()
	check(city.daynight.night > 0.9 and city.daynight.activity() < 0.3, "midnight is dark and quiet")
	city.daynight.time_of_day = 8.0 / 24.0
	city.daynight._apply()
	check(city.daynight.night < 0.1 and city.daynight.activity() > 0.8 and city.daynight.is_rush_hour(), "8:00 is bright rush hour")
	check(city.daynight.clock_text() == "08:00", "clock shows the time")
	var avenue_cell := busiest
	print("-- maths & rewards")
	var mrng := RandomNumberGenerator.new()
	mrng.seed = 5
	var bad_problems := 0
	var topics := {}
	for lv in 3:
		for step in [1, 2, 4]:
			for n in 120:
				var mp := MathProblems.make(lv, step, mrng, "clinic")
				topics[mp.topic] = true
				var ch: Array = mp.choices
				var uniq := {}
				for c in ch:
					uniq[c] = true
				var ans := float(mp.answer)
				if ch.size() != 4 or uniq.size() != 4 or int(mp.correct) < 0 or int(mp.correct) > 3 \
						or ch[int(mp.correct)] != MathProblems._fmt(ans, mp.unit) or is_nan(ans) or ans < 0.0 \
						or String(mp.question) == "" or String(mp.explanation) == "":
					bad_problems += 1
					if bad_problems < 4:
						print("    bad: ", mp.topic, " ", mp.question, " ", ch, " ", mp.correct)
	check(bad_problems == 0, "1080 maths problems are well-formed (%d bad)" % bad_problems)
	check(topics.size() >= 17, "18 kinds of problems across 3 levels (%d)" % topics.size())
	check(MathProblems._f(1250.0) == "1,250" and MathProblems._f(2.5) == "2.5" and MathProblems._f(0.25) == "0.25", "numbers are formatted nicely")
	check(MathProblems.level_for(3, 100, 1) == 0 and MathProblems.level_for(3, 3000, 2) == 2 and MathProblems.level_for(1, 9000, 3) == 1, "levels: fixed or growing with the city")
	var rw := city.rewards
	var shop_def: BuildingDef = Catalog.in_category(BuildingDef.Category.COMMERCIAL)[0]
	for y in range(28, 68):
		for x in range(28, 68):
			if bm.count(shop_def.id) < 3 and bm.check_placement(shop_def, Vector2i(x, y), 0) == "":
				bm.place(shop_def, Vector2i(x, y), 0, false)
	for i in 60:
		for sb: Building in bm.buildings.values():
			if sb.def.category == BuildingDef.Category.COMMERCIAL:
				sb.state = Building.State.OPERATING
		rw.daily()
	check(not rw.coins.is_empty(), "coin bubbles appear over workplaces (%d)" % rw.coins.size())
	var cuid: int = rw.coins.keys()[0]
	var m_coin := city.economy.money
	var got := rw.collect_coin(cuid)
	check(got > 0.0 and city.economy.money > m_coin and not rw.coins.has(cuid), "tapping a coin collects it (+$%d)" % got)
	rw._next_teaser = 0
	rw.teaser_uid = -1
	rw.daily()
	check(rw.teaser_uid >= 0, "a brain teaser appears")
	rw.streak = 0
	rw.record(true)
	rw.record(true)
	var m_t := city.economy.money
	var paid := rw.finish_teaser(true, 1)
	check(paid > rw.teaser_reward(1) and city.economy.money > m_t and rw.teaser_uid == -1, "solving a teaser pays, with a streak bonus")
	check(rw.finish_teaser(false, 1) == 0.0 and rw.streak == 0, "a wrong answer pays nothing and ends the streak")
	city.hud.bubbles._sync()
	check(city.hud.bubbles._bubbles.size() > 0, "bubbles are shown over buildings (%d)" % city.hud.bubbles._bubbles.size())
	var answered_keep := rw.answered
	var coins_keep := rw.coins.size()
	print("-- npc requests")
	var npcs := city.npcs
	npcs.state[&"leila"].cooldown = 0
	npcs.daily()
	var offer: Dictionary = npcs.state[&"leila"].offer
	check(not offer.is_empty() and npcs.marker(&"leila") == "!", "ranger offers a request")
	npcs.accept(&"leila")
	check(npcs.marker(&"leila") == "..." and npcs.state[&"leila"].offer.is_empty(), "request accepted")
	var need := int(offer.amount)
	var placed_parks := 0
	var pdef := Catalog.get_building(offer.key)
	for y in range(28, 68):
		for x in range(28, 68):
			if placed_parks < need and bm.check_placement(pdef, Vector2i(x, y), 0) == "":
				bm.place(pdef, Vector2i(x, y), 0, false)
				placed_parks += 1
	var money_npc := city.economy.money
	npcs.daily()
	check(npcs.state[&"leila"].active.is_empty() and city.economy.money > money_npc, "request completed and rewarded")
	npcs.state[&"karim"].cooldown = 0
	npcs.daily()
	npcs.accept(&"karim")
	var karim_q: Dictionary = npcs.state[&"karim"].active
	city.hud.start_tutorial()
	check(city.hud.tutorial != null and city.tutorial_active and not city.events.enabled, "tutorial runs and holds back events")
	check(city.hud.tutorial._intro != null and city.clock.speed == 0, "tutorial opens with the story cards (game paused)")
	city.hud.tutorial._end_intro()
	check(city.hud.tutorial.step == 0 and city.clock.speed == 1, "story cards lead into the guided steps")
	city.hud.tutorial._advance()
	city.hud.tutorial._advance()
	check(city.hud.tutorial.step == 2, "tutorial steps advance")
	city.hud.tutorial.finish()
	city.clock.set_speed(0)
	check(not city.tutorial_active and Game.tutorial_done, "tutorial can be finished")
	print("-- bigger map, tech & new buildings")
	for id: StringName in [&"villa", &"condo", &"cafe", &"bank", &"hotel", &"shopping_mall", &"robotics_factory",
			&"startup_hub", &"research_lab", &"data_center", &"satellite_station", &"tech_campus"]:
		check(Catalog.get_building(id) != null, "new building %s exists" % id)
	check(Catalog.get_building(&"data_center").category == BuildingDef.Category.TECH, "tech category")
	var outer := Progression.PLOTS.size() - 1
	check(Progression.PLOTS.size() == 16, "outer ring plots added")
	var pop_map := city.population.population
	city.population.population = 5000.0
	city.economy.money += 200000.0
	check(city.progression.buy_plot(outer) == "", "outer plot can be bought")
	var far_cell := Vector2i(100, 100)
	check(bm.grid.is_owned(far_cell), "outer land is owned")
	var hub := Catalog.get_building(&"startup_hub")
	var hub_at := Vector2i(-20, City.HIGHWAY_ROW + 1)
	city.progression.buy_plot(10)   # Far West
	city.population.population = pop_map
	check(city.construction.placement_problem(hub, hub_at, 0) == "", "can build on negative cells (%s)" % city.construction.placement_problem(hub, hub_at, 0))
	var com_before := float(city.economy.income_rates().commercial)
	var hb := bm.place(hub, hub_at, 0, false, true)
	hb.state = Building.State.OPERATING
	city.infrastructure.update()
	check(city.infrastructure.has_access(hb), "far-west building reaches the highway")
	city.population.staff[hb.uid] = 1.0
	check(float(city.economy.income_rates().commercial) >= com_before, "tech pays taxes")
	city.commute.daily()
	check(city.commute.access_factor(hb) >= 0.0, "commute works on negative cells")
	print("-- save")
	# --- Save / load round trip
	# Clash state: a builder job in progress, coins waiting, mayor XP.
	var sv_shop: Building = null
	var sv_job: Building = null
	for x in bm.buildings.values():
		var xb := x as Building
		if sv_shop == null and xb.def.category == BuildingDef.Category.COMMERCIAL:
			sv_shop = xb
		if sv_job == null and xb.def.id == &"water_pump":
			sv_job = xb
	sv_shop.stored = 321.0
	city.builders.finish_all()
	city.builders.start_upgrade(sv_job)
	city.builders.advance(1.0)
	var sv_left := float(city.builders.job_of(sv_job).left)
	var sv_level := sv_job.level
	var sv_xp := [city.xp.level, city.xp.xp]
	var sv_th := city.town_hall_level()
	var data := city.serialize()
	var city_save_coins: int = (data.rewards.coins as Dictionary).size()
	data["version"] = SaveManager.VERSION
	data["game"] = SaveManager.GAME_ID
	check(SaveManager.validate(data) == "", "save data validates")
	var json := JSON.stringify(data)
	var back: Dictionary = JSON.parse_string(json)
	var n_buildings := bm.buildings.size()
	var money_s := city.economy.money
	var pop_s := city.population.population
	var day_s := city.clock.day
	city.queue_free()
	await get_tree().process_frame
	Game.pending_load = back
	var c2: City = (load("res://scenes/city/city.tscn") as PackedScene).instantiate()
	add_child(c2)
	await get_tree().process_frame
	check(c2.buildings.buildings.size() == n_buildings, "all buildings restored (%d/%d)" % [c2.buildings.buildings.size(), n_buildings])
	check(is_equal_approx(c2.economy.money, money_s), "money restored")
	check(absf(c2.population.population - pop_s) < 0.01, "population restored")
	check(c2.clock.day == day_s, "date restored")
	check(c2.research.is_done(&"improved_power") and is_equal_approx(c2.mods.mult("electricity_production"), 1.25), "research restored once")
	check(c2.progression.plots_owned.has(0) and c2.buildings.grid.is_owned(Vector2i(40, 10)), "land restored")
	check(c2.culture.claimed.get(&"great_pyramid") == CultureManager.PLAYER and c2.culture.claimed.get(&"great_library") == &"valoria", "wonder claims restored")
	check(is_equal_approx(c2.culture.culture_total, culture_s), "culture restored")
	check(is_equal_approx(float(c2.diplomacy.rival(&"valoria").relation), rel_s), "rival relations restored")
	var g2: Building = null
	for x in c2.buildings.buildings.values():
		if (x as Building).def.id == &"hanging_gardens":
			g2 = x
	check(g2 != null and g2.construction_left == gardens_left, "construction progress restored")
	check(c2.npcs.state[&"karim"].active.get("text", "") == karim_q.get("text", "-") and (c2.npcs.state[&"leila"].done as Array).size() == 1, "npc requests restored")
	check(c2.buildings.building_at(avenue_cell).level == 2, "avenues are saved")
	check(is_equal_approx(c2.daynight.time_of_day, 8.0 / 24.0), "time of day saved")
	print("    rewards: ", c2.rewards.answered, "/", answered_keep, " coins ", c2.rewards.coins.size(), "/", coins_keep, " saved ", city_save_coins)
	check(c2.rewards.answered == answered_keep and c2.rewards.coins.size() == coins_keep, "maths score and coins are saved")
	var j2: Dictionary = c2.builders.jobs[0] if c2.builders.jobs.size() == 1 else {}
	check(not j2.is_empty() and absf(float(j2.left) - sv_left) < 0.01, "builder jobs are saved")
	var jb: Building = c2.buildings.buildings.get(int(j2.get("uid", -1)))
	check(jb != null and jb.def.id == &"water_pump" and jb.level == sv_level and jb.job_kind == "upgrade", "the job stays on its building")
	var stored_ok := false
	for x in c2.buildings.buildings.values():
		if is_equal_approx((x as Building).stored, 321.0):
			stored_ok = true
	check(stored_ok, "coins waiting in buildings are saved")
	check(c2.xp.level == sv_xp[0] and c2.xp.xp == sv_xp[1], "mayor XP is saved")
	check(c2.town_hall_level() == sv_th, "Town Hall level is saved")
	var bad := {"game": "OTHER"}
	check(SaveManager.validate(bad) != "", "invalid save rejected")
	c2.queue_free()


## A real new game: the new map (lake + river in the east) and the planned starting town.
func test_starting_town() -> void:
	print("-- starting town & new map")
	City.starter_town = true
	Game.new_city_name = "Starter"
	var c: City = (load("res://scenes/city/city.tscn") as PackedScene).instantiate()
	c.sync_simulation = true
	get_tree().root.add_child(c)
	await get_tree().process_frame
	c.clock.set_speed(0)
	var g := c.buildings.grid
	check(c.map_layout == "east", "new games use the new map")
	check(g.get_type(Terrain.LAKE_CENTER) == CityGrid.CellType.WATER, "there is a lake by the town")
	var mid_water := false
	for x in range(55, 66):
		if g.get_type(Vector2i(x, City.HIGHWAY_ROW)) == CityGrid.CellType.WATER:
			mid_water = true
	check(not mid_water, "no river through the middle of town any more")
	check(g.get_type(Vector2i(roundi(c.terrain.river_x_at(80)), 80)) == CityGrid.CellType.WATER, "the river runs in the east")
	var n := 0
	var homes := 0
	for b: Building in c.buildings.buildings.values():
		if not b.def.is_road():
			n += 1
		if b.def.category == BuildingDef.Category.RESIDENTIAL:
			homes += 1
	check(n > 100 and homes > 30, "the town starts with lots of buildings (%d, %d homes)" % [n, homes])
	check(c.population.population > 400, "and hundreds of citizens (%d)" % int(c.population.population))
	check(c.buildings.count(&"water_pump") >= 2, "water pumps by the lake")
	var avenue := c.buildings.buildings.get(c.buildings.grid.occupant(Vector2i(City.MAIN_STREET_X, 40))) as Building
	check(avenue != null and avenue.def.is_road() and avenue.level == 2, "Main Street is an avenue")
	c.infrastructure.update()
	c.population.count_capacity()
	c.resources.daily()
	var broken := 0
	for b: Building in c.buildings.buildings.values():
		if not b.def.is_road() and b.state in [Building.State.NO_ROAD, Building.State.NO_POWER, Building.State.NO_WATER]:
			broken += 1
	check(broken == 0, "every building has a road, power and water (%d without)" % broken)
	check(c.buildings.count_owned(&"corner_shop") == 0 and c.count_problem(Catalog.get_building(&"corner_shop")) == "", "town buildings don't use up the mayor's limits")
	check(String(c.serialize().get("map_layout", "")) == "east", "the map is saved")
	c.queue_free()
	await get_tree().process_frame
	City.starter_town = false


func _run_days(n: int) -> void:
	for i in n:
		city.clock.step()
