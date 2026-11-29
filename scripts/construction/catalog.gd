extends Node
## Autoload "Catalog": read-only database of every BuildingDef and ResourceDef in res://data/.
## Adding a building or resource to the game = adding a .tres file; no code changes needed.

const BUILDINGS_DIR := "res://data/buildings"
const RESOURCES_DIR := "res://data/resources"
const TECH_DIR := "res://data/technologies"
const EVENTS_DIR := "res://data/events"
const RIVALS_DIR := "res://data/rivals"

var buildings: Dictionary = {}   # StringName -> BuildingDef
var resources: Dictionary = {}   # StringName -> ResourceDef
var techs: Dictionary = {}       # StringName -> TechDef
var events: Dictionary = {}      # StringName -> EventDef
var rivals: Array[RivalDef] = []
## Resource display order.
const RESOURCE_ORDER: Array[StringName] = [&"electricity", &"water", &"food", &"materials", &"goods"]
## Display order for the construction menu.
var building_order: Array[StringName] = []
var load_errors: PackedStringArray = []


func _ready() -> void:
	reload()


func reload() -> void:
	buildings.clear()
	resources.clear()
	building_order.clear()
	load_errors.clear()
	techs.clear()
	events.clear()
	for res in _load_dir(RESOURCES_DIR):
		if res is ResourceDef:
			resources[res.id] = res
	for res in _load_dir(TECH_DIR):
		if res is TechDef:
			techs[res.id] = res
	for res in _load_dir(EVENTS_DIR):
		if res is EventDef:
			events[res.id] = res
	rivals.clear()
	for res in _load_dir(RIVALS_DIR):
		if res is RivalDef:
			rivals.append(res)
	rivals.sort_custom(func(a: RivalDef, b: RivalDef) -> bool: return a.angle < b.angle)
	var defs: Array[BuildingDef] = []
	for res in _load_dir(BUILDINGS_DIR):
		if res is BuildingDef:
			var errs: PackedStringArray = res.validate()
			if not errs.is_empty():
				load_errors.append_array(errs)
				continue
			if buildings.has(res.id):
				load_errors.append("duplicate building id %s" % res.id)
				continue
			buildings[res.id] = res
			defs.append(res)
	defs.sort_custom(func(a: BuildingDef, b: BuildingDef) -> bool:
		return a.build_cost < b.build_cost if a.category == b.category else a.category < b.category)
	for d in defs:
		building_order.append(d.id)
	for e in load_errors:
		push_warning("Catalog: " + e)


func _load_dir(dir: String) -> Array:
	var out: Array = []
	# ResourceLoader.list_directory works in exported builds too (handles .remap files).
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var r := load(dir.path_join(file))
			if r:
				out.append(r)
	return out


func resource_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in RESOURCE_ORDER:
		if resources.has(id):
			out.append(id)
	for id: StringName in resources:
		if not out.has(id):
			out.append(id)
	return out


func get_building(id: StringName) -> BuildingDef:
	return buildings.get(id)


func in_category(cat: BuildingDef.Category) -> Array[BuildingDef]:
	var out: Array[BuildingDef] = []
	for id in building_order:
		var d: BuildingDef = buildings[id]
		if d.category == cat:
			out.append(d)
	return out
