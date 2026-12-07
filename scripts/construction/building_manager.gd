class_name BuildingManager
extends Node3D
## Owns the city grid and every placed Building. The only place that adds or removes buildings,
## so other systems can rely on the building_added / building_removed signals.

signal building_added(building: Building)
## Emitted just before the building node is freed.
signal building_removed(building: Building)
## Emitted after a building was moved or rotated.
signal building_moved(building: Building)

const NEIGHBOURS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # N E S W -> bits 1 2 4 8

var grid: CityGrid
var buildings: Dictionary = {}   # uid -> Building
var _next_uid: int = 1


## Why `def` can't be placed here ("" = it can). Grid rules + building rules (unique, protected).
func check_placement(def: BuildingDef, origin: Vector2i, rot: int) -> String:
	if def == null:
		return "Nothing selected"
	if def.unique and count(def.id) > 0:
		return CityGrid.CHECK_TEXT[CityGrid.Check.UNIQUE_EXISTS]
	var c := grid.check_area(origin, def.size_rotated(rot), def.placement)
	return CityGrid.CHECK_TEXT[c]


## Places a building. Returns null (and does nothing) if the spot is not valid,
## unless `force` is set (used for the pre-built highway that runs outside owned land).
func place(def: BuildingDef, origin: Vector2i, rot: int = 0, animate: bool = true, force: bool = false) -> Building:
	if def.is_road():
		rot = 0
	if not force and check_placement(def, origin, rot) != "":
		return null
	var b := Building.new()
	var uid := _next_uid
	_next_uid += 1
	if not force:
		b.construction_left = def.build_days
	b.setup(def, origin, rot, uid, grid)
	add_child(b)
	buildings[uid] = b
	grid.occupy(origin, b.area(), uid)
	if def.is_road():
		_refresh_roads_around(origin)
	if animate:
		b.play_build_animation()
	building_added.emit(b)
	return b


## Removes a building. Returns "" on success or the reason it can't be removed.
func demolish(uid: int) -> String:
	var b: Building = buildings.get(uid)
	if b == null:
		return "Nothing to demolish"
	if b.def.unique:
		return "The %s can't be demolished" % b.def.display_name
	building_removed.emit(b)
	buildings.erase(uid)
	grid.release(b.origin, b.area(), uid)
	if b.def.is_road():
		_refresh_roads_around(b.origin)
	b.queue_free()
	return ""


## Removes a building so an upgraded version can take its place (allowed even for unique ones).
## "" if `b` could stand at origin/rot (ignoring its own current cells).
func check_move(b: Building, origin: Vector2i, rot: int) -> String:
	if b.def.is_road():
		return "Roads can't be moved: demolish and redraw them"
	grid.release(b.origin, b.area(), b.uid)
	var c := grid.check_area(origin, b.def.size_rotated(rot), b.def.placement)
	grid.occupy(b.origin, b.area(), b.uid)
	return CityGrid.CHECK_TEXT[c]


## Moves and/or rotates a building. Returns "" or why it can't.
func move(b: Building, origin: Vector2i, rot: int) -> String:
	var why := check_move(b, origin, rot)
	if why != "":
		return why
	grid.release(b.origin, b.area(), b.uid)
	b.origin = origin
	b.rot = rot % 4
	b.position = grid.area_center(origin, b.area())
	grid.occupy(origin, b.area(), b.uid)
	b._rebuild_model()
	b.play_build_animation()
	building_moved.emit(b)
	return ""


## Turns a road tile into a four-lane avenue (level 2).
func upgrade_road(b: Building) -> void:
	if not b.def.is_road() or b.level >= 2:
		return
	b.level = 2
	b._rebuild_model()
	building_moved.emit(b)   # same effect for listeners: network & traffic recompute


## Price of moving a building (a fraction of building it again).
static func move_price(def: BuildingDef) -> float:
	return roundf(maxf(def.build_cost * 0.1, 50.0))


func demolish_for_upgrade(uid: int) -> void:
	var b: Building = buildings.get(uid)
	if b == null:
		return
	building_removed.emit(b)
	buildings.erase(uid)
	grid.release(b.origin, b.area(), uid)
	b.queue_free()


func building_at(cell: Vector2i) -> Building:
	return buildings.get(grid.occupant(cell))


## How many the mayor built (the town's own "private" buildings don't count).
func count_owned(def_id: StringName) -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.def.id == def_id and not b.private:
			n += 1
	return n


func count(def_id: StringName) -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.def.id == def_id:
			n += 1
	return n


func is_road_at(cell: Vector2i) -> bool:
	var b := building_at(cell)
	return b != null and b.def.is_road()


## Which sides of `cell` connect to another road (bit 1 = N, 2 = E, 4 = S, 8 = W).
## The map edge counts as a connection (roads continue into the outside world).
func road_mask(cell: Vector2i) -> int:
	var mask := 0
	for i in 4:
		var n: Vector2i = cell + NEIGHBOURS[i]
		if is_road_at(n) or not grid.in_map(n):
			mask |= 1 << i
	return mask


func _refresh_roads_around(cell: Vector2i) -> void:
	for c: Vector2i in [cell] + NEIGHBOURS.map(func(o: Vector2i) -> Vector2i: return cell + o):
		var b := building_at(c)
		if b and b.def.is_road():
			b.set_road_mask(road_mask(c))


func clear_all() -> void:
	for b: Building in buildings.values():
		b.queue_free()
	buildings.clear()
	grid.occupancy.clear()
	_next_uid = 1
