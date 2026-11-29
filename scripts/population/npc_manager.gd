class_name NpcManager
extends Node
## Named townspeople and their requests.
## Six characters (engineer, principal, doctor, shopkeeper, park ranger, police captain) walk the
## streets among the other citizens. When one of them has something to ask, a "!" floats above
## their head: click them to read the request and accept it. Finishing a request pays a reward
## and makes people a little happier for a while. Every other walker is an anonymous citizen with
## a name, home, job, mood and an opinion about the city (see thought_for).

signal request_offered(npc_id: StringName)
signal request_completed(npc_id: StringName, text: String)

const COOLDOWN_DAYS := 18
const FIRST := ["Omar", "Nadia", "Karim", "Salma", "Youssef", "Laila", "Hassan", "Mona", "Adam", "Sara", "Ziad", "Hana",
	"Tarek", "Yasmin", "Ali", "Nour", "Mark", "Elena", "Sami", "Rana", "Khaled", "Maya", "Amir", "Dina", "Jonas", "Farida",
	"Mostafa", "Aya", "Ibrahim", "Lina", "Peter", "Malak"]
const LAST := ["Haddad", "Mansour", "Aziz", "Farouk", "Saleh", "Nasser", "Khalil", "Fahmy", "Rashid", "Gamal", "Hamdy",
	"Barakat", "Lotfy", "Sabry", "Morsy", "Kamel", "Fouad", "Selim", "Hegazy", "Shawky", "Novak", "Rossi", "Weber"]

## The named characters. Requests are tried in order; ones that are done or not yet possible are skipped.
## kind: build (more of a building), coverage (service share), surplus (resource production − use),
## tax (a tax rate at or below a value), zone (cells of a zone type).
const CHARACTERS := [
	{"id": &"nadia", "name": "Nadia Farouk", "role": "Chief Engineer", "shirt": Color(0.95, 0.6, 0.15), "hat": Color(0.98, 0.85, 0.2),
		"hello": "Grids, pipes and pumps — that's my world. I'll tell you when the city needs more.",
		"requests": [
			{"kind": "build", "key": &"water_pump", "amount": 1, "reward": 1500, "text": "Our water comes from the region and it's expensive. Build a Water Pump on the river bank."},
			{"kind": "surplus", "key": &"electricity", "amount": 25, "reward": 2500, "text": "Brownouts scare me. Get us a spare 25 MW of electricity."},
			{"kind": "build", "key": &"wind_turbine", "amount": 2, "reward": 3000, "text": "Clean power is the future. Put up two Wind Turbines."},
			{"kind": "surplus", "key": &"water", "amount": 40, "reward": 3500, "text": "The city is thirsty. Produce 40 m³ more water than we use."}]},
	{"id": &"karim", "name": "Karim Haddad", "role": "School Principal", "shirt": Color(0.25, 0.45, 0.85), "hat": Color(0.15, 0.2, 0.45),
		"hello": "Every child in this city deserves a classroom.",
		"requests": [
			{"kind": "build", "key": &"school", "amount": 1, "reward": 2000, "text": "Our children have nowhere to learn! Please build a School."},
			{"kind": "coverage", "key": "education", "amount": 0.6, "reward": 3500, "text": "Many families still live far from a school. Reach 60% education coverage."},
			{"kind": "build", "key": &"university", "amount": 1, "reward": 6000, "text": "Our best students leave for Lumen. Give them a University here."}]},
	{"id": &"salma", "name": "Dr. Salma Aziz", "role": "City Doctor", "shirt": Color(0.95, 0.95, 0.95), "hat": Color(0.85, 0.2, 0.25),
		"hello": "Healthy citizens build healthy cities. Remember that, Mayor.",
		"requests": [
			{"kind": "build", "key": &"clinic", "amount": 1, "reward": 1800, "text": "I'm treating patients in my living room. We need a Clinic."},
			{"kind": "coverage", "key": "health", "amount": 0.6, "reward": 3200, "text": "The outer neighbourhoods have no doctor nearby. Reach 60% health coverage."},
			{"kind": "build", "key": &"hospital", "amount": 1, "reward": 6000, "text": "Serious cases go all the way to Valoria. Build a Hospital."}]},
	{"id": &"yusuf", "name": "Yusuf Mansour", "role": "Shopkeeper", "shirt": Color(0.2, 0.65, 0.45), "hat": Color(0.55, 0.3, 0.15),
		"hello": "Business is business! A busy street is a happy street.",
		"requests": [
			{"kind": "zone", "key": ZoningManager.Zone.COMMERCIAL, "amount": 8, "reward": 1500, "text": "People want to shop but there's nowhere to open a store. Zone 8 commercial lots."},
			{"kind": "tax", "key": "commercial", "amount": 0.08, "reward": 2000, "text": "Taxes are crushing small shops. Lower the commercial tax to 8% or less."},
			{"kind": "build", "key": &"market_hall", "amount": 1, "reward": 4000, "text": "Every great city has a great market. Build a Market Hall."}]},
	{"id": &"leila", "name": "Ranger Leila Nasser", "role": "Park Ranger", "shirt": Color(0.35, 0.55, 0.25), "hat": Color(0.45, 0.6, 0.3),
		"hello": "Trees, birds, fresh air. Don't forget about them while you build.",
		"requests": [
			{"kind": "build", "key": &"pocket_park", "amount": 2, "reward": 1200, "text": "The kids play in the street. Build two Pocket Parks."},
			{"kind": "build", "key": &"plaza", "amount": 1, "reward": 2000, "text": "We need a place to meet. Build a Plaza."},
			{"kind": "build", "key": &"central_park", "amount": 1, "reward": 5000, "text": "Give this city a green heart: build a Central Park."}]},
	{"id": &"omar", "name": "Captain Omar Saleh", "role": "Police Captain", "shirt": Color(0.15, 0.2, 0.35), "hat": Color(0.1, 0.12, 0.2),
		"hello": "Keeping the peace, one street at a time.",
		"requests": [
			{"kind": "build", "key": &"police_station", "amount": 1, "reward": 2000, "text": "My officers work out of a garage. Build a Police Station."},
			{"kind": "build", "key": &"fire_station", "amount": 1, "reward": 2000, "text": "One fire and half the block is gone. We need a Fire Station."},
			{"kind": "build", "key": &"defense_command", "amount": 1, "reward": 4500, "text": "Korvath is watching us. Build a Defense Command before they try something."}]},
]

