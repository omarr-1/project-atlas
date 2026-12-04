class_name PopulationManager
extends Node
## Aggregate population model (no individual citizens).
## Housing, jobs, unemployment, citizen satisfaction (with an itemised breakdown) and
## Residential / Commercial / Industrial demand that drives zoned growth.

signal updated

const WORKFORCE_SHARE := 0.55
const IDEAL_TAX := 0.09

var city: City
var population := 0.0
var peak_population := 0.0
var housing := 0
var occupancy := 1.0          # population / housing (residential consumption scales with it)
var workforce := 0.0
var jobs := 0
var jobs_by_category: Dictionary = {}
var employed := 0.0
var unemployment := 0.0
var staffing := 1.0           # share of all jobs that are filled
var staff: Dictionary = {}    # uid -> share of that building's jobs filled
const WORK_PRIORITY := {BuildingDef.Category.UTILITIES: 0, BuildingDef.Category.SERVICES: 1, BuildingDef.Category.INDUSTRIAL: 2,
	BuildingDef.Category.COMMERCIAL: 3, BuildingDef.Category.TECH: 3, BuildingDef.Category.PARKS: 4}
var satisfaction := 60.0
var satisfaction_target := 60.0
var breakdown: Dictionary = {}   # reason -> points
var demand := {"residential": 50.0, "commercial": 30.0, "industrial": 30.0}
var growth_today := 0.0
## Service coverage: share of residents covered by each service (0..1).
var coverage := {"health": 0.0, "education": 0.0, "safety": 0.0, "fire": 0.0}
var _coverage_timer := 0


func setup(p_city: City) -> void:
	city = p_city


## Recount housing and jobs (call before resources each day).
func count_capacity() -> void:
	housing = 0
	jobs = 0
	jobs_by_category = {}
	var job_mult := city.mods.mult("jobs")
	for b: Building in city.buildings.buildings.values():
		if not city.infrastructure.has_access(b) or b.under_construction():
			continue
		housing += b.def.housing * b.power()
		var j := int(b.def.jobs * b.power() * job_mult)
		jobs += j
		var cat := String(BuildingDef.CATEGORY_NAMES[b.def.category])
		jobs_by_category[cat] = int(jobs_by_category.get(cat, 0)) + j
	population = minf(population, float(housing))
	occupancy = population / housing if housing > 0 else 0.0
	workforce = population * WORKFORCE_SHARE
	employed = minf(workforce, float(jobs))
	unemployment = (workforce - employed) / workforce if workforce > 1.0 else 0.0
	staffing = clampf(employed / jobs, 0.0, 1.0) if jobs > 0 else 1.0
	_assign_workers(job_mult)


## Workers fill jobs by priority: utilities, then services, then the rest.
func _assign_workers(job_mult: float) -> void:
	staff.clear()
	var list: Array = city.buildings.buildings.values().filter(func(b: Building) -> bool:
		return b.def.jobs > 0 and city.infrastructure.has_access(b))
	list.sort_custom(func(a: Building, b: Building) -> bool:
		var pa: int = WORK_PRIORITY.get(a.def.category, 5)
		var pb: int = WORK_PRIORITY.get(b.def.category, 5)
		return pa < pb if pa != pb else a.uid < b.uid)
	var left := workforce
	for b: Building in list:
		var need := b.def.jobs * b.power() * job_mult
		var got := minf(need, left)
		left -= got
		staff[b.uid] = got / need if need > 0 else 1.0


## Share of a building's jobs that are filled (1.0 if it has no jobs).
## Staffing × commute delays: what a workplace actually gets done.
func productivity_of(b: Building) -> float:
	return staffing_of(b) * city.commute.access_factor(b)


func staffing_of(b: Building) -> float:
	if b.def.jobs <= 0:
		return 1.0
	return float(staff.get(b.uid, 0.0))


## Satisfaction, growth and demand (call after resources and environment).
func daily() -> void:
	_coverage_timer -= 1
	if _coverage_timer <= 0:
		_coverage_timer = 5
		_compute_coverage()
	_compute_satisfaction()
	satisfaction = lerpf(satisfaction, satisfaction_target, 0.08)
	# Growth: people move in when there is room and the city is attractive; leave when unhappy.
	var attract := clampf((satisfaction - 30.0) / 40.0, 0.0, 1.2)
	if unemployment > 0.12:
		attract *= clampf(1.0 - (unemployment - 0.12) * 3.0, 0.2, 1.0)
	var free := float(housing) - population
	growth_today = 0.0
	if free > 0.0 and attract > 0.0:
		growth_today = minf(free, maxf(free * 0.03, 0.6) * attract * city.mods.mult("growth"))
	if satisfaction < 35.0:
		growth_today -= population * (35.0 - satisfaction) * 0.0006
	population = clampf(population + growth_today, 0.0, float(housing))
	peak_population = maxf(peak_population, population)
	_compute_demand()
	updated.emit()


