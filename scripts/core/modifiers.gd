class_name Modifiers
extends RefCounted
## Central list of gameplay modifiers from research (permanent) and events (temporary).
## Systems ask `mult("industrial_output")` or `add("electricity_import")` instead of knowing
## where the effect came from — so new techs/events only need data, not code.

## Keys that are added together (all others are multiplied).
const ADDITIVE := ["satisfaction", "satisfaction_bonus", "electricity_import", "water_import", "daily_cost", "green"]

var permanent: Dictionary = {}   # key -> value
var temporary: Array[Dictionary] = []   # {key, value, until, source}


func mult(key: String) -> float:
	var v: float = permanent.get(key, 1.0) if not key in ADDITIVE else 1.0
	for t in temporary:
		if t.key == key:
			v *= float(t.value)
	return v


func add(key: String) -> float:
	var v: float = permanent.get(key, 0.0)
	for t in temporary:
		if t.key == key:
			v += float(t.value)
	return v


func add_permanent(key: String, value: float) -> void:
	if key in ADDITIVE:
		permanent[key] = float(permanent.get(key, 0.0)) + value
	else:
		permanent[key] = float(permanent.get(key, 1.0)) * value


func add_temporary(key: String, value: float, days: int, now: int, source: String = "") -> void:
	temporary.append({"key": key, "value": value, "until": now + days, "source": source})


## Removes expired effects; returns the sources that just ended.
func expire(now: int) -> PackedStringArray:
	var ended := PackedStringArray()
	for i in range(temporary.size() - 1, -1, -1):
		if int(temporary[i].until) <= now:
			var src: String = temporary[i].source
			if src != "" and not ended.has(src):
				ended.append(src)
			temporary.remove_at(i)
	return ended


## Removes every temporary effect from one source (e.g. a cancelled trade deal).
func remove_source(source: String) -> void:
	for i in range(temporary.size() - 1, -1, -1):
		if temporary[i].source == source:
			temporary.remove_at(i)


func has_source(source: String) -> bool:
	for t in temporary:
		if t.source == source:
			return true
	return false


func active_sources() -> PackedStringArray:
	var out := PackedStringArray()
	for t in temporary:
		if t.source != "" and not out.has(t.source):
			out.append(t.source)
	return out


func serialize() -> Dictionary:
	return {"permanent": permanent.duplicate(), "temporary": temporary.duplicate(true)}


func deserialize(d: Dictionary) -> void:
	permanent = d.get("permanent", {}).duplicate()
	temporary.clear()
	for t: Dictionary in d.get("temporary", []):
		if t.has("key") and t.has("value") and t.has("until"):
			temporary.append({"key": String(t.key), "value": float(t.value), "until": int(t.until), "source": String(t.get("source", ""))})