var city: City
## npc id -> {"offer": Dictionary, "active": Dictionary, "cooldown": int, "done": Array[String]}
var state: Dictionary = {}
var completed_total := 0


func setup(p_city: City) -> void:
	city = p_city
	for c: Dictionary in CHARACTERS:
		state[c.id] = {"offer": {}, "active": {}, "cooldown": 10, "done": []}


static func character(id: StringName) -> Dictionary:
	for c: Dictionary in CHARACTERS:
		if c.id == id:
			return c
	return {}


func daily() -> void:
	for c: Dictionary in CHARACTERS:
		var s: Dictionary = state[c.id]
		if not (s.active as Dictionary).is_empty():
			if is_done(s.active):
				_complete(c, s)
		elif (s.offer as Dictionary).is_empty() and city.clock.day >= int(s.cooldown):
			var r := _next_request(c, s)
			if not r.is_empty():
				s.offer = r
				request_offered.emit(c.id)


func _next_request(c: Dictionary, s: Dictionary) -> Dictionary:
	for r: Dictionary in c.requests:
		var key := "%s:%s" % [r.kind, r.key]
		if (s.done as Array).has(key) or not _possible(r):
			continue
		var q := r.duplicate()
		q["base"] = _measure(r)
		# Already satisfied before even asking? Skip it quietly.
		if is_done(q):
			continue
		return q
	return {}


func _possible(r: Dictionary) -> bool:
	match String(r.kind):
		"build":
			return Catalog.buildings.has(r.key) and city.is_available(Catalog.get_building(r.key))
		"coverage":
			for d in Catalog.buildings.values():
				if (d as BuildingDef).service == StringName(r.key) and city.is_available(d):
					return true
			return false
		"surplus":
			return city.population.population >= 60
	return true


