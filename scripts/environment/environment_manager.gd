class_name EnvironmentManager
extends Node
## Pollution, green space and waste.
## Pollution is kept on a coarse grid of blocks (4×4 cells). Polluting buildings add to the blocks
## around them, parks clean their surroundings, and unprocessed waste dirties the whole city.

signal updated

const BLOCK := 4

var city: City
var blocks: Vector2i
var _o := Vector2i.ZERO   # grid origin (cells can be negative)
var pollution := PackedFloat32Array()
var green := PackedFloat32Array()
## City-wide numbers for the dashboard.
var air_pollution := 0.0        # average over the city's blocks
var industrial_pollution := 0.0  # total emitted by industry & power
var green_space := 0.0
var waste_produced := 0.0       # tonnes per day
var waste_capacity := 0.0
var waste_unhandled := 0.0      # share 0..1
var quality := 100.0            # 0..100
var _timer := 0
var _homes_pollution := 0.0
var _homes_green := 0.0


func setup(p_city: City) -> void:
	city = p_city
	var size := city.buildings.grid.size
	_o = city.buildings.grid.origin
	blocks = Vector2i(ceili(size.x / float(BLOCK)), ceili(size.y / float(BLOCK)))
	pollution.resize(blocks.x * blocks.y)
	green.resize(blocks.x * blocks.y)


func daily() -> void:
	_compute_waste()
	_timer -= 1
	if _timer > 0:
		return
	_timer = 3
	pollution.fill(0.0)
	green.fill(0.0)
	industrial_pollution = 0.0
	green_space = 0.0
	var pmod := city.mods.mult("pollution")
	for b: Building in city.buildings.buildings.values():
		var c := (Vector2(b.origin - _o) + Vector2(b.area()) * 0.5) / BLOCK
		if b.def.pollution > 0.0:
			var working := b.state == Building.State.OPERATING
			var p := b.def.pollution * b.power() * (1.0 if working else 0.15)
			if b.def.category == BuildingDef.Category.INDUSTRIAL or b.def.category == BuildingDef.Category.UTILITIES:
				p *= pmod
			industrial_pollution += p
			_splat(pollution, c, p, 3.5)
		if b.def.green > 0.0:
			green_space += b.def.green
			_splat(green, c, b.def.green, 2.5)
	green_space += city.mods.add("green")
	# Parks absorb pollution nearby; unprocessed waste adds smell everywhere.
	var waste_p := waste_unhandled * 3.0
	var sum := 0.0
	for i in pollution.size():
		pollution[i] = maxf(pollution[i] - green[i] * 0.6 + waste_p, 0.0)
		sum += pollution[i]
	air_pollution = sum / pollution.size()
	# Pollution & green where people live (weighted by residents).
	var hp := 0.0
	var hg := 0.0
	var hw := 0.0
	for b: Building in city.buildings.buildings.values():
		if b.def.housing <= 0:
			continue
		var idx := _index((Vector2(b.origin - _o) + Vector2(b.area()) * 0.5) / BLOCK)
		var w := float(b.def.housing) * b.power()
		hp += pollution[idx] * w
		hg += green[idx] * w
		hw += w
	_homes_pollution = hp / hw if hw > 0.0 else 0.0
	_homes_green = hg / hw if hw > 0.0 else 0.0
	quality = clampf(100.0 - _homes_pollution * 6.0 - waste_unhandled * 30.0 + minf(_homes_green, 5.0) * 2.0, 0.0, 100.0)
	updated.emit()


func _compute_waste() -> void:
	var pop := city.population.population
	waste_produced = pop * 0.05 + float(city.population.jobs_by_category.get("Commercial", 0)) * 0.02 \
		+ float(city.population.jobs_by_category.get("Industrial", 0)) * 0.05
	waste_capacity = 0.0
	for b: Building in city.buildings.buildings.values():
		if b.def.service == &"waste" and b.state == Building.State.OPERATING:
			waste_capacity += b.def.capacity / 30.0 * (0.5 + 0.5 * city.population.staffing_of(b))
	# A small town can handle a little waste informally.
	var handled := waste_capacity + 4.0
	waste_unhandled = clampf((waste_produced - handled) / maxf(waste_produced, 1.0), 0.0, 1.0)


func _index(block: Vector2) -> int:
	var x := clampi(int(block.x), 0, blocks.x - 1)
	var y := clampi(int(block.y), 0, blocks.y - 1)
	return y * blocks.x + x


func _splat(field: PackedFloat32Array, center: Vector2, amount: float, radius: float) -> void:
	var r := ceili(radius)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var p := center + Vector2(dx, dy)
			if p.x < 0 or p.y < 0 or p.x >= blocks.x or p.y >= blocks.y:
				continue
			var d := Vector2(dx, dy).length()
			if d > radius:
				continue
			field[_index(p)] += amount / (1.0 + d * d * 0.35)


func pollution_at_cell(cell: Vector2i) -> float:
	return pollution[_index(Vector2(cell - _o) / BLOCK)]


func pollution_at_homes() -> float:
	return _homes_pollution


## Satisfaction points from greenery near homes (max +10).
func green_bonus() -> float:
	return minf(_homes_green * 2.0, 10.0)
