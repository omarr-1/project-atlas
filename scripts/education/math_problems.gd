class_name MathProblems
extends RefCounted
## Builder's maths: word problems about foundations, materials and the city, in three levels.
##   0 Primary school  — add, subtract, multiply, share, rectangle area and perimeter
##   1 Middle school   — slab volume, L-shaped area, percentages, equations, units, ratios
##   2 High school     — cylinders, concrete mass, loads, Pythagoras, slopes (trig), growth
## Inside a level the numbers grow with `step` (building level / city size), so the same
## level gets harder as the city grows.
##
## A problem is a Dictionary:
##   question, answer (float), unit, choices (Array[String], 4 options), correct (index),
##   hint (the formula), explanation (worked solution), topic, sketch ({type, labels...} for the drawing)

const LEVEL_NAMES := ["Primary school", "Middle school", "High school"]
const CONCRETE_DENSITY := 2.4   # tonnes per m³


static func level_for(setting: int, population: float, building_level: int) -> int:
	if setting <= 2:
		return setting
	# "Grows with the city": start easy, get harder.
	if population < 250 and building_level <= 1:
		return 0
	if population < 1500:
		return 1
	return 2


static func make(level: int, step: int, rng: RandomNumberGenerator, building_name: String = "building") -> Dictionary:
	step = clampi(step, 1, 4)
	var name := building_name
	var pool: Array[Callable] = []
	match clampi(level, 0, 2):
		0:
			pool = [_bricks, _cost_sum, _rect_area, _perimeter, _share, _budget_left]
		1:
			pool = [_slab_volume, _l_area, _discount, _equation, _units, _mix_ratio]
		2:
			pool = [_pillars, _concrete_mass, _load, _pythagoras, _slope, _growth]
	var p: Dictionary = pool[rng.randi() % pool.size()].call(rng, step, name)
	p["level"] = level
	_finish(p, rng)
	return p


