class_name RewardsManager
extends Node
## Little rewards that float over buildings (shown by BuildingBubbles):
## - Coins: shops, offices and factories now and then put a coin bubble over their roof.
##   Tap it to collect a bonus on top of the normal taxes.
## - Brain teasers: from time to time a "?" bubble appears over a building. Tap it for a
##   maths problem; a right answer pays a reward.
## - Foundation checks: upgrading a building asks a maths problem first (see InfoPanel).
##   A right answer upgrades it and refunds part of the price.
## It also keeps the maths score (answered, correct, streak).

signal changed

const MAX_COINS := 12
const COIN_CHANCE := 0.035      # per eligible building per day
const FOUNDATION_REFUND := 0.15
const STREAK_BONUS := 0.25      # +25% from 3 right answers in a row

var city: City
var coins: Dictionary = {}      # building uid -> amount
var teaser_uid := -1            # building showing a "?" (or -1)
var _next_teaser := 20
var answered := 0
var correct := 0
var streak := 0
var best_streak := 0
var _rng := RandomNumberGenerator.new()


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 2718
	city.buildings.building_removed.connect(func(b: Building) -> void:
		coins.erase(b.uid)
		if teaser_uid == b.uid:
			teaser_uid = -1
		changed.emit())


## Maths level for a problem right now (0 primary, 1 middle, 2 high school).
func level(building_level: int = 1) -> int:
	return MathProblems.level_for(Game.math_level, city.population.population, building_level)


func new_problem(building_name: String, building_level: int = 1) -> Dictionary:
	var lv := level(building_level)
	var step := clampi(building_level + int(city.population.population / 800.0), 1, 4)
	return MathProblems.make(lv, step, _rng, building_name.to_lower())


func daily() -> void:
	var day := city.clock.day
	# Coins over busy workplaces.
	if coins.size() < MAX_COINS:
		for b: Building in city.buildings.buildings.values():
			if coins.size() >= MAX_COINS:
				break
			if coins.has(b.uid) or b.state != Building.State.OPERATING:
				continue
			if b.def.category not in [BuildingDef.Category.COMMERCIAL, BuildingDef.Category.INDUSTRIAL, BuildingDef.Category.TECH]:
				continue
			if _rng.randf() < COIN_CHANCE:
				var amount := 10.0 * roundf((40.0 + b.def.jobs * b.power() * 3.0 * city.population.productivity_of(b)) / 10.0)
				coins[b.uid] = amount
	# A brain teaser every few weeks.
	if teaser_uid >= 0 and not city.buildings.buildings.has(teaser_uid):
		teaser_uid = -1
	if teaser_uid < 0 and day >= _next_teaser and city.population.population >= 20:
		var candidates: Array = city.buildings.buildings.values().filter(func(b: Building) -> bool:
			return not b.def.is_road() and not b.under_construction())
		if not candidates.is_empty():
			teaser_uid = (candidates[_rng.randi() % candidates.size()] as Building).uid
			city.notify("A brain teaser appeared over the city! Look for the blue ? bubble.", "info")
	changed.emit()


func collect_coin(uid: int) -> float:
	if not coins.has(uid):
		return 0.0
	var amount: float = coins[uid]
	coins.erase(uid)
	city.economy.earn(amount, "other")
	pass
	changed.emit()
	return amount


## Reward for a brain teaser at this level.
func teaser_reward(lv: int) -> float:
	var base: float = [300.0, 600.0, 1000.0][clampi(lv, 0, 2)]
	return roundf(base * (1.0 + city.population.population / 2000.0) / 10.0) * 10.0


## Records an answer; returns the streak multiplier for the reward (1.0 or 1.25).
func record(ok: bool) -> float:
	if ok and city:
		city.xp.add(5, "maths")
	answered += 1
	if ok:
		correct += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
	else:
		streak = 0
	changed.emit()
	return 1.0 + STREAK_BONUS if ok and streak >= 3 else 1.0


func finish_teaser(ok: bool, lv: int) -> float:
	var mult := record(ok)
	teaser_uid = -1
	_next_teaser = city.clock.day + _rng.randi_range(18, 32)
	if not ok:
		changed.emit()
		return 0.0
	var money := teaser_reward(lv) * mult
	city.economy.earn(money, "other")
	changed.emit()
	return money


func serialize() -> Dictionary:
	var c := {}
	for uid: int in coins:
		c[str(uid)] = coins[uid]
	return {"coins": c, "teaser": teaser_uid, "next": _next_teaser, "answered": answered, "correct": correct,
		"streak": streak, "best": best_streak}


## uid_map: building uids in the save -> uids after loading.
func deserialize(d: Dictionary, uid_map: Dictionary = {}) -> void:
	coins.clear()
	var c: Dictionary = d.get("coins", {})
	for k: String in c:
		var uid: int = uid_map.get(int(k), int(k))
		if city.buildings.buildings.has(uid):
			coins[uid] = float(c[k])
	teaser_uid = uid_map.get(int(d.get("teaser", -1)), int(d.get("teaser", -1)))
	if not city.buildings.buildings.has(teaser_uid):
		teaser_uid = -1
	_next_teaser = int(d.get("next", 20))
	answered = int(d.get("answered", 0))
	correct = int(d.get("correct", 0))
	streak = int(d.get("streak", 0))
	best_streak = int(d.get("best", 0))
