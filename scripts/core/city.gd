class_name City
extends Node3D
## Root of the city scene: builds the map, connects the systems and runs the daily simulation
## in a fixed order. Systems never call each other's internals; they read state through this node.

signal notified(text: String, kind: String)
signal game_over(reason: String)

const HIGHWAY_ROW := 48
## The map: 144×144 cells (576 m). The first version was cells 0..95; the map grew 24 cells on
## every side, so it now starts at -24 and old coordinates and saves stay valid.
const MAP_SIZE := Vector2i(144, 144)
const MAP_ORIGIN := Vector2i(-24, -24)
## Small supply from the regional grid so a new town isn't left in the dark on day one.
const REGIONAL_POWER := 20.0
const REGIONAL_WATER := 20.0

## Main-menu backdrop mode: no HUD, no tools, camera slowly orbits a demo town.
@export var showcase := false
## True while the guided tutorial runs (events and envoys wait).
var tutorial_active := false

var city_name := "New Atlas"
var mods := Modifiers.new()

@onready var clock: SimClock = $SimClock
@onready var terrain: Terrain = $Terrain
@onready var buildings: BuildingManager = $Buildings
@onready var construction: ConstructionController = $Construction
@onready var camera_rig: CityCamera = $CameraRig
@onready var infrastructure: InfrastructureManager = $Systems/Infrastructure
@onready var resources: ResourceManager = $Systems/Resources
@onready var population: PopulationManager = $Systems/Population
@onready var environment: EnvironmentManager = $Systems/Environment
@onready var economy: EconomyManager = $Systems/Economy
@onready var zoning: ZoningManager = $Systems/Zoning
@onready var research: ResearchManager = $Systems/Research
@onready var events: EventManager = $Systems/Events
@onready var progression: Progression = $Systems/Progression
@onready var culture: CultureManager = $Systems/Culture
@onready var diplomacy: DiplomacyManager = $Systems/Diplomacy
@onready var npcs: NpcManager = $Systems/Npcs
## Commuting simulation (congestion); `traffic` is the visual cars.
@onready var commute: TrafficManager = $Systems/Commute
## Coin bubbles, brain teasers and the maths score.
@onready var rewards: RewardsManager = $Systems/Rewards
@onready var builders: BuilderManager = $Systems/Builders
@onready var xp: MayorXP = $Systems/Xp
@onready var hud: CanvasLayer = $HUD
@onready var traffic: Traffic = $Traffic
@onready var pedestrians: Pedestrians = $Pedestrians
@onready var daynight: DayNight = $DayNight

var _is_over := false


func _ready() -> void:
	var save: Dictionary = Game.take_pending_load()
	var grid := CityGrid.new(MAP_SIZE, MAP_ORIGIN)
	grid.districts.append(Progression.START_DISTRICT)
	buildings.grid = grid
	for sys: Node in [infrastructure, resources, population, environment, economy, zoning, research, events, progression, culture, diplomacy, npcs, commute, rewards, builders, xp]:
		sys.call("setup", self)
	if not save.is_empty():
		progression.deserialize(save.get("progression", {}))
	terrain.generate(grid, 7)
	terrain.build_highway_outside(HIGHWAY_ROW)
	camera_rig.bounds = grid.world_bounds().grow(-20)
	_connect_signals()
	Game.apply_graphics($WorldEnvironment.environment, $Sun, get_viewport())
	if save.is_empty():
		city_name = Game.new_city_name
		_new_city()
	else:
		_apply_save(save)
	construction.setup(self)
	traffic.setup(self)
	pedestrians.setup(self)
	daynight.setup(self)
	_refresh_all()
	terrain.update_rival_skylines(diplomacy.rivals)
	if showcase:
		_setup_showcase()
	else:
		hud.call("setup", self)
		if "bench" in OS.get_cmdline_user_args():
			add_child(load("res://scripts/core/benchmark.gd").new())


var _commute_pending := false
## Frame of the last daily simulation step (the benchmark uses it to explain slow frames).
var last_day_frame := -1
## Set by tools that step many days in one go (CityBot): run every daily step immediately.
var sync_simulation := false