# ---------------------------------------------------------------- level 0
static func _bricks(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var rows := rng.randi_range(3, 6 + step * 2)
	var per := rng.randi_range(4, 8 + step * 2)
	return {"topic": "Multiplication",
		"question": "The %s's foundation wall has %d rows of bricks with %d bricks in each row. How many bricks is that?" % [name, rows, per],
		"answer": rows * per, "unit": "bricks", "wrong": [rows + per, rows * per + rows, rows * (per + 1) + per],
		"hint": "rows × bricks in each row",
		"explanation": "%d rows × %d bricks = %d bricks." % [rows, per, rows * per],
		"sketch": {"type": "bricks", "rows": rows, "cols": per}}


static func _cost_sum(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var a := rng.randi_range(2, 20 + step * 10) * 10
	var b := rng.randi_range(2, 20 + step * 10) * 10
	var c := rng.randi_range(1, 10) * 10
	return {"topic": "Addition",
		"question": "Concrete costs $%d, steel bars cost $%d and the bricks cost $%d. What does the foundation cost in total?" % [a, b, c],
		"answer": a + b + c, "unit": "$", "wrong": [a + b, a + b + c + 10, a + b - c],
		"hint": "Add all three prices together.",
		"explanation": "$%d + $%d + $%d = $%d." % [a, b, c, a + b + c],
		"sketch": {"type": "none"}}


static func _rect_area(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var l := rng.randi_range(3, 6 + step * 3)
	var w := rng.randi_range(2, 4 + step * 2)
	return {"topic": "Area",
		"question": "The %s needs a rectangular foundation %d m long and %d m wide. What is its area?" % [name, l, w],
		"answer": l * w, "unit": "m²", "wrong": [2 * (l + w), l + w, l * w + l],
		"hint": "Area of a rectangle = length × width",
		"explanation": "%d m × %d m = %d m²." % [l, w, l * w],
		"sketch": {"type": "rect", "l": "%d m" % l, "w": "%d m" % w}}


static func _perimeter(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var l := rng.randi_range(4, 8 + step * 3)
	var w := rng.randi_range(3, 5 + step * 2)
	return {"topic": "Perimeter",
		"question": "A safety fence goes all the way around the %s's building site, %d m long and %d m wide. How many metres of fence are needed?" % [name, l, w],
		"answer": 2 * (l + w), "unit": "m", "wrong": [l * w, l + w, 2 * l + w],
		"hint": "Perimeter = 2 × (length + width)",
		"explanation": "2 × (%d + %d) = 2 × %d = %d m." % [l, w, l + w, 2 * (l + w)],
		"sketch": {"type": "rect", "l": "%d m" % l, "w": "%d m" % w, "fence": true}}


static func _share(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var teams := rng.randi_range(2, 4 + step)
	var each := rng.randi_range(3, 6 + step * 2)
	var total := teams * each
	return {"topic": "Division",
		"question": "%d workers are split into %d equal teams to dig the %s's foundation. How many workers are in each team?" % [total, teams, name],
		"answer": each, "unit": "workers", "wrong": [each + 1, total - teams, each - 1 if each > 1 else each + 2],
		"hint": "Share equally: total ÷ number of teams",
		"explanation": "%d ÷ %d = %d workers in each team." % [total, teams, each],
		"sketch": {"type": "none"}}


static func _budget_left(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var have := rng.randi_range(5, 10 + step * 5) * 100
	var spend := rng.randi_range(1, have / 100 - 1) * 100 + rng.randi_range(0, 9) * 10
	return {"topic": "Subtraction",
		"question": "The site manager has $%d and buys materials for $%d. How much money is left?" % [have, spend],
		"answer": have - spend, "unit": "$", "wrong": [have + spend, have - spend + 100, have - spend - 10],
		"hint": "What you have − what you spend",
		"explanation": "$%d − $%d = $%d." % [have, spend, have - spend],
		"sketch": {"type": "none"}}


# ---------------------------------------------------------------- level 1
static func _slab_volume(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var l := rng.randi_range(4, 8 + step * 3)
	var w := rng.randi_range(3, 5 + step * 2)
	var d: float = [0.2, 0.25, 0.4, 0.5][rng.randi() % 4]
	var v := l * w * d
	return {"topic": "Volume",
		"question": "The %s's foundation slab is %d m × %d m and %s m deep. How much concrete is needed?" % [name, l, w, _f(d)],
		"answer": v, "unit": "m³", "wrong": [l * w, 2.0 * (l + w) * d, v * 10.0],
		"hint": "Volume = length × width × depth",
		"explanation": "%d × %d × %s = %s m³ of concrete." % [l, w, _f(d), _f(v)],
		"sketch": {"type": "slab", "l": "%d m" % l, "w": "%d m" % w, "d": "%s m" % _f(d)}}


static func _l_area(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var L := rng.randi_range(8, 12 + step * 3)
	var W := rng.randi_range(6, 8 + step * 2)
	var a := rng.randi_range(2, L / 2)
	var b := rng.randi_range(2, W / 2)
	var area := L * W - a * b
	return {"topic": "Composite area",
		"question": "The %s has an L-shaped foundation: a %d m × %d m rectangle with a %d m × %d m corner cut out. What is its area?" % [name, L, W, a, b],
		"answer": area, "unit": "m²", "wrong": [L * W, L * W + a * b, L * W - a - b],
		"hint": "Big rectangle − the missing corner",
		"explanation": "%d × %d − %d × %d = %d − %d = %d m²." % [L, W, a, b, L * W, a * b, area],
		"sketch": {"type": "lshape", "l": "%d m" % L, "w": "%d m" % W, "a": "%d m" % a, "b": "%d m" % b}}


static func _discount(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var price := rng.randi_range(4, 12 + step * 6) * 100
	var pct: int = [10, 15, 20, 25, 30][rng.randi() % 5]
	var res := price * (100 - pct) / 100.0
	return {"topic": "Percentages",
		"question": "Steel for the %s costs $%d, but the supplier gives a %d%% discount. What is the new price?" % [name, price, pct],
		"answer": res, "unit": "$", "wrong": [price * pct / 100.0, price - pct, price * (100 + pct) / 100.0],
		"hint": "New price = price × (100 − discount) ÷ 100",
		"explanation": "%d%% of $%d is $%s, so $%d − $%s = $%s." % [pct, price, _f(price * pct / 100.0), price, _f(price * pct / 100.0), _f(res)],
		"sketch": {"type": "none"}}


static func _equation(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var per := rng.randi_range(2, 4 + step)
	var x := rng.randi_range(3, 8 + step * 3)
	var extra := rng.randi_range(2, 12)
	var total := per * x + extra
	return {"topic": "Equations",
		"question": "Each pillar of the %s needs %d bags of cement, and the slab needs %d bags more. %d bags were used. How many pillars are there? (%dx + %d = %d)" % [name, per, extra, total, per, extra, total],
		"answer": x, "unit": "pillars", "wrong": [(total + extra) / per, total / per, x + 1],
		"hint": "Take away the extra bags, then divide by the bags per pillar.",
		"explanation": "%dx = %d − %d = %d, so x = %d ÷ %d = %d pillars." % [per, total, extra, total - extra, total - extra, per, x],
		"sketch": {"type": "none"}}


static func _units(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	if rng.randf() < 0.5:
		var cm := rng.randi_range(12, 60 + step * 40) * 5
		return {"topic": "Units",
			"question": "The plans say the %s's footing is %d cm deep. How many metres is that?" % [name, cm],
			"answer": cm / 100.0, "unit": "m", "wrong": [cm / 10.0, cm / 1000.0, float(cm)],
			"hint": "100 cm = 1 m, so divide by 100.",
			"explanation": "%d ÷ 100 = %s m." % [cm, _f(cm / 100.0)],
			"sketch": {"type": "none"}}
	var t := rng.randi_range(2, 6 + step * 4) * 500
	return {"topic": "Units",
		"question": "A truck delivers %d kg of gravel for the %s. How many tonnes is that?" % [t, name],
		"answer": t / 1000.0, "unit": "t", "wrong": [t / 100.0, t / 10.0, t / 10000.0],
		"hint": "1 tonne = 1000 kg",
		"explanation": "%d ÷ 1000 = %s t." % [t, _f(t / 1000.0)],
		"sketch": {"type": "none"}}


static func _mix_ratio(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var parts := [[1, 2, 3], [1, 2, 4], [1, 3, 3]][rng.randi() % 3] as Array
	var sum := int(parts[0]) + int(parts[1]) + int(parts[2])
	var total := sum * rng.randi_range(1, 3 + step)
	var sand := total * int(parts[1]) / float(sum)
	return {"topic": "Ratios",
		"question": "Concrete is mixed cement : sand : gravel = %d : %d : %d. For %d m³ of mix, how much sand is needed?" % [parts[0], parts[1], parts[2], total],
		"answer": sand, "unit": "m³", "wrong": [float(total) / 3.0, float(parts[1]), total * int(parts[0]) / float(sum)],
		"hint": "Total parts = %d. Sand is %d of them." % [sum, parts[1]],
		"explanation": "%d parts in total; sand = %d ÷ %d × %d = %s m³." % [sum, parts[1], sum, total, _f(sand)],
		"sketch": {"type": "none"}}


# ---------------------------------------------------------------- level 2
static func _pillars(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var n := rng.randi_range(4, 6 + step * 2)
	var r: float = [0.2, 0.25, 0.3, 0.4][rng.randi() % 4]
	var h := rng.randi_range(2, 4 + step)
	var v := n * PI * r * r * h
	return {"topic": "Cylinder volume",
		"question": "The %s stands on %d round concrete pillars, each with radius %s m and height %d m. What volume of concrete do they need? (round to 1 decimal)" % [name, n, _f(r), h],
		"answer": snappedf(v, 0.1), "unit": "m³", "wrong": [snappedf(n * PI * r * h, 0.1), snappedf(n * PI * 4.0 * r * r * h, 0.1), snappedf(PI * r * r * h, 0.1)],
		"hint": "Volume of a cylinder = π × r² × h, then × number of pillars",
		"explanation": "One pillar: π × %s² × %d = %s m³; × %d pillars = %s m³." % [_f(r), h, _f(snappedf(PI * r * r * h, 0.01)), n, _f(snappedf(v, 0.1))],
		"sketch": {"type": "cylinder", "r": "r = %s m" % _f(r), "h": "%d m" % h, "n": n}}


static func _concrete_mass(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var l := rng.randi_range(5, 8 + step * 3)
	var w := rng.randi_range(4, 6 + step * 2)
	var d: float = [0.25, 0.5][rng.randi() % 2]
	var v := l * w * d
	var m := v * CONCRETE_DENSITY
	return {"topic": "Density",
		"question": "The %s's slab is %d m × %d m × %s m. Concrete weighs 2.4 tonnes per m³. How heavy is the slab?" % [name, l, w, _f(d), ],
		"answer": snappedf(m, 0.1), "unit": "t", "wrong": [snappedf(v, 0.1), snappedf(v * 24.0, 0.1), snappedf(l * w * CONCRETE_DENSITY, 0.1)],
		"hint": "mass = volume × density",
		"explanation": "Volume = %d × %d × %s = %s m³; mass = %s × 2.4 = %s t." % [l, w, _f(d), _f(v), _f(v), _f(snappedf(m, 0.1))],
		"sketch": {"type": "slab", "l": "%d m" % l, "w": "%d m" % w, "d": "%s m" % _f(d)}}


static func _load(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var n: int = [4, 6, 8, 10, 12][rng.randi() % 5]
	var per := rng.randi_range(20, 40 + step * 20)
	var mass := per * n * 2 / 3   # chosen so the answer is whole
	var need := mass * 1.5 / n
	return {"topic": "Loads",
		"question": "The %s weighs %d tonnes and rests on %d equal pillars. Engineers add a safety factor of 1.5. What load must each pillar carry?" % [name, mass, n],
		"answer": snappedf(need, 0.1), "unit": "t", "wrong": [snappedf(float(mass) / n, 0.1), snappedf(mass * 1.5, 0.1), snappedf(float(mass) / n + 1.5, 0.1)],
		"hint": "load per pillar = weight × safety factor ÷ number of pillars",
		"explanation": "%d × 1.5 = %s t; ÷ %d pillars = %s t each." % [mass, _f(mass * 1.5), n, _f(snappedf(need, 0.1))],
		"sketch": {"type": "none"}}


static func _pythagoras(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var t: Array = [[3, 4, 5], [5, 12, 13], [8, 15, 17], [6, 8, 10], [7, 24, 25]][rng.randi() % 5]
	var k := rng.randi_range(1, step)
	var a: int = t[0] * k
	var b: int = t[1] * k
	var c: int = t[2] * k
	return {"topic": "Pythagoras",
		"question": "A steel brace runs diagonally across a wall of the %s that is %d m high and %d m wide. How long is the brace?" % [name, a, b],
		"answer": c, "unit": "m", "wrong": [a + b, a * a + b * b, absi(b - a) + c / 2],
		"hint": "c² = a² + b²",
		"explanation": "√(%d² + %d²) = √(%d + %d) = √%d = %d m." % [a, b, a * a, b * b, a * a + b * b, c],
		"sketch": {"type": "triangle", "a": "%d m" % a, "b": "%d m" % b}}


static func _slope(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var d := rng.randi_range(8, 14 + step * 4)
	var h := rng.randi_range(1, maxi(2, d / 4))
	var ang := rad_to_deg(atan(float(h) / d))
	return {"topic": "Trigonometry",
		"question": "A ramp to the %s's garage rises %d m over a horizontal distance of %d m. What is its angle to the ground? (nearest degree)" % [name, h, d],
		"answer": roundf(ang), "unit": "°", "wrong": [roundf(rad_to_deg(asin(clampf(float(h) / d, 0.0, 1.0)))) + 1.0, roundf(float(h) / d * 100.0), roundf(90.0 - ang)],
		"hint": "tan(angle) = rise ÷ run",
		"explanation": "tan⁻¹(%d ÷ %d) = tan⁻¹(%s) ≈ %d°." % [h, d, _f(snappedf(float(h) / d, 0.001)), roundi(ang)],
		"sketch": {"type": "ramp", "a": "%d m" % h, "b": "%d m" % d}}


static func _growth(rng: RandomNumberGenerator, step: int, name: String) -> Dictionary:
	var p := rng.randi_range(4, 10 + step * 4) * 100
	var pct: int = [5, 10, 20][rng.randi() % 3]
	var res := roundf(p * pow(1.0 + pct / 100.0, 2.0))
	return {"topic": "Growth",
		"question": "A district has %d residents and grows by %d%% every year. How many residents will it have after 2 years?" % [p, pct],
		"answer": res, "unit": "people", "wrong": [roundf(p * (1.0 + 2.0 * pct / 100.0)) + (1.0 if pct == 5 else 0.0), roundf(p * pct / 100.0 * 2.0), roundf(p * (1.0 + pct / 100.0))],
		"hint": "Multiply by (1 + rate) once for each year.",
		"explanation": "%d × %s × %s = %d people." % [p, _f(1.0 + pct / 100.0), _f(1.0 + pct / 100.0), int(res)],
		"sketch": {"type": "none"}}


# ---------------------------------------------------------------- helpers
## Builds four distinct answer choices (the right one at a random place).
static func _finish(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var ans := float(p.answer)
	var shown: Array[String] = [_fmt(ans, p.unit)]
	for w in (p.wrong as Array):
		var s := _fmt(float(w), p.unit)
		if float(w) >= 0.0 and not shown.has(s):
			shown.append(s)
	var k := 1
	while shown.size() < 4:
		var alt := ans + k * maxf(1.0, absf(ans) * 0.1) * (1.0 if k % 2 == 1 else -1.0)
		var s := _fmt(snappedf(alt, 0.1) if absf(alt - roundf(alt)) > 0.01 else roundf(alt), p.unit)
		if alt >= 0.0 and not shown.has(s):
			shown.append(s)
		k += 1
	shown.resize(4)
	var order := [0, 1, 2, 3]
	order.shuffle()
	var choices: Array[String] = []
	for i in order:
		choices.append(shown[i])
	p["choices"] = choices
	p["correct"] = order.find(0)
	p.erase("wrong")


static func _fmt(v: float, unit: String) -> String:
	var s := _f(v)
	if unit == "$":
		return "$" + s
	if unit == "°":
		return s + "°"
	return "%s %s" % [s, unit]


## 1250 → "1,250", 2.5 → "2.5", 0.25 → "0.25"
static func _f(v: float) -> String:
	if absf(v - roundf(v)) < 0.0005:
		var n := int(roundf(v))
		var digits := str(absi(n))
		var out := ""
		while digits.length() > 3:
			out = "," + digits.substr(digits.length() - 3) + out
			digits = digits.substr(0, digits.length() - 3)
		return ("-" if n < 0 else "") + digits + out
	var s := "%.2f" % v
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	return s
