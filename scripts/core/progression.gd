class_name Progression
extends Node
## Objectives and land expansion.
## Goals are milestones of a real city (population, finances, clean power...), each with a reward.
## Extra districts can be bought once the city is big enough; buying land is a strategic money decision.

signal goal_completed(goal: Dictionary)
signal district_bought(index: int)

## Each goal: id, title, text, check (Callable name), reward money.
const GOALS := [
	{"id": "village", "title": "A Village", "text": "Reach 100 citizens.", "check": "pop", "value": 100, "reward": 5000},
	{"id": "power", "title": "Lights On", "text": "Produce at least 100 MW of electricity.", "check": "power", "value": 100, "reward": 4000},
	{"id": "town", "title": "A Town", "text": "Reach 500 citizens.", "check": "pop", "value": 500, "reward": 10000},
	{"id": "happy", "title": "Happy Citizens", "text": "Have satisfaction above 70 with at least 300 citizens.", "check": "happy", "value": 70, "reward": 8000},
	{"id": "industry", "title": "Made Here", "text": "Produce 15 t of goods per day.", "check": "goods", "value": 15, "reward": 8000},
	{"id": "science", "title": "Age of Science", "text": "Finish 3 research projects.", "check": "research", "value": 3, "reward": 10000},
	{"id": "city", "title": "A City", "text": "Reach 1,500 citizens.", "check": "pop", "value": 1500, "reward": 20000},
	{"id": "green", "title": "Green City", "text": "Get 60 MW from renewables and keep environmental quality above 75.", "check": "clean", "value": 60, "reward": 15000},
	{"id": "rich", "title": "Balanced Books", "text": "Earn a monthly surplus of 5,000.", "check": "surplus", "value": 5000, "reward": 10000},
	{"id": "metropolis", "title": "Metropolis", "text": "Reach 4,000 citizens.", "check": "pop", "value": 4000, "reward": 50000},
]

## Land plots around the starting district: rect, price, population needed.
const PLOTS := [
	{"name": "North Fields", "rect": Rect2i(28, 8, 40, 20), "price": 12000, "pop": 250},
	{"name": "South Meadows", "rect": Rect2i(28, 68, 40, 20), "price": 15000, "pop": 400},
	{"name": "West Woods", "rect": Rect2i(8, 28, 20, 40), "price": 18000, "pop": 700},
	{"name": "East Bank", "rect": Rect2i(68, 28, 20, 40), "price": 20000, "pop": 900},
	{"name": "North-West", "rect": Rect2i(8, 8, 20, 20), "price": 22000, "pop": 1300},
	{"name": "North-East", "rect": Rect2i(68, 8, 20, 20), "price": 22000, "pop": 1300},
	{"name": "South-West", "rect": Rect2i(8, 68, 20, 20), "price": 25000, "pop": 1800},
	{"name": "South-East", "rect": Rect2i(68, 68, 20, 20), "price": 25000, "pop": 1800},
	# Outer ring (the enlarged map)
	{"name": "Northern Hills", "rect": Rect2i(8, -24, 80, 32), "price": 38000, "pop": 2600},
	{"name": "Southern Plains", "rect": Rect2i(8, 88, 80, 32), "price": 40000, "pop": 2800},
	{"name": "Far West", "rect": Rect2i(-24, 8, 32, 80), "price": 42000, "pop": 3000},
	{"name": "Far East Riverside", "rect": Rect2i(88, 8, 32, 80), "price": 45000, "pop": 3300},
	{"name": "North-West Forest", "rect": Rect2i(-24, -24, 32, 32), "price": 50000, "pop": 4000},
	{"name": "North-East Forest", "rect": Rect2i(88, -24, 32, 32), "price": 50000, "pop": 4000},
	{"name": "South-West Fields", "rect": Rect2i(-24, 88, 32, 32), "price": 55000, "pop": 4500},
	{"name": "South-East Fields", "rect": Rect2i(88, 88, 32, 32), "price": 55000, "pop": 4500},
]
const START_DISTRICT := Rect2i(28, 28, 40, 40)

var city: City
var completed: Array[String] = []
var plots_owned: Array[int] = []


func setup(p_city: City) -> void:
	city = p_city


func daily() -> void:
	for g: Dictionary in GOALS:
		if completed.has(g.id):
			continue
		if _check(g):
			completed.append(g.id)
			city.economy.earn(float(g.reward), "other")
			goal_completed.emit(g)


func _check(g: Dictionary) -> bool:
	var v := float(g.value)
	match String(g.check):
		"pop":
			return city.population.population >= v
		"power":
			return float(city.resources.stats[&"electricity"].production) >= v
		"happy":
			return city.population.satisfaction >= v and city.population.population >= 300
		"goods":
			return float(city.resources.stats[&"goods"].production) >= v
		"research":
			return city.research.done.size() >= int(v)
		"clean":
			return renewable_mw() >= v and city.environment.quality > 75
		"surplus":
			return not city.economy.history.is_empty() and float(city.economy.history[-1].net) >= v
	return false


func renewable_mw() -> float:
	var mw := 0.0
	for b: Building in city.buildings.buildings.values():
		if b.def.id in [&"wind_turbine", &"solar_farm"] and b.state == Building.State.OPERATING:
			mw += float(b.def.produces.get("electricity", 0.0)) * city.resources.output_factor(b)
	return mw


## Current goal shown in the HUD (first not completed).
func current_goal() -> Dictionary:
	for g: Dictionary in GOALS:
		if not completed.has(g.id):
			return g
	return {}


func check_plot(i: int) -> String:
	if plots_owned.has(i):
		return "Already owned"
	var p: Dictionary = PLOTS[i]
	if city.population.population < float(p.pop):
		return "Needs %d citizens" % int(p.pop)
	if not city.economy.can_afford(float(p.price)):
		return "Not enough money"
	return ""


func buy_plot(i: int) -> String:
	var why := check_plot(i)
	if why != "":
		return why
	city.economy.spend(float(PLOTS[i].price), "construction")
	_own(i)
	district_bought.emit(i)
	return ""


func _own(i: int) -> void:
	plots_owned.append(i)
	city.buildings.grid.districts.append(PLOTS[i].rect)


func serialize() -> Dictionary:
	return {"completed": completed.duplicate(), "plots": plots_owned.duplicate()}


func deserialize(d: Dictionary) -> void:
	completed.clear()
	for g in d.get("completed", []):
		completed.append(String(g))
	for i in d.get("plots", []):
		var idx := int(i)
		if idx >= 0 and idx < PLOTS.size() and not plots_owned.has(idx):
			_own(idx)