func _connect_signals() -> void:
	clock.day_passed.connect(_on_day)
	clock.month_passed.connect(func(_d: int) -> void:
		economy.close_month()
		diplomacy.monthly()
		terrain.update_rival_skylines(diplomacy.rivals))
	culture.wonder_completed.connect(func(def: BuildingDef, owner: StringName) -> void:
		if owner == CultureManager.PLAYER:
			notify("WONDER COMPLETE: the %s stands in %s!" % [def.display_name, city_name], "good")
			Sound.play("success"))
	culture.wonder_lost.connect(func(def: BuildingDef, rival: String) -> void:
		notify("%s finished the %s first. Our site was abandoned (half the cost refunded)." % [rival, def.display_name], "error"))
	npcs.request_offered.connect(func(id: StringName) -> void:
		var c := NpcManager.character(id)
		notify("%s (%s) wants a word with you. Look for the ! above their cap." % [c.name, c.role], "info"))
	diplomacy.war_report.connect(func(text: String, good: bool) -> void: notify(text, "good" if good else "warning"))
	buildings.building_added.connect(func(b: Building) -> void:
		terrain.clear_nature(b.cells())
		zoning.zones_changed.emit())
	buildings.building_removed.connect(func(_b: Building) -> void: zoning.zones_changed.emit())
	buildings.building_moved.connect(func(b: Building) -> void:
		terrain.clear_nature(b.cells())
		_refresh_all())
	zoning.zones_changed.connect(_refresh_zone_overlay)
	progression.district_bought.connect(func(i: int) -> void:
		terrain.districts_changed()
		notify("Bought new land: %s" % Progression.PLOTS[i].name, "good"))
	progression.goal_completed.connect(func(g: Dictionary) -> void:
		notify("Goal complete: %s  (+%s)" % [g.title, fmt_money(g.reward)], "good"))
	research.research_finished.connect(func(t: TechDef) -> void:
		notify("Research complete: %s" % t.display_name, "good"))
	economy.bankrupt.connect(func() -> void: _end_game("The city went bankrupt."))


func _new_city() -> void:
	mods.add_permanent("electricity_import", REGIONAL_POWER)
	mods.add_permanent("water_import", REGIONAL_WATER)
	var road := Catalog.get_building(&"road")
	for x in range(MAP_ORIGIN.x, 46):
		buildings.place(road, Vector2i(x, HIGHWAY_ROW), 0, false, true)
	for y in range(38, 60):
		if y != HIGHWAY_ROW:
			buildings.place(road, Vector2i(45, y), 0, false)
	buildings.place(Catalog.get_building(&"town_hall"), Vector2i(41, 46), 0, false)
	# A small hamlet along the highway. (Zoning is no longer part of the game: players place
	# homes and shops themselves, like buildings in a village builder.)
	var house := Catalog.get_building(&"house_small")
	for x in [32, 34, 36]:
		var a := buildings.place(house, Vector2i(x, HIGHWAY_ROW - 1), 0, false)
		var b := buildings.place(house, Vector2i(x + 1, HIGHWAY_ROW + 1), 2, false)
		for h in [a, b]:
			if h:
				h.private = true
	infrastructure.update()
	population.count_capacity()
	population.population = 18.0
	population.peak_population = 18.0
	camera_rig.set_view(35.0, 50.0, 85.0)
	camera_rig.focus(buildings.grid.cell_to_world(Vector2i(40, HIGHWAY_ROW)), -1, true)


## Runs the systems in dependency order. One call = one game day.
func _on_day(_day: int) -> void:
	last_day_frame = Engine.get_process_frames()
	if _is_over:
		return
	for src in mods.expire(clock.day):
		notify("Effect ended: %s" % src, "info")
	# The day's work is spread over three frames so a single frame never carries all of it
	# (it showed up as a hitch). Tools that step many days at once run it all immediately.
	infrastructure.update()
	population.count_capacity()
	resources.daily()
	if sync_simulation:
		environment.daily()
		if clock.day % 2 == 0 or commute.commuters == 0:
			commute.daily()
	population.daily()
	economy.daily()
	if not sync_simulation:
		await get_tree().process_frame
		if not is_inside_tree() or _is_over:
			return
		environment.daily()
		# Commuting is the most expensive step and changes slowly: every other day.
		if clock.day % 2 == 0 or commute.commuters == 0:
			commute.daily()
		await get_tree().process_frame
		if not is_inside_tree() or _is_over:
			return
	culture.daily()
	npcs.daily()
	if not showcase:
		rewards.daily()
	zoning.daily()
	research.daily()
	progression.daily()
	events.daily()
	_warnings()


