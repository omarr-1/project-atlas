class_name InfrastructureManager
extends Node
## Road network: which roads connect to the regional highway (map edge), and which buildings
## touch a connected road. Utilities (power lines, water pipes) run along roads, so a building
## without road access gets no electricity or water either.

signal network_changed

var city: City
var connected: Dictionary = {}   # Vector2i -> true (road cells linked to the outside world)
var access: Dictionary = {}      # uid -> bool
var road_count := 0
var disconnected_buildings := 0
var _dirty := true


func setup(p_city: City) -> void:
	city = p_city
	city.buildings.building_added.connect(func(_b: Building) -> void: _dirty = true)
	city.buildings.building_removed.connect(func(_b: Building) -> void: _dirty = true)
	city.buildings.building_moved.connect(func(_b: Building) -> void: _dirty = true)


func mark_dirty() -> void:
	_dirty = true


## Recomputes connectivity if something changed. Cheap enough to call every day.
func update() -> void:
	if not _dirty:
		return
	_dirty = false
	var grid := city.buildings.grid
	connected.clear()
	road_count = 0
	var queue: Array[Vector2i] = []
	for b: Building in city.buildings.buildings.values():
		if not b.def.is_road():
			continue
		road_count += 1
		# Roads on the map edge lead to the regional highway.
		var c := b.origin
		var r := grid.rect()
		if c.x == r.position.x or c.y == r.position.y or c.x == r.end.x - 1 or c.y == r.end.y - 1:
			connected[c] = true
			queue.append(c)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for o: Vector2i in BuildingManager.NEIGHBOURS:
			var n := c + o
			if not connected.has(n) and city.buildings.is_road_at(n):
				connected[n] = true
				queue.append(n)
	access.clear()
	disconnected_buildings = 0
	for b: Building in city.buildings.buildings.values():
		var ok := _touches_connected_road(b)
		access[b.uid] = ok
		if not ok and b.def.needs_road:
			disconnected_buildings += 1
	network_changed.emit()


func _touches_connected_road(b: Building) -> bool:
	if b.def.is_road():
		return connected.has(b.origin)
	var a := b.area()
	for x in range(-1, a.x + 1):
		for y in range(-1, a.y + 1):
			if (x == -1 or y == -1 or x == a.x or y == a.y) and not ((x == -1 or x == a.x) and (y == -1 or y == a.y)):
				if connected.has(b.origin + Vector2i(x, y)):
					return true
	return false


## True if the building can operate as far as roads/utilities are concerned.
func has_access(b: Building) -> bool:
	return not b.def.needs_road or bool(access.get(b.uid, false))


func is_cell_connected_road_adjacent(cell: Vector2i) -> bool:
	for o: Vector2i in BuildingManager.NEIGHBOURS:
		if connected.has(cell + o):
			return true
	return false


func connected_ratio() -> float:
	return float(connected.size()) / maxf(road_count, 1)
