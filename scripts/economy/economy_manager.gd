class_name EconomyManager
extends Node
## City budget. Taxes and exports come in every day; maintenance, imports and loan repayments go out.
## Every number in the finance dashboard comes from these ledgers.
##
## Monthly tax per resident = RES_BASE × rate; per commercial / industrial worker = COM/IND_BASE × rate,
## scaled by how well shops are supplied, events and research.

signal money_changed(money: float)
signal month_closed(report: Dictionary)
signal bankrupt

const START_MONEY := 40000.0
const RES_BASE := 42.0
const COM_BASE := 70.0
const IND_BASE := 55.0
const LOAN_AMOUNT := 20000.0
const LOAN_MONTHS := 24
const LOAN_PAYMENT := 980.0
const MAX_LOANS := 3
const BANKRUPT_LIMIT := -25000.0

var city: City
var money := START_MONEY
var tax := {"residential": 0.09, "commercial": 0.09, "industrial": 0.09}
var auto_import := true
var loans: Array[Dictionary] = []   # {months_left}
## Ledger of the running month: income / expense category -> amount.
var month_income: Dictionary = {}
var month_expense: Dictionary = {}
## Closed months (newest last), max 12.
var history: Array[Dictionary] = []
var months_in_debt := 0


func setup(p_city: City) -> void:
	city = p_city
	_reset_month()


func _reset_month() -> void:
	month_income = {"Residential tax": 0.0, "Commercial tax": 0.0, "Industrial tax": 0.0, "Exports": 0.0, "Tourism": 0.0, "Other": 0.0}
	month_expense = {"Maintenance": 0.0, "Construction": 0.0, "Imports": 0.0, "Loans": 0.0, "Research": 0.0, "Events": 0.0, "Diplomacy": 0.0, "Military": 0.0}


func can_afford(amount: float) -> bool:
	return money >= amount


## Pays `amount` if there is enough money. `kind`: construction, imports, research, events, maintenance, loans.
func spend(amount: float, kind: String, allow_debt: bool = false) -> bool:
	if amount <= 0.0:
		return true
	if money < amount and not allow_debt:
		return false
	money -= amount
	var key := kind.capitalize()
	month_expense[key] = float(month_expense.get(key, 0.0)) + amount
	money_changed.emit(money)
	return true


func earn(amount: float, kind: String) -> void:
	if amount <= 0.0:
		return
	money += amount
	var key: String = {"exports": "Exports", "residential": "Residential tax", "commercial": "Commercial tax",
		"industrial": "Industrial tax", "tourism": "Tourism"}.get(kind, "Other")
	month_income[key] = float(month_income.get(key, 0.0)) + amount
	money_changed.emit(money)


## Monthly income estimate (used by the HUD and dashboard).
func income_rates() -> Dictionary:
	var pop := city.population
	var com_workers := 0.0
	var ind_workers := 0.0
	var tech_workers := 0.0
	for b: Building in city.buildings.buildings.values():
		if b.def.jobs <= 0 or b.state != Building.State.OPERATING:
			continue
		if b.def.category == BuildingDef.Category.COMMERCIAL:
			com_workers += b.def.jobs * b.level * pop.productivity_of(b)
		elif b.def.category == BuildingDef.Category.INDUSTRIAL:
			ind_workers += b.def.jobs * b.level * pop.productivity_of(b)
		elif b.def.category == BuildingDef.Category.TECH:
			# Tech pays well: taxed like offices, ×2.2 per worker (data centres even more per job).
			tech_workers += b.def.jobs * b.level * pop.productivity_of(b) * (2.2 if b.def.jobs >= 15 else 4.0)
	var shops := clampf(city.resources.goods_ratio * 0.6 + 0.4, 0.0, 1.0)
	var com_tax_drag := clampf(1.0 - maxf(tax["commercial"] - 0.09, 0.0) * 3.0, 0.3, 1.0)
	return {
		"residential": pop.population * RES_BASE * tax["residential"],
		"commercial": (com_workers * shops + tech_workers) * COM_BASE * tax["commercial"] * com_tax_drag * city.mods.mult("commercial_income"),
		"industrial": ind_workers * IND_BASE * tax["industrial"] * city.mods.mult("industrial_income"),
	}


func maintenance_rate() -> float:
	var total := 0.0
	for b: Building in city.buildings.buildings.values():
		if b.private:
			continue
		var m := float(b.def.maintenance * b.level)
		if b.def.is_road():
			m *= city.mods.mult("road_maintenance")
		total += m
	return total * city.mods.mult("maintenance")


## One day: 1/30 of the monthly rates, plus daily event costs.
func daily() -> void:
	var rates := income_rates()
	for k: String in rates:
		earn(float(rates[k]) / 30.0, k)
	spend(maintenance_rate() / 30.0, "maintenance", true)
	var dc := city.mods.add("daily_cost")
	if dc > 0.0:
		spend(dc, "events", true)


func close_month() -> void:
	for l in loans:
		spend(LOAN_PAYMENT, "loans", true)
		l.months_left = int(l.months_left) - 1
	loans = loans.filter(func(l: Dictionary) -> bool: return int(l.months_left) > 0)
	var inc := 0.0
	var exp := 0.0
	for k: String in month_income:
		inc += float(month_income[k])
	for k: String in month_expense:
		exp += float(month_expense[k])
	var report := {"income": month_income.duplicate(), "expense": month_expense.duplicate(),
		"total_income": inc, "total_expense": exp, "net": inc - exp, "money": money, "date": city.clock.date_text()}
	history.append(report)
	if history.size() > 12:
		history.pop_front()
	months_in_debt = months_in_debt + 1 if money < 0 else 0
	_reset_month()
	month_closed.emit(report)
	if money < BANKRUPT_LIMIT or months_in_debt >= 6:
		bankrupt.emit()


func set_tax(kind: String, rate: float) -> void:
	tax[kind] = clampf(rate, 0.0, 0.25)


func take_loan() -> bool:
	if loans.size() >= MAX_LOANS:
		return false
	loans.append({"months_left": LOAN_MONTHS})
	money += LOAN_AMOUNT
	month_income["Other"] = float(month_income.get("Other", 0.0)) + LOAN_AMOUNT
	money_changed.emit(money)
	return true


func serialize() -> Dictionary:
	return {"money": money, "tax": tax.duplicate(), "auto_import": auto_import, "loans": loans.duplicate(true),
		"history": history.duplicate(true), "months_in_debt": months_in_debt,
		"month_income": month_income.duplicate(), "month_expense": month_expense.duplicate()}


func deserialize(d: Dictionary) -> void:
	money = float(d.get("money", START_MONEY))
	var t: Dictionary = d.get("tax", {})
	for k: String in tax:
		tax[k] = clampf(float(t.get(k, 0.09)), 0.0, 0.25)
	auto_import = bool(d.get("auto_import", true))
	loans.clear()
	for l: Dictionary in d.get("loans", []):
		loans.append({"months_left": int(l.get("months_left", 0))})
	history.clear()
	for h: Dictionary in d.get("history", []):
		history.append(h)
	months_in_debt = int(d.get("months_in_debt", 0))
	if d.has("month_income"):
		month_income = d.month_income
		month_expense = d.month_expense