var _warned: Dictionary = {}


func _warnings() -> void:
	var r := resources
	_warn("power", float(r.stats[&"electricity"].shortage) > 0.05, "Electricity shortage! Build power plants.")
	_warn("water", float(r.stats[&"water"].shortage) > 0.05, "Water shortage! Build water pumps by the river.")
	_warn("food", r.food_unmet > 0.05, "Food is running out. Build farms or allow imports.")
	_warn("money", economy.money < 0, "The city is in debt! Raise taxes, cut costs or take a loan.")
	_warn("waste", environment.waste_unhandled > 0.3, "Waste is piling up. Build a landfill.")
	_warn("roads", infrastructure.disconnected_buildings > 0, "%d building(s) have no road connection." % infrastructure.disconnected_buildings)


func _warn(key: String, condition: bool, text: String) -> void:
	var last: int = _warned.get(key, -999)
	if condition and clock.day - last > 30:
		_warned[key] = clock.day
		notify(text, "warning")
	elif not condition and last > 0:
		_warned[key] = -999


func notify(text: String, kind: String = "info") -> void:
	notified.emit(text, kind)


## Is this building type available to build (research done and city big enough)?
func is_available(def: BuildingDef) -> bool:
	return research.is_done(def.requires_tech) and town_hall_level() >= TownHallRules.required(def)


## Why `def` is locked ("" = available).
func lock_reason(def: BuildingDef) -> String:
	var need := TownHallRules.required(def)
	if town_hall_level() < need:
		return "Needs Town Hall %d" % need
	if not research.is_done(def.requires_tech):
		var t: TechDef = Catalog.techs.get(def.requires_tech)
		return "Research: %s" % (t.display_name if t else String(def.requires_tech))
	return ""


var _th_uid := -1


## The Town Hall's level (1 if there is none, e.g. while loading).
func town_hall_level() -> int:
	var b: Building = buildings.buildings.get(_th_uid)
	if b == null or not is_instance_valid(b) or b.def.id != &"town_hall":
		b = null
		for x: Building in buildings.buildings.values():
			if x.def.id == &"town_hall":
				b = x
				_th_uid = x.uid
				break
	return b.level if b else 1


## "" or why another `def` can't be built (count limit of the Town Hall level).
func count_problem(def: BuildingDef) -> String:
	var limit := TownHallRules.max_count(def, town_hall_level())
	if limit >= 0 and buildings.count(def.id) >= limit:
		return "Limit reached (%d/%d). Upgrade the Town Hall for more." % [buildings.count(def.id), limit]
	return ""


## Total price of a building (money + missing construction materials bought from the region).
func build_price(def: BuildingDef) -> float:
	var mat := def.material_cost * mods.mult("material_use")
	return def.build_cost + resources.materials_import_cost(mat)


## Pays for a building. Returns "" or the reason it can't be paid.
func pay_for(def: BuildingDef) -> String:
	var price := build_price(def)
	if not economy.can_afford(price):
		return "Not enough money (%s)" % fmt_money(price)
	var mat := def.material_cost * mods.mult("material_use")
	var import_cost := resources.use_materials(mat)
	economy.spend(def.build_cost, "construction")
	economy.spend(import_cost, "imports", true)
	return ""


## Places a building for free near the town hall (event rewards).
func place_free_building(id: StringName) -> void:
	var def := Catalog.get_building(id)
	if def == null or not is_available(def):
		return
	var center := buildings.grid.world_to_cell(Vector3.ZERO)
	for b: Building in buildings.buildings.values():
		if b.def.id == &"town_hall":
			center = b.origin
	for r in range(2, 30):
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				var o := center + Vector2i(dx, dy)
				if buildings.check_placement(def, o, 0) == "":
					buildings.place(def, o, 0)
					notify("A free %s was built." % def.display_name, "good")
					return


