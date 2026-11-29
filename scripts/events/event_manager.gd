class_name EventManager
extends Node
## Dynamic events with decisions. Triggers come from real city conditions (shortages, pollution,
## unemployment) or chance. The game pauses until the player picks a response; each response applies
## concrete effects (money, modifiers for N days, population, research, a free building).

signal event_started(def: EventDef)
signal event_resolved(def: EventDef, choice: Dictionary)

const MIN_GAP_DAYS := 40

var city: City
var active: EventDef
var last_fired: Dictionary = {}   # id -> day
var last_any := -999
var history_log: Array[Dictionary] = []   # {day, title, choice}
var enabled := true
var _rng := RandomNumberGenerator.new()


func setup(p_city: City) -> void:
	city = p_city
	_rng.randomize()


func daily() -> void:
	if not enabled or active != null:
		return
	var day := city.clock.day
	if day - last_any < MIN_GAP_DAYS:
		return
	var check_random := day % 10 == 0
	for id: StringName in Catalog.events:
		var e: EventDef = Catalog.events[id]
		if day < e.min_day or city.population.population < e.min_population:
			continue
		if day - int(last_fired.get(id, -99999)) < e.cooldown_days:
			continue
		if _triggered(e, check_random):
			fire(e)
			return


func _triggered(e: EventDef, check_random: bool) -> bool:
	var r := city.resources
	match e.trigger:
		&"power_shortage":
			return int(r.shortage_days.get(&"electricity", 0)) >= 3 and float(r.stats[&"electricity"].shortage) > 0.1
		&"water_shortage":
			return int(r.shortage_days.get(&"water", 0)) >= 3 and float(r.stats[&"water"].shortage) > 0.1
		&"pollution":
			return city.environment.pollution_at_homes() > 9.0
		&"unemployment":
			return city.population.unemployment > 0.18 and city.population.workforce > 40
		&"accident":
			return check_random and float(city.population.jobs_by_category.get("Industrial", 0)) > 30 \
				and _rng.randf() < e.chance * (0.4 if city.population.coverage.get("fire", 0.0) > 0.5 else 1.0)
		&"boom":
			return check_random and city.population.satisfaction > 68 and _rng.randf() < e.chance
		_:
			return check_random and _rng.randf() < e.chance


func fire(e: EventDef) -> void:
	active = e
	last_fired[e.id] = city.clock.day
	last_any = city.clock.day
	event_started.emit(e)


## Applies the chosen response. Returns "" or why it can't be chosen (e.g. not enough money).
func choose(index: int) -> String:
	if active == null or index < 0 or index >= active.choices.size():
		return "No event"
	var c: Dictionary = active.choices[index]
	var eff: Dictionary = c.get("effects", {})
	var cost := -float(eff.get("money", 0.0))
	if cost > 0.0 and not city.economy.can_afford(cost):
		return "Not enough money"
	apply_effects(eff, active.title)
	history_log.append({"day": city.clock.day, "title": active.title, "choice": c.get("label", "")})
	var e := active
	active = null
	event_resolved.emit(e, c)
	return ""


func apply_effects(eff: Dictionary, source: String) -> void:
	var days := int(eff.get("duration", 0))
	var now := city.clock.day
	for k: String in eff:
		var v: Variant = eff[k]
		match k:
			"duration":
				pass
			"money":
				if float(v) < 0:
					city.economy.spend(-float(v), "events", true)
				else:
					city.economy.earn(float(v), "other")
			"population":
				city.population.add_people(float(v))
			"research":
				city.research.add_points(float(v))
			"build":
				city.place_free_building(StringName(v))
			_:
				if days > 0:
					city.mods.add_temporary(k, float(v), days, now, source)


func serialize() -> Dictionary:
	var lf := {}
	for k: StringName in last_fired:
		lf[String(k)] = last_fired[k]
	return {"last_fired": lf, "last_any": last_any, "log": history_log.duplicate(true)}


func deserialize(d: Dictionary) -> void:
	last_fired.clear()
	var lf: Dictionary = d.get("last_fired", {})
	for k: String in lf:
		last_fired[StringName(k)] = int(lf[k])
	last_any = int(d.get("last_any", -999))
	history_log.clear()
	for e: Dictionary in d.get("log", []):
		history_log.append(e)