func _measure(r: Dictionary) -> float:
	match String(r.kind):
		"build":
			return float(city.buildings.count(r.key))
		"zone":
			var n := 0
			for cell: Vector2i in city.zoning.zones:
				if int(city.zoning.zones[cell]) == int(r.key):
					n += 1
			return float(n)
		"coverage":
			return float(city.population.coverage.get(String(r.key), 0.0))
		"surplus":
			var st: Dictionary = city.resources.stats.get(r.key, {})
			return float(st.get("production", 0.0)) - float(st.get("demand", 0.0))
		"tax":
			return float(city.economy.tax.get(String(r.key), 1.0))
	return 0.0


func is_done(q: Dictionary) -> bool:
	var v := _measure(q)
	match String(q.kind):
		"build", "zone":
			return v >= float(q.base) + float(q.amount) - 0.01
		"tax":
			return v <= float(q.amount) + 0.0001
	return v >= float(q.amount)


## Short "3 / 5" style progress for the citizen sheet.
func progress_text(q: Dictionary) -> String:
	var v := _measure(q)
	match String(q.kind):
		"build", "zone":
			return "%d / %d" % [int(v - float(q.base)), int(q.amount)]
		"coverage":
			return "%d%% / %d%%" % [roundi(v * 100), roundi(float(q.amount) * 100)]
		"surplus":
			return "%s / %s" % [UIKit.num(v), UIKit.num(float(q.amount))]
		"tax":
			return "%d%% (needs ≤ %d%%)" % [roundi(v * 100), roundi(float(q.amount) * 100)]
	return ""


func accept(id: StringName) -> void:
	var s: Dictionary = state[id]
	if (s.offer as Dictionary).is_empty():
		return
	s.active = s.offer
	s.offer = {}
	Sound.play("click")


func decline(id: StringName) -> void:
	var s: Dictionary = state[id]
	s.offer = {}
	s.cooldown = city.clock.day + COOLDOWN_DAYS


func _complete(c: Dictionary, s: Dictionary) -> void:
	var q: Dictionary = s.active
	(s.done as Array).append("%s:%s" % [q.kind, q.key])
	s.active = {}
	s.cooldown = city.clock.day + COOLDOWN_DAYS
	completed_total += 1
	city.economy.earn(float(q.reward), "other")
	city.mods.add_temporary("satisfaction", 3.0, 60, city.clock.day, "%s is grateful" % c.name)
	city.notify("%s: \"Thank you, Mayor!\" Request done: +%s and happier citizens." % [c.name, City.fmt_money(float(q.reward))], "good")
	Sound.play("success")
	request_completed.emit(c.id, String(q.text))


## "!" = has a request for you, "…" = waiting for you to finish one, "" = nothing.
func marker(id: StringName) -> String:
	var s: Dictionary = state.get(id, {})
	if s.is_empty():
		return ""
	if not (s.offer as Dictionary).is_empty():
		return "!"
	if not (s.active as Dictionary).is_empty():
		return "..."
	return ""


func open_requests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in CHARACTERS:
		var s: Dictionary = state[c.id]
		if not (s.active as Dictionary).is_empty():
			out.append({"npc": c, "q": s.active, "accepted": true})
		elif not (s.offer as Dictionary).is_empty():
			out.append({"npc": c, "q": s.offer, "accepted": false})
	return out


# ---------------------------------------------------------------- anonymous citizens
## A new random citizen identity for a walker.
func make_citizen(rng: RandomNumberGenerator) -> Dictionary:
	var homes: Array = []
	var works: Array = []
	for b: Building in city.buildings.buildings.values():
		if b.def.housing > 0:
			homes.append(b.uid)
		elif b.def.jobs > 0 and not b.def.is_road():
			works.append(b.uid)
	var age := rng.randi_range(6, 84)
	return {"name": "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]], "age": age,
		"home": homes[rng.randi() % homes.size()] if not homes.is_empty() else -1,
		"work": works[rng.randi() % works.size()] if not works.is_empty() and age >= 18 and age < 67 else -1,
		"mood": rng.randf_range(-14.0, 14.0), "seed": rng.randi()}


func occupation(p: Dictionary) -> String:
	var age := int(p.get("age", 30))
	if age < 18:
		var school := city.buildings.count(&"school") > 0
		return "Student at the School" if school else "Child (no school nearby)"
	if age >= 67:
		return "Retired"
	var w: Building = city.buildings.buildings.get(int(p.get("work", -1)))
	if w and is_instance_valid(w):
		return "Works at the %s" % w.def.display_name
	return "Looking for work"