func _refresh_zone_overlay() -> void:
	terrain.set_zones(zoning.zones, buildings.grid)


## Brings every system's numbers up to date without advancing time (no money changes).
func _refresh_all() -> void:
	var money := economy.money
	var inc := economy.month_income.duplicate()
	var exp := economy.month_expense.duplicate()
	var stocks := resources.serialize()
	infrastructure.update()
	population.count_capacity()
	resources.daily()
	resources.deserialize(stocks)
	environment.daily()
	commute.mark_dirty()
	commute.daily()
	economy.money = money
	economy.month_income = inc
	economy.month_expense = exp
	_refresh_zone_overlay()


func _end_game(reason: String) -> void:
	if _is_over:
		return
	_is_over = true
	clock.set_speed(0)
	game_over.emit(reason)


static func fmt_money(v: float) -> String:
	var neg := v < 0
	var s := str(absi(roundi(v)))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + "$" + s + out


# ---------------------------------------------------------------- showcase (main menu)
func _setup_showcase() -> void:
	events.enabled = false
	construction.set_process_unhandled_input(false)
	construction.enabled = false
	camera_rig.input_enabled = false
	hud.visible = false
	var road := Catalog.get_building(&"road")
	for x in range(46, 56):
		buildings.place(road, Vector2i(x, HIGHWAY_ROW), 0, false)
	for y in range(40, 58):
		buildings.place(road, Vector2i(52, y), 0, false)
	for x in range(46, 52):
		buildings.place(road, Vector2i(x, 40), 0, false)
		buildings.place(road, Vector2i(x, 56), 0, false)
	var demo := [[&"office_tower", Vector2i(46, 46), 0], [&"residential_tower", Vector2i(48, 46), 0], [&"apartment_block", Vector2i(50, 46), 0],
		[&"market_hall", Vector2i(46, 49), 2], [&"apartment_block", Vector2i(48, 49), 2], [&"clinic", Vector2i(50, 49), 2],
		[&"office_tower", Vector2i(46, 41), 2], [&"apartment_block", Vector2i(48, 41), 2], [&"school", Vector2i(46, 53), 0],
		[&"factory", Vector2i(53, 52), 1], [&"plaza", Vector2i(48, 43), 0], [&"central_park", Vector2i(38, 50), 0],
		[&"wind_turbine", Vector2i(30, 44), 0], [&"wind_turbine", Vector2i(32, 43), 0], [&"wind_turbine", Vector2i(34, 44), 0],
		[&"townhouse", Vector2i(38, 46), 0], [&"water_tower", Vector2i(50, 53), 0], [&"apartment_block", Vector2i(50, 43), 0]]
	# A street of family houses, two wonders and a few more blocks for the title screen.
	for y in range(41, 57):
		buildings.place(road, Vector2i(45, y), 0, false)
	for y in range(41, 57):
		if y != 48:
			demo.append([&"house_small", Vector2i(44, y), 1])
	demo.append_array([[&"iron_tower", Vector2i(41, 42), 0], [&"colosseum", Vector2i(54, 42), 0],
		[&"townhouse", Vector2i(46, 57), 0], [&"townhouse", Vector2i(48, 57), 0], [&"market_hall", Vector2i(53, 45), 0]])
	for e: Array in demo:
		if buildings.check_placement(Catalog.get_building(e[0]), e[1], e[2]) == "":
			buildings.place(Catalog.get_building(e[0]), e[1], e[2], false, true)
	for b: Building in buildings.buildings.values():
		b.state = Building.State.OPERATING
		b.refresh_status_icon()
	camera_rig.set_view(25.0, 28.0, 92.0)
	camera_rig.focus(buildings.grid.cell_to_world(Vector2i(46, 49)), -1, true)
	clock.set_speed(0)


func _process(delta: float) -> void:
	if showcase:
		camera_rig._yaw_goal += delta * 0.05


