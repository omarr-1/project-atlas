class_name ResourceManager
extends Node
## Daily production, distribution and consumption of every resource.
##
## - Electricity & water can't be stored (water towers hold a small reserve): supply is shared out
##   by priority (utilities > services > homes > shops > industry); buildings left without supply stop.
## - Food, materials and goods are stored (base capacity + warehouses). Surplus above capacity is
##   exported for money; missing food can be imported automatically.
## - Factories need materials: their goods output scales with the materials they actually received.

signal updated

const BASE_STORAGE := 150.0
## Money per tonne when exporting surplus / importing shortfall.
const EXPORT_PRICE := {"food": 1.5, "materials": 3.0, "goods": 6.0}
const IMPORT_PRICE := {"food": 3.5, "materials": 7.0, "goods": 12.0}
const PRIORITY := {
	BuildingDef.Category.UTILITIES: 0, BuildingDef.Category.SERVICES: 1, BuildingDef.Category.RESIDENTIAL: 2,
	BuildingDef.Category.COMMERCIAL: 3, BuildingDef.Category.PARKS: 4, BuildingDef.Category.INDUSTRIAL: 5,
	BuildingDef.Category.ROADS: 6, BuildingDef.Category.TECH: 3, BuildingDef.Category.WONDERS: 4,
}

var city: City
## Per resource id: {production, demand, served, stock, capacity, exported, imported, shortage(0..1)}
var stats: Dictionary = {}
## uid -> fraction of storable inputs received (factories)
var input_ratio: Dictionary = {}
## Days in a row with a shortage, per resource (events use this).
var shortage_days: Dictionary = {}
## Fraction of residents (by housing) without power / water today, and unmet food share.
var homes_without_power := 0.0
var homes_without_water := 0.0
var food_unmet := 0.0
var goods_ratio := 1.0
var water_reserve := 0.0


func setup(p_city: City) -> void:
	city = p_city
	for id in Catalog.resource_ids():
		stats[id] = _blank()
		shortage_days[id] = 0
	for id in ["food", "materials", "goods"]:
		if stats.has(id):
			stats[id].stock = 60.0


func _blank() -> Dictionary:
	return {"production": 0.0, "demand": 0.0, "served": 0.0, "stock": 0.0, "capacity": 0.0,
		"exported": 0.0, "imported": 0.0, "shortage": 0.0}


func storable(id: StringName) -> bool:
	var r: ResourceDef = Catalog.resources.get(id)
	return r != null and r.storable


## Output multiplier for a building (workers, research, events, inputs).
func output_factor(b: Building) -> float:
	var f := b.power()
	if b.def.jobs > 0:
		var st := city.population.productivity_of(b)
		# Utilities are largely automated: half output even with nobody on shift.
		f *= (0.5 + 0.5 * st) if b.def.category == BuildingDef.Category.UTILITIES else st
	if b.def.category == BuildingDef.Category.INDUSTRIAL:
		f *= city.mods.mult("industrial_output")
	return f * float(input_ratio.get(b.uid, 1.0))


func _consumption(b: Building, id: String) -> float:
	var amount: float = float(b.def.consumes.get(id, 0.0)) * b.power()
	amount *= city.mods.mult(id + "_consumption")
	if id == "electricity" and b.def.category == BuildingDef.Category.INDUSTRIAL:
		amount *= city.mods.mult("industrial_power")
	if b.def.category == BuildingDef.Category.RESIDENTIAL:
		amount *= city.population.occupancy
	return amount


