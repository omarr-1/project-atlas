class_name ResearchManager
extends Node
## Technology research. Starting a project costs money; research points come every day from the
## town hall, schools and universities (scaled by staffing). Finished techs apply permanent modifiers
## and unlock buildings (BuildingDef.requires_tech).

signal research_started(tech: TechDef)
signal research_finished(tech: TechDef)
signal updated

const BASE_POINTS := 0.6

var city: City
var done: Array[StringName] = []
var current: StringName = &""
var progress := 0.0
var points_per_day := 0.0


func setup(p_city: City) -> void:
	city = p_city


func is_done(id: StringName) -> bool:
	return String(id).is_empty() or done.has(id)


## Why a tech can't be started now ("" = it can).
func check_start(t: TechDef) -> String:
	if done.has(t.id):
		return "Already researched"
	if current != &"":
		return "Another project is running"
	for r in t.requires:
		if not done.has(r):
			var rd: TechDef = Catalog.techs.get(r)
			return "Requires %s" % (rd.display_name if rd else String(r))
	if not city.economy.can_afford(t.cost):
		return "Not enough money"
	return ""


func start(id: StringName) -> String:
	var t: TechDef = Catalog.techs.get(id)
	if t == null:
		return "Unknown technology"
	var why := check_start(t)
	if why != "":
		return why
	city.economy.spend(t.cost, "research")
	current = id
	progress = 0.0
	research_started.emit(t)
	return ""


func daily() -> void:
	points_per_day = BASE_POINTS
	for b: Building in city.buildings.buildings.values():
		if b.def.research > 0.0 and b.state == Building.State.OPERATING:
			points_per_day += b.def.research * b.power() * city.population.staffing_of(b)
	points_per_day *= city.mods.mult("research")
	if current != &"":
		add_points(points_per_day)
	updated.emit()


func add_points(p: float) -> void:
	if current == &"":
		return
	progress += p
	var t: TechDef = Catalog.techs.get(current)
	if t and progress >= t.points:
		_finish(t)


func _finish(t: TechDef) -> void:
	done.append(t.id)
	current = &""
	progress = 0.0
	for k: String in t.effects:
		city.mods.add_permanent(k, float(t.effects[k]))
	research_finished.emit(t)


func current_def() -> TechDef:
	return Catalog.techs.get(current)


func serialize() -> Dictionary:
	return {"done": done.map(func(x: StringName) -> String: return String(x)), "current": String(current), "progress": progress}


## Note: permanent modifiers are restored from the Modifiers save, so effects are not re-applied here.
func deserialize(d: Dictionary) -> void:
	done.clear()
	for id in d.get("done", []):
		if Catalog.techs.has(StringName(id)):
			done.append(StringName(id))
	current = StringName(d.get("current", ""))
	if not Catalog.techs.has(current):
		current = &""
	progress = maxf(float(d.get("progress", 0.0)), 0.0)
