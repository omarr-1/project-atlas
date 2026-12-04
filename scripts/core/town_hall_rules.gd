class_name TownHallRules
extends RefCounted
## Clash-style progression: the Town Hall's level decides what you may build, how many of each
## building, and how far buildings can be upgraded. Upgrading the Town Hall unlocks the next tier.

const MAX_TH := 8
const MAX_LEVEL := 10

## Town Hall upgrade price and time (game seconds; one second = one in-game day at normal speed).
const TH_COST := [0, 0, 5000, 12000, 25000, 45000, 75000, 120000, 180000]
const TH_TIME := [0, 0, 60, 120, 240, 420, 600, 900, 1200]

## Buildings that must be available from the start (the basics), whatever they cost.
const STARTERS := {&"house_small": 1, &"corner_shop": 1, &"farm": 1, &"water_pump": 1, &"water_tower": 1,
	&"wind_turbine": 1, &"pocket_park": 1, &"workshop": 1, &"builder_hut": 1, &"town_hall": 1, &"road": 1,
	&"coal_plant": 2, &"clinic": 2, &"landfill": 2, &"treasury": 2, &"space_center": 8}


## Town Hall level needed to build `def`.
static func required(def: BuildingDef) -> int:
	if STARTERS.has(def.id):
		return int(STARTERS[def.id])
	var by_pop := _tier(def.unlock_population, [0, 60, 150, 350, 700, 1200])
	var by_cost := _tier(def.build_cost, [1000, 2600, 5000, 8000, 12000, 20000])
	var th := maxi(by_pop, by_cost)
	if def.category == BuildingDef.Category.WONDERS:
		th = maxi(th, 4)
	return clampi(th, 1, MAX_TH)


## 1 + how many thresholds `v` is above (1..7).
static func _tier(v: int, limits: Array) -> int:
	var t := 1
	for l: int in limits:
		if v > l:
			t += 1
	return t


## Highest level a building may reach at this Town Hall level.
static func max_level(def: BuildingDef, th: int) -> int:
	if def.is_road():
		return 2
	if def.id == &"town_hall":
		return MAX_TH
	if def.category == BuildingDef.Category.WONDERS:
		return 1
	return clampi(th + 2, 2, MAX_LEVEL)


## How many of this building you may own at this Town Hall level (-1 = no limit).
static func max_count(def: BuildingDef, th: int) -> int:
	if def.is_road():
		return -1
	if def.unique or def.id == &"town_hall" or def.category == BuildingDef.Category.WONDERS:
		return 1
	match def.id:
		&"builder_hut":
			return clampi(th / 2 + 1, 1, 3)   # 2 free builders + up to 3 huts = 5
		&"treasury":
			return clampi((th + 1) / 2, 1, 4)
	match def.category:
		BuildingDef.Category.RESIDENTIAL:
			return 4 + 3 * th
		BuildingDef.Category.COMMERCIAL, BuildingDef.Category.INDUSTRIAL, BuildingDef.Category.TECH:
			return 2 + th
		BuildingDef.Category.UTILITIES:
			return 1 + (th + 1) / 2
		BuildingDef.Category.SERVICES:
			return 1 + th / 3
		BuildingDef.Category.PARKS:
			return 2 + th
	return -1


## Seconds of builder work to construct `def`.
static func build_time(def: BuildingDef) -> float:
	if def.is_road():
		return 0.0
	return clampf(def.build_cost / 25.0, 5.0, 240.0)


## Price and builder time to take a building from `level` to `level + 1`.
static func upgrade_cost(def: BuildingDef, level: int) -> int:
	if def.id == &"town_hall":
		return TH_COST[clampi(level + 1, 0, MAX_TH)]
	return int(roundf(maxf(def.build_cost, 300.0) * 0.55 * pow(level, 1.4) / 10.0) * 10.0)


static func upgrade_time(def: BuildingDef, level: int) -> float:
	if def.id == &"town_hall":
		return float(TH_TIME[clampi(level + 1, 0, MAX_TH)])
	return roundf(maxf(build_time(def), 8.0) * (0.8 + 0.5 * pow(level, 1.4)))


## "1:05" / "12s" style countdown.
static func time_text(seconds: float) -> String:
	var s := ceili(maxf(seconds, 0.0))
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%d:%02d" % [s / 60, s % 60]
	return "%dh %02dm" % [s / 3600, (s % 3600) / 60]
