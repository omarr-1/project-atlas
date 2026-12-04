class_name CultureManager
extends Node
## Culture, tourism and world wonders.
## - Culture points come every day from wonders, parks, plazas, schools, the university and the town hall.
## - Culture attracts tourists: daily tourism income = culture × TOURISM_RATE × tourism modifiers.
## - Wonders are unique in the whole region: whoever finishes one first owns it. If a rival completes
##   a wonder you are still building, your construction site is lost (half the money is refunded).
## - Culture victory: the first civilization to collect CULTURE_VICTORY points.

signal wonder_completed(def: BuildingDef, owner: StringName)
signal wonder_lost(def: BuildingDef, rival_name: String)
signal culture_victory(winner: StringName)

const TOURISM_RATE := 3.0
const CULTURE_VICTORY := 50000.0
const PLAYER := &"player"

var city: City
var culture_rate := 0.0
var culture_total := 0.0
var tourism_rate := 0.0
## wonder id -> owner (PLAYER or rival id)
var claimed: Dictionary = {}
var winner: StringName = &""


func setup(p_city: City) -> void:
	city = p_city


func daily() -> void:
	culture_rate = 0.0
	for b: Building in city.buildings.buildings.values():
		if b.construction_left > 0:
			if b.advance_construction():
				_complete(b)
			continue
		if b.def.culture > 0.0 and (b.state == Building.State.OPERATING or not b.def.needs_road):
			culture_rate += b.def.culture * b.power()
	culture_rate *= city.mods.mult("culture")
	culture_total += culture_rate
	tourism_rate = culture_rate * TOURISM_RATE * city.mods.mult("tourism")
	city.economy.earn(tourism_rate, "tourism")
	if winner == &"" and culture_total >= CULTURE_VICTORY:
		winner = PLAYER
		culture_victory.emit(PLAYER)


func _complete(b: Building) -> void:
	if b.def.category != BuildingDef.Category.WONDERS:
		return
	claimed[b.def.id] = PLAYER
	for k: String in b.def.effects:
		city.mods.add_permanent(k, float(b.def.effects[k]))
	wonder_completed.emit(b.def, PLAYER)


## Called by diplomacy when a rival finishes a wonder.
func rival_completed(wonder_id: StringName, rival_id: StringName, rival_name: String) -> void:
	if claimed.has(wonder_id):
		return
	claimed[wonder_id] = rival_id
	var def := Catalog.get_building(wonder_id)
	for b: Building in city.buildings.buildings.values():
		if b.def.id == wonder_id and b.construction_left > 0:
			city.economy.earn(def.build_cost * 0.5, "other")
			city.buildings.demolish_for_upgrade(b.uid)
			wonder_lost.emit(def, rival_name)
			break
	wonder_completed.emit(def, rival_id)


## "" if the player may start this wonder, otherwise why not.
func wonder_problem(def: BuildingDef) -> String:
	if def.category != BuildingDef.Category.WONDERS:
		return ""
	if claimed.has(def.id):
		var owner: StringName = claimed[def.id]
		if owner == PLAYER:
			return "You already built it"
		return "Already built by %s" % city.diplomacy.rival_name(owner)
	if player_progress(def.id) >= 0.0:
		return "Already under construction"
	return ""


## Wonder being built by the player: progress 0..1 (or -1).
func player_progress(id: StringName) -> float:
	for b: Building in city.buildings.buildings.values():
		if b.def.id == id:
			return 1.0 if b.construction_left <= 0 else 1.0 - float(b.construction_left) / maxf(b.def.build_days, 1)
	return -1.0


func wonders_of(owner: StringName) -> int:
	var n := 0
	for k: StringName in claimed:
		if claimed[k] == owner:
			n += 1
	return n


## Human-readable wonder effect ("Research +30%").
static func effect_text(key: String, v: float) -> String:
	var names := {"material_use": "Construction materials", "satisfaction_bonus": "Happiness", "green": "Greenery",
		"export_price": "Export prices", "research": "Research", "commercial_income": "Shop income",
		"tourism": "Tourism", "growth": "Population growth", "satisfaction": "Happiness", "culture": "Culture",
		"defense": "Defense"}
	var n: String = names.get(key, key.capitalize())
	if key in ["satisfaction_bonus", "satisfaction", "green"]:
		return "%s +%d" % [n, int(v)]
	return "%s %+d%%" % [n, roundi((v - 1.0) * 100.0)]


func serialize() -> Dictionary:
	var c := {}
	for k: StringName in claimed:
		c[String(k)] = String(claimed[k])
	return {"total": culture_total, "claimed": c, "winner": String(winner)}


func deserialize(d: Dictionary) -> void:
	culture_total = maxf(float(d.get("total", 0.0)), 0.0)
	claimed.clear()
	var c: Dictionary = d.get("claimed", {})
	for k: String in c:
		if Catalog.buildings.has(StringName(k)):
			claimed[StringName(k)] = StringName(c[k])
	winner = StringName(d.get("winner", ""))
