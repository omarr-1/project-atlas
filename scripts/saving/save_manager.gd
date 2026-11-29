class_name SaveManager
extends RefCounted
## Saves and loads cities as versioned JSON in user://saves/.
## Each system serialises its own section; loading validates the file before touching the game.

const DIR := "user://saves"
const VERSION := 1
const GAME_ID := "PROJECT_ATLAS"


static func path_for(slot: String) -> String:
	return DIR.path_join(slot.validate_filename() + ".json")


static func save_city(city: City, slot: String) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var data := city.serialize()
	data["version"] = VERSION
	data["game"] = GAME_ID
	data["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(path_for(slot), FileAccess.WRITE)
	if f == null:
		return "Could not write save file (%s)" % error_string(FileAccess.get_open_error())
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return ""


## Returns {"data": Dictionary} or {"error": String}.
static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "Save file not found"}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {"error": "Save file is damaged (not valid JSON)"}
	var why := validate(parsed)
	if why != "":
		return {"error": why}
	return {"data": parsed}


static func validate(d: Dictionary) -> String:
	if d.get("game", "") != GAME_ID:
		return "Not a Project Atlas save"
	if int(d.get("version", 0)) > VERSION:
		return "Save is from a newer version of the game"
	for key in ["clock", "buildings", "economy", "population", "resources"]:
		if not d.has(key):
			return "Save file is incomplete (missing %s)" % key
	if not d.buildings is Array:
		return "Save file is damaged (buildings)"
	return ""


## [{slot, name, date, saved_at, population, money}] newest first.
static func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for file in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var r := load_file(DIR.path_join(file))
		if r.has("error"):
			continue
		var d: Dictionary = r.data
		out.append({"slot": file.get_basename(), "path": DIR.path_join(file), "name": d.get("name", "City"),
			"date": d.get("date_text", ""), "saved_at": d.get("saved_at", ""),
			"population": int(float(d.population.get("population", 0))), "money": int(float(d.economy.get("money", 0)))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.saved_at) > String(b.saved_at))
	return out


static func delete_save(slot: String) -> void:
	DirAccess.remove_absolute(path_for(slot))
