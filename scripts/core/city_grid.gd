class_name CityGrid
extends RefCounted
## The city map as a grid of square cells. Pure data + maths (no nodes), so it is easy to test.
## Cell (0,0) is the north-west corner; the map is centred on the world origin.

enum CellType { LAND, WATER }
## Why a placement is not allowed (OK = allowed).
enum Check { OK, OUT_OF_MAP, LOCKED, WATER, OCCUPIED, NOT_NEAR_WATER, UNIQUE_EXISTS }

const CELL := 4.0
const CHECK_TEXT := {
	Check.OK: "",
	Check.OUT_OF_MAP: "Outside the map",
	Check.LOCKED: "Land not owned yet",
	Check.WATER: "Can't build on water",
	Check.OCCUPIED: "Space is already used",
	Check.NOT_NEAR_WATER: "Must be next to water",
	Check.UNIQUE_EXISTS: "Only one allowed",
}

var size: Vector2i
var cell_type: PackedByteArray
## Vector2i cell -> building uid
var occupancy: Dictionary = {}
## Land the city owns (buildable).
var districts: Array[Rect2i] = []


func _init(map_size: Vector2i = Vector2i(96, 96)) -> void:
	size = map_size
	cell_type = PackedByteArray()
	cell_type.resize(size.x * size.y)
	cell_type.fill(CellType.LAND)


# ---------------------------------------------------------------- coordinates
func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL - size.x * CELL * 0.5, 0.0, (cell.y + 0.5) * CELL - size.y * CELL * 0.5)


func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori((pos.x + size.x * CELL * 0.5) / CELL), floori((pos.z + size.y * CELL * 0.5) / CELL))


## World-space centre of an area starting at `origin` with `area` cells.
func area_center(origin: Vector2i, area: Vector2i) -> Vector3:
	var a := cell_to_world(origin)
	var b := cell_to_world(origin + area - Vector2i.ONE)
	return (a + b) * 0.5


func world_bounds() -> Rect2:
	return Rect2(-size.x * CELL * 0.5, -size.y * CELL * 0.5, size.x * CELL, size.y * CELL)


# ---------------------------------------------------------------- cells
func in_map(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func get_type(cell: Vector2i) -> CellType:
	return cell_type[cell.y * size.x + cell.x] as CellType if in_map(cell) else CellType.LAND


func set_type(cell: Vector2i, t: CellType) -> void:
	if in_map(cell):
		cell_type[cell.y * size.x + cell.x] = t


func is_owned(cell: Vector2i) -> bool:
	for r in districts:
		if r.has_point(cell):
			return true
	return false


func occupant(cell: Vector2i) -> int:
	return occupancy.get(cell, 0)


## All cells covered by a footprint whose top-left cell is `origin`.
static func area_cells(origin: Vector2i, area: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in area.y:
		for x in area.x:
			out.append(origin + Vector2i(x, y))
	return out


## Top-left cell so that a footprint of `area` is centred on the hovered cell.
static func origin_for_center(center: Vector2i, area: Vector2i) -> Vector2i:
	return center - Vector2i((area.x - 1) / 2, (area.y - 1) / 2)


## Can a footprint go here? Returns a Check value (OK = yes).
func check_area(origin: Vector2i, area: Vector2i, placement: int = 0, ignore_uid: int = 0) -> Check:
	var near_water := false
	for c in area_cells(origin, area):
		if not in_map(c):
			return Check.OUT_OF_MAP
		if not is_owned(c):
			return Check.LOCKED
		if get_type(c) == CellType.WATER:
			return Check.WATER
		var occ := occupant(c)
		if occ != 0 and occ != ignore_uid:
			return Check.OCCUPIED
	if placement == BuildingDef.Placement.NEAR_WATER:
		for c in area_cells(origin - Vector2i.ONE, area + Vector2i(2, 2)):
			if get_type(c) == CellType.WATER:
				near_water = true
				break
		if not near_water:
			return Check.NOT_NEAR_WATER
	return Check.OK


func occupy(origin: Vector2i, area: Vector2i, uid: int) -> void:
	for c in area_cells(origin, area):
		occupancy[c] = uid


func release(origin: Vector2i, area: Vector2i, uid: int) -> void:
	for c in area_cells(origin, area):
		if occupancy.get(c, 0) == uid:
			occupancy.erase(c)