## One simulated day.
func daily() -> void:
	# Roads are most of the buildings and need nothing: handle them first, sort only the rest.
	var all: Array = []
	for b: Building in city.buildings.buildings.values():
		if b.def.is_road():
			b.state = Building.State.OPERATING
		else:
			all.append(b)
	all.sort_custom(func(a: Building, c: Building) -> bool:
		var pa: int = PRIORITY.get(a.def.category, 9)
		var pc: int = PRIORITY.get(c.def.category, 9)
		return pa < pc if pa != pc else a.uid < c.uid)
	for id: StringName in stats:
		var s: Dictionary = stats[id]
		s.production = 0.0
		s.demand = 0.0
		s.served = 0.0
		s.exported = 0.0
		s.imported = 0.0
		s.capacity = BASE_STORAGE if storable(id) else 0.0
	var water_storage_cap := 0.0
	# 1. Which buildings can work at all (roads / utilities reach them).
	var active: Array[Building] = []
	for b: Building in all:
		if b.def.is_road():
			b.state = Building.State.OPERATING
			continue
		if b.under_construction():
			b.state = Building.State.CONSTRUCTION
			continue
		if not city.infrastructure.has_access(b):
			b.state = Building.State.NO_ROAD
			continue
		b.state = Building.State.OPERATING
		if b.def.jobs > 0 and b.def.category != BuildingDef.Category.UTILITIES and city.population.staffing_of(b) < 0.25:
			b.state = Building.State.NO_WORKERS
		active.append(b)
		for id: String in b.def.storage:
			if stats.has(StringName(id)):
				if storable(StringName(id)):
					stats[StringName(id)].capacity += float(b.def.storage[id])
				elif id == "water":
					water_storage_cap += float(b.def.storage[id])
	# 2. Production of everything that needs no stored inputs.
	for b in active:
		if b.state != Building.State.OPERATING or _has_storable_inputs(b):
			continue
		_produce(b)
	stats[&"electricity"].production += city.mods.add("electricity_import")
	stats[&"water"].production += city.mods.add("water_import")
	# 3. Electricity and water: share out by priority.
	var res_housing := 0.0
	var res_no_power := 0.0
	var res_no_water := 0.0
	for id: StringName in [&"electricity", &"water"]:
		var s: Dictionary = stats[id]
		var supply: float = s.production
		if id == &"water":
			supply += water_reserve
		for b in active:
			var need := _consumption(b, id)
			if need <= 0.0:
				continue
			s.demand += need
			if supply >= need or b.def.category == BuildingDef.Category.UTILITIES:
				supply -= minf(need, supply)
				s.served += need
			elif b.state == Building.State.OPERATING or b.state == Building.State.NO_WORKERS:
				b.state = Building.State.NO_POWER if id == &"electricity" else Building.State.NO_WATER
		if id == &"water":
			water_reserve = clampf(supply, 0.0, water_storage_cap)
			s.stock = water_reserve
			s.capacity = water_storage_cap
		s.shortage = clampf(1.0 - s.served / s.demand, 0.0, 1.0) if s.demand > 0.0 else 0.0
	for b in active:
		if b.def.category == BuildingDef.Category.RESIDENTIAL:
			res_housing += b.def.housing * b.power()
			if b.state == Building.State.NO_POWER:
				res_no_power += b.def.housing * b.power()
			elif b.state == Building.State.NO_WATER:
				res_no_water += b.def.housing * b.power()
	homes_without_power = res_no_power / maxf(res_housing, 1.0)
	homes_without_water = res_no_water / maxf(res_housing, 1.0)
	# 4. Stored resources: inputs first (materials), then factories make goods, then goods & food.
	input_ratio.clear()
	_received.clear()
	_allocate_storable(&"materials", active)
	for b in active:
		if b.state == Building.State.OPERATING and _has_storable_inputs(b):
			input_ratio[b.uid] = _received_ratio(b)
			_produce(b)
	_allocate_storable(&"goods", active)
	_allocate_storable(&"food", active)
	var gs: Dictionary = stats[&"goods"]
	goods_ratio = 1.0 - float(gs.shortage)
	food_unmet = float(stats[&"food"].shortage)
	# 5. Overflow is exported (sold).
	for id: StringName in [&"food", &"materials", &"goods"]:
		var s: Dictionary = stats[id]
		if s.stock > s.capacity:
			var extra: float = s.stock - s.capacity
			s.stock = s.capacity
			s.exported = extra
			city.economy.earn(extra * float(EXPORT_PRICE.get(String(id), 1.0)) * city.mods.mult("export_price"), "exports")
	for id: StringName in stats:
		shortage_days[id] = int(shortage_days.get(id, 0)) + 1 if float(stats[id].shortage) > 0.05 else 0
	for b: Building in all:
		b.refresh_status_icon()
	updated.emit()


var _received: Dictionary = {}   # uid -> {res: fraction}


func _allocate_storable(id: StringName, active: Array[Building]) -> void:
	var s: Dictionary = stats[id]
	for b in active:
		var need := _consumption(b, String(id))
		if need <= 0.0 or b.state != Building.State.OPERATING:
			continue
		s.demand += need
		var give := minf(need, s.stock)
		if give < need and id == &"food" and city.economy.auto_import:
			var missing := need - give
			if city.economy.spend(missing * float(IMPORT_PRICE["food"]), "imports"):
				s.imported += missing
				give = need
				s.stock += missing
		s.stock -= give
		s.served += give
		if not _received.has(b.uid):
			_received[b.uid] = {}
		_received[b.uid][id] = give / need
	s.shortage = clampf(1.0 - s.served / s.demand, 0.0, 1.0) if s.demand > 0.0 else 0.0


func _has_storable_inputs(b: Building) -> bool:
	for id: String in b.def.consumes:
		if storable(StringName(id)) and b.def.category != BuildingDef.Category.RESIDENTIAL and b.def.category != BuildingDef.Category.COMMERCIAL:
			return true
	return false


func _received_ratio(b: Building) -> float:
	var r := 1.0
	var got: Dictionary = _received.get(b.uid, {})
	for id: String in b.def.consumes:
		if storable(StringName(id)):
			r = minf(r, float(got.get(StringName(id), 0.0)))
	return r


func _produce(b: Building) -> void:
	var f := output_factor(b)
	for id: String in b.def.produces:
		var sid := StringName(id)
		if not stats.has(sid):
			continue
		var amount: float = float(b.def.produces[id]) * f * city.mods.mult(id + "_production")
		stats[sid].production += amount
		if storable(sid):
			stats[sid].stock += amount


## Buys missing construction materials. Returns the money cost (0 if stock was enough).
func use_materials(tonnes: float) -> float:
	var s: Dictionary = stats[&"materials"]
	var from_stock := minf(tonnes, s.stock)
	s.stock -= from_stock
	return (tonnes - from_stock) * float(IMPORT_PRICE["materials"])


func materials_import_cost(tonnes: float) -> float:
	return maxf(tonnes - float(stats[&"materials"].stock), 0.0) * float(IMPORT_PRICE["materials"])


func balance(id: StringName) -> float:
	var s: Dictionary = stats.get(id, {})
	return float(s.get("production", 0.0)) - float(s.get("demand", 0.0))


func serialize() -> Dictionary:
	var stocks := {}
	for id: StringName in stats:
		stocks[String(id)] = float(stats[id].stock)
	return {"stocks": stocks, "water_reserve": water_reserve}


func deserialize(d: Dictionary) -> void:
	var stocks: Dictionary = d.get("stocks", {})
	for id: String in stocks:
		if stats.has(StringName(id)):
			stats[StringName(id)].stock = maxf(float(stocks[id]), 0.0)
	water_reserve = maxf(float(d.get("water_reserve", 0.0)), 0.0)
