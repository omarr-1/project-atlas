class_name ZoningManager
extends Node
## Zoning: the player paints land for a purpose; private developers then build on it by themselves
## when there is demand, road access and utilities. Residential / Commercial / Industrial zones grow
## buildings; Public and Green zones reserve land (developers keep away).
## New zone types = one more entry in ZONES.

signal zones_changed

enum Zone { NONE, RESIDENTIAL, COMMERCIAL, INDUSTRIAL, PUBLIC, GREEN }

const ZONES := {
	Zone.RESIDENTIAL: {"name": "Residential zone", "color": Color(0.35, 0.9, 0.4), "category": BuildingDef.Category.RESIDENTIAL, "demand": "residential"},
	Zone.COMMERCIAL: {"name": "Commercial zone", "color": Color(0.3, 0.6, 1.0), "category": BuildingDef.Category.COMMERCIAL, "demand": "commercial"},
	Zone.INDUSTRIAL: {"name": "Industrial zone", "color": Color(1.0, 0.75, 0.25), "category": BuildingDef.Category.INDUSTRIAL, "demand": "industrial"},
	Zone.PUBLIC: {"name": "Public services zone", "color": Color(0.8, 0.5, 1.0), "category": -1, "demand": ""},
	Zone.GREEN: {"name": "Green zone", "color": Color(0.2, 0.75, 0.5), "category": -1, "demand": ""},
}
const COST_PER_CELL := 5

var city: City
var zones: Dictionary = {}   # Vector2i -> Zone
var _timer := 0
var _rng := RandomNumberGenerator.new()


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 12345


## Can this cell be zoned? (owned land, not water, no building on it)
func can_zone(cell: Vector2i) -> bool:
	var g := city.buildings.grid
	return g.in_map(cell) and g.is_owned(cell) and g.get_type(cell) == CityGrid.CellType.LAND


## Paints (or clears with Zone.NONE) a set of cells. Returns how many cells changed.
func paint(cells: Array[Vector2i], zone: Zone) -> int:
	var changed := 0
	for c in cells:
		if not can_zone(c):
			continue
		if zone == Zone.NONE:
			if zones.erase(c):
				changed += 1
		elif zones.get(c, Zone.NONE) != zone:
			zones[c] = zone
			changed += 1
	if changed > 0:
		zones_changed.emit()
	return changed


func zone_at(cell: Vector2i) -> Zone:
	return zones.get(cell, Zone.NONE)


## Developers build every few days where there is demand.
func daily() -> void:
	_timer -= 1
	if _timer > 0:
		return
	_timer = 2
	for z: Zone in [Zone.RESIDENTIAL, Zone.COMMERCIAL, Zone.INDUSTRIAL]:
		var dem: float = city.population.demand[ZONES[z].demand]
		if dem < 15.0:
			continue
		# More demand -> more buildings per round.
		var attempts := 1 + int(dem / 35.0)
		for i in attempts:
			grow_one(z)


## Tries to place one private building in a zone. Returns it, or null.
func grow_one(z: Zone) -> Building:
	if city.resources.balance(&"electricity") < 0.0 or city.resources.balance(&"water") < 0.0:
		return null  # developers won't build without spare power and water
	var candidates: Array[Vector2i] = []
	for c: Vector2i in zones:
		if zones[c] == z and city.buildings.grid.occupant(c) == 0 and city.infrastructure.is_cell_connected_road_adjacent(c):
			candidates.append(c)
	if candidates.is_empty():
		return null
	var defs: Array[BuildingDef] = []
	for d in Catalog.in_category(ZONES[z].category):
		if d.growable and city.is_available(d):
			defs.append(d)
	defs.sort_custom(func(a: BuildingDef, b: BuildingDef) -> bool: return a.footprint.x * a.footprint.y > b.footprint.x * b.footprint.y)
	for t in 6:
		var cell: Vector2i = candidates[_rng.randi() % candidates.size()]
		for d in defs:
			# Bigger buildings only when the city is busy enough.
			if d.footprint.x * d.footprint.y > 1 and _rng.randf() > 0.45:
				continue
			for rot in [0, 1, 2, 3]:
				var area := d.size_rotated(rot)
				for off in [Vector2i.ZERO, Vector2i(-area.x + 1, 0), Vector2i(0, -area.y + 1), -area + Vector2i.ONE]:
					var origin: Vector2i = cell + off
					if not _all_zoned(origin, area, z) or city.buildings.check_placement(d, origin, rot) != "":
						continue
					var face := _road_facing(origin, area)
					var b := city.buildings.place(d, origin, face if face >= 0 else rot, true)
					if b:
						b.private = true
						return b
	return null


func _all_zoned(origin: Vector2i, area: Vector2i, z: Zone) -> bool:
	for c in CityGrid.area_cells(origin, area):
		if zones.get(c, Zone.NONE) != z:
			return false
	return true


## Rotation that makes the front (+Z) face an adjacent road, -1 if none / not square.
func _road_facing(origin: Vector2i, area: Vector2i) -> int:
	if area.x != area.y:
		return -1
	var sides := [[Vector2i(0, area.y), 0], [Vector2i(-1, 0), 1], [Vector2i(0, -1), 2], [Vector2i(area.x, 0), 3]]
	for s: Array in sides:
		var start: Vector2i = origin + (s[0] as Vector2i)
		for k in area.x:
			var c: Vector2i = start + (Vector2i(k, 0) if int(s[1]) % 2 == 0 else Vector2i(0, k))
			if city.buildings.is_road_at(c):
				return int(s[1])
	return -1


func serialize() -> Array:
	var out := []
	for c: Vector2i in zones:
		out.append([c.x, c.y, int(zones[c])])
	return out


func deserialize(d: Array) -> void:
	zones.clear()
	for e: Array in d:
		if e.size() == 3 and int(e[2]) > 0 and int(e[2]) <= Zone.GREEN:
			zones[Vector2i(int(e[0]), int(e[1]))] = int(e[2])
	zones_changed.emit()
