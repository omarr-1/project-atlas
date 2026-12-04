class_name MayorXP
extends Node
## The mayor's experience: every building, upgrade, collection and right answer earns XP;
## levels go up forever (shown in the star badge at the top left).

signal changed
signal level_up(level: int)

var city: City
var xp := 0
var level := 1


func setup(p_city: City) -> void:
	city = p_city


## XP needed to go from `lv` to `lv + 1`.
static func needed(lv: int) -> int:
	return int(roundf(60.0 * pow(lv, 1.5) / 10.0) * 10.0)


func add(amount: int, _why: String = "") -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= needed(level):
		xp -= needed(level)
		level += 1
		level_up.emit(level)
		if city:
			city.notify("Mayor level %d!" % level, "good")
	changed.emit()


func progress() -> float:
	return float(xp) / float(needed(level))


func serialize() -> Dictionary:
	return {"xp": xp, "level": level}


func deserialize(d: Dictionary) -> void:
	xp = int(d.get("xp", 0))
	level = maxi(int(d.get("level", 1)), 1)
	changed.emit()
