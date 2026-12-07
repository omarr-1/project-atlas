class_name DiplomacyManager
extends Node
## Neighbouring AI civilizations (data/rivals/*.tres) and diplomacy.
## Each rival grows, earns culture, races for wonders and has a relationship with you (-100..100)
## that reacts to what you do. Every month they may send proposals or demands.
## Player actions: gifts, trade contracts (power, water, export), research & tourism pacts,
## embargo, war and peace. War is resolved monthly: your defense strength vs their military.

signal changed
## A rival message that needs an answer: options = [{label, detail, cb}]
signal proposal(title: String, text: String, options: Array)
signal war_report(text: String, good: bool)

const DEAL_DAYS := 100000
const DEAL_POWER := 30.0
const DEAL_WATER := 30.0
const PERSONALITY_BASE := {&"merchant": 15.0, &"warlord": -10.0, &"builder": 0.0}

var city: City
var rivals: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _last_proposal_month := -1
## Rivals ignore small towns: no proposals, demands or wars until the city has this many citizens.
const NOTICE_POPULATION := 1000.0


func noticed() -> bool:
	return city.population.population >= NOTICE_POPULATION or city.population.peak_population >= NOTICE_POPULATION


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 4242
	rivals.clear()
	for d in Catalog.rivals:
		rivals.append({"id": d.id, "def": d, "population": float(d.start_population), "wealth": 20000.0,
			"culture_total": 0.0, "culture_rate": 0.0, "military": float(d.military),
			"relation": float(PERSONALITY_BASE.get(d.personality, 0.0)), "at_war": false, "war_months": 0,
			"embargo": false, "wonder_target": &"", "wonder_progress": 0.0})


func rival(id: StringName) -> Dictionary:
	for r in rivals:
		if r.id == id:
			return r
	return {}


func rival_name(id: StringName) -> String:
	var r := rival(id)
	return (r.def as RivalDef).city_name if not r.is_empty() else String(id)


# ---------------------------------------------------------------- deals (stored as Modifiers by source)
func _src(r: Dictionary, kind: String) -> String:
	return "%s %s" % [(r.def as RivalDef).city_name, kind]


func has_deal(r: Dictionary, kind: String) -> bool:
	return city.mods.has_source(_src(r, kind))


## Daily price of a contract with this rival (better relations, better prices).
func deal_price(r: Dictionary, kind: String) -> float:
	var base := {"power deal": DEAL_POWER * 1.6, "water deal": DEAL_WATER * 1.1}.get(kind, 0.0) as float
	if (r.def as RivalDef).personality == &"merchant":
		base *= 0.8
	return base * clampf(1.15 - float(r.relation) / 200.0, 0.7, 1.4)


func deal_problem(r: Dictionary) -> String:
	if r.at_war:
		return "At war"
	if r.embargo:
		return "Embargo in place"
	if float(r.relation) < -25.0:
		return "They refuse to trade (relations too low)"
	return ""


## Starts or cancels a trade contract: "power deal", "water deal", "export deal".
func toggle_deal(id: StringName, kind: String) -> String:
	var r := rival(id)
	if r.is_empty():
		return "Unknown city"
	var src := _src(r, kind)
	if city.mods.has_source(src):
		city.mods.remove_source(src)
		r.relation -= 3.0
		changed.emit()
		return ""
	var why := deal_problem(r)
	if why != "":
		return why
	var now := city.clock.day
	match kind:
		"power deal":
			city.mods.add_temporary("electricity_import", DEAL_POWER, DEAL_DAYS, now, src)
			city.mods.add_temporary("daily_cost", deal_price(r, kind), DEAL_DAYS, now, src)
		"water deal":
			city.mods.add_temporary("water_import", DEAL_WATER, DEAL_DAYS, now, src)
			city.mods.add_temporary("daily_cost", deal_price(r, kind), DEAL_DAYS, now, src)
		"export deal":
			var bonus := 1.35 if (r.def as RivalDef).personality == &"merchant" else 1.2
			city.mods.add_temporary("export_price", bonus, DEAL_DAYS, now, src)
	r.relation += 5.0
	changed.emit()
	return ""


func gift(id: StringName, amount: float = 2000.0) -> String:
	var r := rival(id)
	if r.is_empty() or r.at_war:
		return "They won't accept gifts during a war"
	if not city.economy.spend(amount, "diplomacy"):
		return "Not enough money"
	r.relation = minf(float(r.relation) + amount / 200.0, 100.0)
	changed.emit()
	return ""