func _compute_coverage() -> void:
	var total := 0.0
	var covered := {"health": 0.0, "education": 0.0, "safety": 0.0, "fire": 0.0}
	var services: Array[Building] = []
	for b: Building in city.buildings.buildings.values():
		if b.def.service in [&"health", &"education", &"safety", &"fire"] and b.state == Building.State.OPERATING:
			services.append(b)
	for b: Building in city.buildings.buildings.values():
		if b.def.housing <= 0:
			continue
		var h := float(b.def.housing) * b.power()
		total += h
		var center := Vector2(b.origin) + Vector2(b.area()) * 0.5
		for svc: String in covered:
			for s in services:
				if String(s.def.service) != svc:
					continue
				var sc := Vector2(s.origin) + Vector2(s.area()) * 0.5
				if center.distance_to(sc) <= s.def.service_radius:
					covered[svc] += h
					break
	for svc: String in covered:
		coverage[svc] = covered[svc] / total if total > 0.0 else 0.0


func _compute_satisfaction() -> void:
	breakdown = {}
	breakdown["Base"] = 55.0
	var svc := 0.0
	for k: String in coverage:
		svc += coverage[k] * 5.0
	breakdown["Public services"] = svc
	breakdown["Parks & green"] = city.environment.green_bonus()
	breakdown["Pollution"] = -city.environment.pollution_at_homes() * 0.5
	breakdown["Unemployment"] = -minf(unemployment * 70.0, 22.0)
	var tax := city.economy.tax["residential"] as float
	breakdown["Taxes"] = (IDEAL_TAX - tax) * (150.0 if tax < IDEAL_TAX else 250.0)
	var r := city.resources
	breakdown["Power & water"] = -(r.homes_without_power * 18.0 + r.homes_without_water * 18.0)
	breakdown["Food"] = -r.food_unmet * 12.0
	breakdown["Waste"] = -city.environment.waste_unhandled * 10.0
	breakdown["Shopping"] = -(1.0 - r.goods_ratio) * 5.0 if jobs_by_category.get("Commercial", 0) > 0 else 0.0
	var tr := city.commute.satisfaction_effect()
	if tr < 0.0:
		breakdown["Traffic"] = tr
	if city.economy.money < 0:
		breakdown["City in debt"] = -6.0
	var ev := city.mods.add("satisfaction") + city.mods.add("satisfaction_bonus")
	if ev != 0.0:
		breakdown["Events & research"] = ev
	var t := 0.0
	for k: String in breakdown:
		t += float(breakdown[k])
	satisfaction_target = clampf(t, 0.0, 100.0)


func _compute_demand() -> void:
	var com_jobs := float(jobs_by_category.get("Commercial", 0))
	var ind_jobs := float(jobs_by_category.get("Industrial", 0))
	var vacancy := (float(housing) - population) / maxf(float(housing), 1.0)
	# Residential: wanted when jobs are free and the city is pleasant; low if homes stand empty.
	var free_jobs := (float(jobs) - workforce) / maxf(float(jobs), 10.0)
	var r: float = 40.0 + free_jobs * 60.0 + (satisfaction - 55.0) * 0.8 - vacancy * 120.0 - (city.economy.tax["residential"] - IDEAL_TAX) * 400.0
	# Commercial: shops follow residents.
	var c: float = (population * 0.14 - com_jobs) / maxf(population * 0.14, 8.0) * 100.0 - (city.economy.tax["commercial"] - IDEAL_TAX) * 400.0
	# Industrial: follows unemployed workers.
	var i: float = (workforce - employed) / maxf(workforce, 8.0) * 120.0 + (population * 0.15 - ind_jobs) / maxf(population * 0.15, 8.0) * 50.0 - (city.economy.tax["industrial"] - IDEAL_TAX) * 400.0
	demand["residential"] = clampf(r, 0.0, 100.0)
	demand["commercial"] = clampf(c, 0.0, 100.0)
	demand["industrial"] = clampf(i, 0.0, 100.0)


func add_people(n: float) -> void:
	population = clampf(population + n, 0.0, float(housing))


func serialize() -> Dictionary:
	return {"population": population, "peak": peak_population, "satisfaction": satisfaction}


func deserialize(d: Dictionary) -> void:
	population = maxf(float(d.get("population", 0.0)), 0.0)
	peak_population = maxf(float(d.get("peak", population)), population)
	satisfaction = clampf(float(d.get("satisfaction", 60.0)), 0.0, 100.0)