func home_text(p: Dictionary) -> String:
	var h: Building = city.buildings.buildings.get(int(p.get("home", -1)))
	if h and is_instance_valid(h):
		return "%s (ref %04d)" % [h.def.display_name, h.uid]
	return "Just moved in"


func mood_of(p: Dictionary) -> float:
	return clampf(city.population.satisfaction + float(p.get("mood", 0.0)), 0.0, 100.0)


## What this citizen thinks about the city right now (built from the real simulation).
func thought_for(p: Dictionary) -> String:
	var lines: Array[String] = []
	var b: Dictionary = city.population.breakdown
	var complaints := {
		"Taxes": "Taxes are eating half my salary.",
		"Pollution": "The air smells like the factory again...",
		"Unemployment": "Still no job for me in this town.",
		"Power & water": "No power at home again! How do I cook?",
		"Food": "The market ran out of bread this morning.",
		"Waste": "Who is supposed to collect all this trash?",
		"Shopping": "I have to cross the whole city to buy shoes.",
		"City in debt": "I heard the city is broke. Is that true?"}
	for k: String in complaints:
		if float(b.get(k, 0.0)) < -2.0:
			lines.append(complaints[k])
	if float(b.get("Parks & green", 0.0)) > 3.0:
		lines.append("I love my walk through the park.")
	if float(b.get("Public services", 0.0)) > 9.0:
		lines.append("Good schools, a doctor nearby... this city works.")
	var cov: Dictionary = city.population.coverage
	if float(cov.get("health", 0.0)) < 0.3 and city.population.population > 60:
		lines.append("If I get sick, where do I even go?")
	if float(cov.get("education", 0.0)) < 0.3 and int(p.get("age", 30)) < 18:
		lines.append("We need a real school!")
	if float(cov.get("safety", 0.0)) < 0.3 and city.population.population > 150:
		lines.append("I don't walk alone at night anymore.")
	for wid: StringName in city.culture.claimed:
		var owner: StringName = city.culture.claimed[wid]
		var wname := Catalog.get_building(wid).display_name
		if owner == CultureManager.PLAYER:
			lines.append("Have you seen our %s? Magnificent!" % wname)
		else:
			lines.append("%s built the %s before us... shame." % [city.diplomacy.rival_name(owner), wname])
	for r in city.diplomacy.rivals:
		if r.at_war:
			lines.append("I'm scared of %s's army." % (r.def as RivalDef).city_name)
	if city.population.unemployment < 0.05 and int(p.get("age", 30)) in range(18, 67):
		lines.append("Got a new job last week!")
	if mood_of(p) > 65.0:
		lines.append("%s is the best place to live. Period." % city.city_name)
		lines.append("Lovely day for a walk.")
	if lines.is_empty():
		lines = ["Nice day for a walk.", "%s is growing so fast." % city.city_name, "The new road made my commute shorter."]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 0)) + city.clock.day / 5
	return lines[rng.randi() % lines.size()]


func serialize() -> Dictionary:
	var out := {}
	for id: StringName in state:
		var s: Dictionary = state[id]
		out[String(id)] = {"offer": _q_out(s.offer), "active": _q_out(s.active), "cooldown": s.cooldown, "done": s.done}
	return {"state": out, "completed": completed_total}


static func _q_out(q: Dictionary) -> Dictionary:
	if q.is_empty():
		return {}
	var d := q.duplicate()
	d.key = str(d.key)
	return d


func deserialize(d: Dictionary) -> void:
	completed_total = int(d.get("completed", 0))
	var st: Dictionary = d.get("state", {})
	for k: String in st:
		var id := StringName(k)
		if not state.has(id):
			continue
		var e: Dictionary = st[k]
		state[id] = {"offer": _q_in(e.get("offer", {})), "active": _q_in(e.get("active", {})),
			"cooldown": int(e.get("cooldown", 0)), "done": Array(e.get("done", []))}


static func _q_in(q: Dictionary) -> Dictionary:
	if q.is_empty():
		return {}
	var d := q.duplicate()
	match String(d.get("kind", "")):
		"build", "surplus":
			d.key = StringName(String(d.key))
		"zone":
			d.key = int(d.key)
	return d