# ---------------------------------------------------------------- save / load
func serialize() -> Dictionary:
	var blist := []
	for b: Building in buildings.buildings.values():
		blist.append(b.serialize())
	return {
		"name": city_name, "date_text": clock.date_text(),
		"clock": {"day": clock.day, "speed": clock.speed},
		"buildings": blist, "zones": zoning.serialize(), "mods": mods.serialize(),
		"economy": economy.serialize(), "resources": resources.serialize(), "population": population.serialize(),
		"research": research.serialize(), "events": events.serialize(), "progression": progression.serialize(),
		"culture": culture.serialize(), "diplomacy": diplomacy.serialize(), "npcs": npcs.serialize(),
		"time_of_day": daynight.time_of_day, "rewards": rewards.serialize(),
		"map_origin": [MAP_ORIGIN.x, MAP_ORIGIN.y],
		"builders": builders.serialize(), "xp": xp.serialize(),
		"camera": {"x": camera_rig.target.x, "z": camera_rig.target.z},
	}


func _apply_save(d: Dictionary) -> void:
	city_name = String(d.get("name", city_name))
	mods.deserialize(d.get("mods", {}))
	terrain.districts_changed()
	var skipped := 0
	var uid_map := {}   # uid in the save -> uid now (they are renumbered on load)
	var list: Array = d.get("buildings", [])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("uid", 0)) < int(b.get("uid", 0)))
	for e: Dictionary in list:
		var def := Catalog.get_building(StringName(e.get("id", "")))
		var o: Array = e.get("origin", [])
		if def == null or o.size() != 2:
			skipped += 1
			continue
		var origin := Vector2i(int(o[0]), int(o[1]))
		var rot := int(e.get("rot", 0))
		var area := def.size_rotated(rot)
		var free := true
		for c in CityGrid.area_cells(origin, area):
			if not buildings.grid.in_map(c) or buildings.grid.occupant(c) != 0:
				free = false
		if not free:
			skipped += 1
			continue
		var b := buildings.place(def, origin, rot, false, true)
		uid_map[int(e.get("uid", -1))] = b.uid
		b.level = clampi(int(e.get("level", 1)), 1, TownHallRules.MAX_LEVEL)
		b.stored = float(e.get("stored", 0.0))
		if b.level >= 2:
			b._rebuild_model()
		b.private = bool(e.get("private", false))
		var cl := clampi(int(e.get("construction_left", 0)), 0, def.build_days)
		if cl > 0:
			b.construction_left = cl
			b._rebuild_model()
	zoning.deserialize(d.get("zones", []))
	economy.deserialize(d.economy)
	resources.deserialize(d.resources)
	infrastructure.update()
	population.count_capacity()
	population.deserialize(d.population)
	research.deserialize(d.get("research", {}))
	culture.deserialize(d.get("culture", {}))
	diplomacy.deserialize(d.get("diplomacy", []))
	npcs.deserialize(d.get("npcs", {}))
	daynight.time_of_day = clampf(float(d.get("time_of_day", 0.32)), 0.0, 1.0)
	rewards.deserialize(d.get("rewards", {}), uid_map)
	builders.deserialize(d.get("builders", []), uid_map)
	xp.deserialize(d.get("xp", {}))
	if not d.has("map_origin"):
		# Save from before the map was enlarged: stretch the highway to the new map edge.
		var road := Catalog.get_building(&"road")
		for x in range(MAP_ORIGIN.x, 0):
			buildings.place(road, Vector2i(x, HIGHWAY_ROW), 0, false, true)
	events.deserialize(d.get("events", {}))
	clock.day = int(d.clock.get("day", 0))
	clock._last_month = int(clock.date_dict().month)
	clock.set_speed(clampi(int(d.clock.get("speed", 1)), 0, 3))
	var cam: Dictionary = d.get("camera", {})
	camera_rig.set_view(35.0, 50.0, 85.0)
	camera_rig.focus(Vector3(float(cam.get("x", 0.0)), 0, float(cam.get("z", 0.0))), -1, true)
	if skipped > 0:
		call_deferred("notify", "%d building(s) in the save could not be restored." % skipped, "warning")
