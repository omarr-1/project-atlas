class_name CityBot
extends RefCounted
## Scripted "player" used by balance tests and screenshots: builds a sensible small city
## (streets, zones, power, water, food, services) and runs the simulation, reporting monthly.

var city: City
var log_lines: PackedStringArray = []


func _init(c: City) -> void:
	city = c


func place(id: StringName, origin: Vector2i, rot: int = 0) -> Building:
	var d := Catalog.get_building(id)
	if city.construction.placement_problem(d, origin, rot) != "":
		return null
	if city.pay_for(d) != "":
		return null
	return city.buildings.place(d, origin, rot, false)


func road_line(a: Vector2i, b: Vector2i) -> void:
	var r := Catalog.get_building(&"road")
	for c in ConstructionController.road_path(a, b):
		if not city.buildings.is_road_at(c) and city.buildings.check_placement(r, c, 0) == "":
			city.pay_for(r)
			city.buildings.place(r, c, 0, false)


func zone(a: Vector2i, b: Vector2i, z: ZoningManager.Zone) -> void:
	var cells := ConstructionController.rect_cells(a, b)
	city.economy.spend(cells.size() * ZoningManager.COST_PER_CELL, "construction")
	city.zoning.paint(cells, z)


func setup_city() -> void:
	# Clash progression: the bot plays a mid-game city (Town Hall 5, builders not needed).
	for x in city.buildings.buildings.values():
		if (x as Building).def.id == &"town_hall":
			(x as Building).level = 5
	var row := City.HIGHWAY_ROW
	# streets
	road_line(Vector2i(46, row), Vector2i(55, row))
	for x in [33, 39, 51]:
		road_line(Vector2i(x, 36), Vector2i(x, 60))
	road_line(Vector2i(29, 40), Vector2i(55, 40))
	road_line(Vector2i(29, 56), Vector2i(55, 56))
	# zones
	zone(Vector2i(34, 41), Vector2i(38, 47), ZoningManager.Zone.RESIDENTIAL)
	zone(Vector2i(34, 49), Vector2i(38, 55), ZoningManager.Zone.RESIDENTIAL)
	zone(Vector2i(46, 41), Vector2i(50, 44), ZoningManager.Zone.COMMERCIAL)
	zone(Vector2i(29, 57), Vector2i(38, 59), ZoningManager.Zone.INDUSTRIAL)
	# utilities
	place(&"coal_plant", Vector2i(52, 57))
	# water pump on the riverbank next to the east-west street
	var pump := Catalog.get_building(&"water_pump")
	var done := false
	for x in range(50, 62):
		for y in [City.HIGHWAY_ROW - 1, City.HIGHWAY_ROW + 1]:
			if not done and city.buildings.check_placement(pump, Vector2i(x, y), 0) == "":
				road_line(Vector2i(46, City.HIGHWAY_ROW), Vector2i(x, City.HIGHWAY_ROW))
				done = place(&"water_pump", Vector2i(x, y)) != null
	place(&"farm", Vector2i(40, 57))
	place(&"clinic", Vector2i(46, 49))
	place(&"pocket_park", Vector2i(40, 41))
	place(&"pocket_park", Vector2i(40, 54))


func run(days: int) -> void:
	city.sync_simulation = true
	setup_city()
	var extra_done := false
	for d in days:
		city.clock.step()
		if city.population.population > 150 and not extra_done:
			extra_done = true
			place(&"school", Vector2i(46, 52))
			place(&"landfill", Vector2i(29, 33))
			place(&"police_station", Vector2i(40, 37))
			zone(Vector2i(46, 57), Vector2i(50, 59), ZoningManager.Zone.INDUSTRIAL)
			zone(Vector2i(29, 41), Vector2i(32, 55), ZoningManager.Zone.RESIDENTIAL)
		if d % 30 == 0:
			var p := city.population
			var line := "day %3d  pop %5.0f/%4d  sat %4.1f  money %8.0f  unemp %3.0f%%  power %4.0f/%4.0f  water %4.0f/%4.0f  food %4.0f  R%3.0f C%3.0f I%3.0f  bld %d" % [
				d, p.population, p.housing, p.satisfaction, city.economy.money, p.unemployment * 100,
				city.resources.stats[&"electricity"].demand, city.resources.stats[&"electricity"].production,
				city.resources.stats[&"water"].demand, city.resources.stats[&"water"].production,
				city.resources.stats[&"food"].stock, p.demand.residential, p.demand.commercial, p.demand.industrial,
				city.buildings.buildings.size()]
			print(line)
			log_lines.append(line)
	city.sync_simulation = false