func research_pact(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty():
		return "Unknown city"
	if float(r.relation) < 20.0 or r.at_war:
		return "Needs relations of 20+"
	if has_deal(r, "research pact"):
		return "Already active"
	if not city.economy.spend(3000.0, "diplomacy"):
		return "Not enough money"
	city.mods.add_temporary("research", 1.25, 180, city.clock.day, _src(r, "research pact"))
	r.relation += 6.0
	changed.emit()
	return ""


func tourism_pact(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty():
		return "Unknown city"
	if float(r.relation) < 10.0 or r.at_war:
		return "Needs relations of 10+"
	if has_deal(r, "open borders"):
		city.mods.remove_source(_src(r, "open borders"))
		changed.emit()
		return ""
	city.mods.add_temporary("tourism", 1.3, DEAL_DAYS, city.clock.day, _src(r, "open borders"))
	r.relation += 4.0
	changed.emit()
	return ""


func _cancel_all(r: Dictionary) -> void:
	for kind in ["power deal", "water deal", "export deal", "research pact", "open borders"]:
		city.mods.remove_source(_src(r, kind))


func toggle_embargo(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty():
		return "Unknown city"
	r.embargo = not r.embargo
	if r.embargo:
		_cancel_all(r)
		r.relation -= 30.0
		r.wealth *= 0.9
	else:
		r.relation += 5.0
	changed.emit()
	return ""


# ---------------------------------------------------------------- war
## Your military strength: Defense Commands, plus police and a small militia.
func player_defense() -> float:
	var d := 10.0
	for b: Building in city.buildings.buildings.values():
		if b.state != Building.State.OPERATING:
			continue
		if b.def.service == &"defense":
			d += b.def.capacity * b.power() * (0.4 + 0.6 * city.population.staffing_of(b))
		elif b.def.service == &"safety":
			d += 3.0 * b.power()
	return d * city.mods.mult("defense")


func declare_war(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty() or r.at_war:
		return "Already at war"
	_start_war(r)
	return ""


func _start_war(r: Dictionary) -> void:
	r.at_war = true
	r.war_months = 0
	r.relation = -100.0
	_cancel_all(r)
	city.notify("WAR: %s and %s are at war!" % [city.city_name, (r.def as RivalDef).city_name], "warning")
	changed.emit()


func propose_peace(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty() or not r.at_war:
		return "Not at war"
	var odds := 0.25 + 0.15 * int(r.war_months) + (0.3 if player_defense() > float(r.military) else 0.0)
	if (r.def as RivalDef).personality == &"warlord":
		odds -= 0.15
	if _rng.randf() < odds:
		_make_peace(r)
		return ""
	r.relation -= 2.0
	return "%s refuses peace for now" % (r.def as RivalDef).city_name


## Peace bought with reparations (always accepted).
func buy_peace(id: StringName) -> String:
	var r := rival(id)
	if r.is_empty() or not r.at_war:
		return "Not at war"
	var price := peace_price(r)
	if not city.economy.spend(price, "diplomacy"):
		return "Not enough money"
	r.wealth += price
	_make_peace(r)
	return ""


func peace_price(r: Dictionary) -> float:
	return roundf(2000.0 + float(r.military) * 60.0)


func _make_peace(r: Dictionary) -> void:
	r.at_war = false
	r.relation = -40.0
	city.notify("Peace signed with %s." % (r.def as RivalDef).city_name, "good")
	changed.emit()


func _battle(r: Dictionary) -> void:
	r.war_months += 1
	var mine := player_defense() * _rng.randf_range(0.7, 1.3)
	var theirs := float(r.military) * _rng.randf_range(0.7, 1.3)
	var name := (r.def as RivalDef).city_name
	city.mods.add_temporary("satisfaction", -4.0, 31, city.clock.day, "war weariness")
	city.economy.spend(player_defense() * 8.0, "military", true)
	if mine >= theirs:
		var loot := 1500.0 + float(r.wealth) * 0.04
		city.economy.earn(loot, "other")
		r.wealth = maxf(float(r.wealth) - loot, 0.0)
		r.military *= 0.8
		war_report.emit("Victory! Your defenders repelled %s and captured %s in supplies." % [name, City.fmt_money(loot)], true)
	else:
		var loss := minf(maxf(city.economy.money, 0.0) * 0.08 + 2000.0, 12000.0)
		city.economy.spend(loss, "military", true)
		var victims: Array = city.buildings.buildings.values().filter(func(b: Building) -> bool:
			return not b.def.unique and not b.def.is_road() and b.def.category != BuildingDef.Category.WONDERS)
		var what := ""
		if not victims.is_empty():
			var v: Building = victims[_rng.randi() % victims.size()]
			what = " and burned down a %s" % v.def.display_name
			city.buildings.demolish(v.uid)
		city.mods.add_temporary("satisfaction", -5.0, 60, city.clock.day, "raid")
		war_report.emit("Defeat. %s raided the city, took %s%s. Build a Defense Command!" % [name, City.fmt_money(loss), what], false)


# ---------------------------------------------------------------- monthly AI
func monthly() -> void:
	var month := city.clock.day / 30
	for r in rivals:
		var d: RivalDef = r.def
		# Growth
		var g := {&"merchant": 0.022, &"warlord": 0.016, &"builder": 0.02}.get(d.personality, 0.02) as float
		if r.embargo:
			g *= 0.6
		r.population = float(r.population) * (1.0 + g * _rng.randf_range(0.6, 1.4))
		r.wealth = float(r.wealth) + float(r.population) * ({&"merchant": 1.6, &"warlord": 0.8, &"builder": 1.0}.get(d.personality, 1.0) as float)
		r.military = float(r.military) + float(r.population) * ({&"merchant": 0.0015, &"warlord": 0.004, &"builder": 0.002}.get(d.personality, 0.003) as float)
		var wonders := city.culture.wonders_of(r.id)
		var wonder_culture := 0.0
		for wid: StringName in city.culture.claimed:
			if city.culture.claimed[wid] == r.id:
				wonder_culture += Catalog.get_building(wid).culture
		r.culture_rate = float(r.population) / 300.0 + wonder_culture + (2.0 if d.personality == &"builder" else 0.0)
		r.culture_total = float(r.culture_total) + float(r.culture_rate) * 30.0
		_wonder_race(r)
		# Relations drift back towards the personality baseline; deals and envy push them.
		var base: float = PERSONALITY_BASE.get(d.personality, 0.0)
		r.relation = lerpf(float(r.relation), base, 0.08)
		for kind in ["power deal", "water deal", "export deal", "open borders"]:
			if has_deal(r, kind):
				r.relation += 1.5
		if d.personality == &"builder" and city.culture.wonders_of(CultureManager.PLAYER) > wonders:
			r.relation -= 2.0
		if d.personality == &"warlord" and player_defense() < float(r.military) * 0.5:
			r.relation -= 2.0
		if r.embargo:
			r.relation -= 3.0
		r.relation = clampf(float(r.relation), -100.0, 100.0)
		if r.at_war:
			_battle(r)
		elif noticed() and float(r.relation) <= -80.0 or (d.personality == &"warlord" and float(r.relation) < -50.0 \
				and float(r.military) > player_defense() * 1.2 and _rng.randf() < 0.3):
			_start_war(r)
		if city.culture.winner == &"" and float(r.culture_total) >= CultureManager.CULTURE_VICTORY:
			city.culture.winner = r.id
			city.culture.culture_victory.emit(r.id)
	if noticed() and month != _last_proposal_month and not city.tutorial_active and _rng.randf() < 0.45:
		_last_proposal_month = month
		_make_proposal()
	changed.emit()


func _wonder_race(r: Dictionary) -> void:
	var d: RivalDef = r.def
	if r.wonder_target == &"" or city.culture.claimed.has(r.wonder_target):
		r.wonder_target = &""
		r.wonder_progress = 0.0
		var options: Array[StringName] = []
		for w in Catalog.in_category(BuildingDef.Category.WONDERS):
			if not city.culture.claimed.has(w.id) and city.clock.day >= rival_wonder_day(w):
				options.append(w.id)
		if options.is_empty() or (d.personality != &"builder" and _rng.randf() < 0.5):
			return
		r.wonder_target = options[_rng.randi() % options.size()]
		var wd := Catalog.get_building(r.wonder_target)
		city.notify("%s has started building the %s." % [d.city_name, wd.display_name], "info")
	var wdef := Catalog.get_building(r.wonder_target)
	var speed := 30.0 / maxf(wdef.build_days * ({&"builder": 2.0, &"merchant": 3.0, &"warlord": 4.0}.get(d.personality, 2.0) as float), 1.0)
	if r.at_war:
		speed *= 0.5
	r.wonder_progress = float(r.wonder_progress) + speed * _rng.randf_range(0.7, 1.2)
	if float(r.wonder_progress) >= 1.0:
		city.culture.rival_completed(r.wonder_target, r.id, d.city_name)
		city.notify("%s completed the %s!" % [d.city_name, wdef.display_name], "warning")
		r.wonder_target = &""
		r.wonder_progress = 0.0


## First day a rival may start this wonder: gives the player a head start on each one.
static func rival_wonder_day(w: BuildingDef) -> int:
	return 150 + int(w.unlock_population * 0.6)


func _make_proposal() -> void:
	var candidates: Array[Dictionary] = []
	for r in rivals:
		if not r.at_war:
			candidates.append(r)
	if candidates.is_empty():
		return
	var r: Dictionary = candidates[_rng.randi() % candidates.size()]
	var d: RivalDef = r.def
	var id: StringName = r.id
	match d.personality:
		&"warlord":
			if player_defense() < float(r.military) * 0.7 and float(r.relation) < 40.0:
				var tribute := roundf(1500.0 + float(r.military) * 25.0)
				proposal.emit("Demand from %s" % d.city_name,
					"%s of %s sends an envoy: \"Your city is weak. Pay %s in tribute, and we shall remain... friends.\"" % [d.leader, d.city_name, City.fmt_money(tribute)],
					[{"label": "Pay the tribute", "detail": "%s now. Relations +15." % City.fmt_money(tribute), "cb": func() -> void:
						if city.economy.spend(tribute, "diplomacy", true):
							r.relation += 15.0},
					{"label": "Refuse", "detail": "Relations -25. They may declare war.", "cb": func() -> void:
						r.relation -= 25.0
						if _rng.randf() < 0.4:
							_start_war(r)}])
				return
		&"builder":
			if float(r.relation) >= 10.0 and not has_deal(r, "research pact"):
				proposal.emit("Proposal from %s" % d.city_name,
					"%s of %s proposes a joint research programme: share scholars for six months." % [d.leader, d.city_name],
					[{"label": "Sign the research pact", "detail": "Pay $3,000: research +25% for 180 days. Relations +6.", "cb": func() -> void:
						var why := research_pact(id)
						if why != "":
							city.notify(why, "error")},
					{"label": "Decline politely", "detail": "Relations -3.", "cb": func() -> void: r.relation -= 3.0}])
				return
	if not has_deal(r, "export deal") and deal_problem(r) == "":
		proposal.emit("Trade offer from %s" % d.city_name,
			"%s offers to buy your surplus food, materials and goods at premium prices." % d.city_name,
			[{"label": "Accept the export contract", "detail": "Exports sell for %d%% more while it lasts." % (35 if d.personality == &"merchant" else 20), "cb": func() -> void:
				toggle_deal(id, "export deal")},
			{"label": "Not now", "detail": "No change.", "cb": func() -> void: pass}])
	elif float(r.relation) > 50.0:
		var gift_amount := roundf(1000.0 + float(r.wealth) * 0.02)
		city.economy.earn(gift_amount, "other")
		city.notify("%s sends a gift of friendship: %s." % [d.city_name, City.fmt_money(gift_amount)], "good")


# ---------------------------------------------------------------- scores
func score_of(pop: float, culture: float, wonders: int, wealth: float) -> int:
	return roundi(pop / 10.0 + culture / 100.0 + wonders * 60.0 + wealth / 2000.0)


func player_score() -> int:
	return score_of(city.population.population, city.culture.culture_total, city.culture.wonders_of(CultureManager.PLAYER), city.economy.money)


func rival_score(r: Dictionary) -> int:
	return score_of(float(r.population), float(r.culture_total), city.culture.wonders_of(r.id), float(r.wealth))


func relation_text(v: float) -> String:
	if v >= 60: return "Allied"
	if v >= 25: return "Friendly"
	if v >= -10: return "Neutral"
	if v >= -50: return "Unfriendly"
	return "Hostile"


func serialize() -> Array:
	var out := []
	for r in rivals:
		out.append({"id": String(r.id), "population": r.population, "wealth": r.wealth, "culture_total": r.culture_total,
			"military": r.military, "relation": r.relation, "at_war": r.at_war, "war_months": r.war_months,
			"embargo": r.embargo, "wonder_target": String(r.wonder_target), "wonder_progress": r.wonder_progress})
	return out


func deserialize(list: Array) -> void:
	for e: Dictionary in list:
		var r := rival(StringName(e.get("id", "")))
		if r.is_empty():
			continue
		for k in ["population", "wealth", "culture_total", "military", "relation", "wonder_progress"]:
			r[k] = float(e.get(k, r[k]))
		r.at_war = bool(e.get("at_war", false))
		r.war_months = int(e.get("war_months", 0))
		r.embargo = bool(e.get("embargo", false))
		r.wonder_target = StringName(e.get("wonder_target", ""))
