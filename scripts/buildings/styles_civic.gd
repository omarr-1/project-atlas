class_name StylesCivic
extends RefCounted
## Procedural models: public services, parks and roads. Front faces +Z.

const K := preload("res://scripts/buildings/visual_kit.gd")


static func town_hall(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.8, 0.78, 0.72))
	var stone := Color(0.93, 0.9, 0.82)
	K.box(root, Vector3(w - 1.0, 0.6, d - 1.0), Vector3(0, 0.1, 0), K.mat(stone.darkened(0.1)))
	K.box(root, Vector3(w - 2.0, 6.0, d - 3.0), Vector3(0, 0.7, -0.6), K.facade(stone, {"floor_height": 3.2, "window_spacing": 1.6, "window_width": 0.4, "window_height": 0.6, "roof": Color(0.45, 0.47, 0.5)}))
	var col := K.mat(Color(0.97, 0.96, 0.92), 0.6)
	for i in 6:
		K.cyl(root, 0.22, 0.25, 4.6, Vector3(-w * 0.32 + i * w * 0.128, 0.7, d * 0.5 - 1.3), col, 10)
	K.box(root, Vector3(w - 2.0, 0.6, 1.4), Vector3(0, 5.3, d * 0.5 - 1.4), K.mat(stone))
	K.gable(root, Vector3(w - 2.0, 1.2, 1.4), Vector3(0, 5.9, d * 0.5 - 1.4), K.mat(stone))
	K.cyl(root, 1.6, 1.6, 1.4, Vector3(0, 6.7, -0.6), K.mat(stone), 16)
	K.sphere(root, 1.6, Vector3(0, 8.1, -0.6), K.mat(Color(0.35, 0.55, 0.55), 0.4, 0.5), 1.0)
	K.cyl(root, 0.03, 0.04, 2.2, Vector3(0, 9.6, -0.6), K.mat(Color(0.8, 0.8, 0.8)), 6)
	K.box(root, Vector3(0.9, 0.55, 0.03), Vector3(0.46, 11.2, -0.6), K.mat(Color(0.25, 0.5, 0.9)))


static func clinic(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.75, 0.76, 0.76))
	var white := Color(0.96, 0.97, 0.98)
	K.box(root, Vector3(w - 1.2, 7.0, d - 2.4), Vector3(0, 0.1, -0.4), K.facade(white, {"floor_height": 3.5, "window_spacing": 1.8, "window_width": 0.7, "window_height": 0.45, "glass": Color(0.25, 0.45, 0.55)}))
	K.box(root, Vector3(3.0, 3.2, 1.4), Vector3(0, 0.1, (d - 2.4) * 0.5 - 0.4 + 0.7), K.facade(white, {"shop_front": 1.0, "floor_height": 3.2}))
	var red := K.mat(Color(0.9, 0.15, 0.15), 0.6, 0.0, 0.6)
	K.box(root, Vector3(1.6, 0.4, 0.1), Vector3(0, 5.2, (d - 2.4) * 0.5 - 0.35), red)
	K.box(root, Vector3(0.4, 1.6, 0.1), Vector3(0, 4.6, (d - 2.4) * 0.5 - 0.35), red)


static func school(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.72, 0.72, 0.7))
	var wall := K.facade(def.color, {"floor_height": 3.4, "window_spacing": 2.0, "window_width": 0.75, "window_height": 0.5, "roof": Color(0.35, 0.37, 0.4)})
	K.box(root, Vector3(w * 0.55, 6.8, d * 0.45), Vector3(-w * 0.18, 0.1, -d * 0.22), wall)
	K.box(root, Vector3(w * 0.28, 6.8, d * 0.8), Vector3(w * 0.3, 0.1, -d * 0.05), wall)
	# sports court
	K.box(root, Vector3(w * 0.45, 0.06, d * 0.38), Vector3(-w * 0.18, 0.12, d * 0.24), K.mat(Color(0.25, 0.55, 0.4), 0.9))
	K.box(root, Vector3(w * 0.45, 0.07, 0.08), Vector3(-w * 0.18, 0.12, d * 0.24), K.mat(Color(1, 1, 1)))


static func fire_station(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_station(root, def, w, d, Color(0.85, 0.22, 0.2), Color(0.88, 0.84, 0.78))
	K.box(root, Vector3(1.2, 9.0, 1.2), Vector3(w * 0.36, 0.1, -d * 0.3), K.facade(Color(0.88, 0.84, 0.78), {"floor_height": 3.0, "window_spacing": 1.2, "window_height": 0.3}))


static func police(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_station(root, def, w, d, Color(0.22, 0.38, 0.78), Color(0.9, 0.92, 0.95))
	K.box(root, Vector3(0.5, 0.3, 0.3), Vector3(-w * 0.3, 7.1, 0), K.mat(Color(0.3, 0.5, 1.0), 0.5, 0.0, 2.0))


static func _station(root: Node3D, def: BuildingDef, w: float, d: float, accent: Color, wall: Color) -> void:
	StylesHomes.lot(root, w, d, Color(0.6, 0.6, 0.62))
	K.box(root, Vector3(w - 1.2, 7.0, d - 2.4), Vector3(0, 0.1, -0.5), K.facade(wall, {"floor_height": 3.5, "window_spacing": 1.8, "window_height": 0.45}))
	var door := K.mat(accent, 0.5)
	for i in 2:
		K.box(root, Vector3(2.0, 3.0, 0.1), Vector3(-1.2 + i * 2.4, 0.1, (d - 2.4) * 0.5 - 0.45), door)
	K.box(root, Vector3(w - 1.2, 0.5, 0.12), Vector3(0, 3.5, (d - 2.4) * 0.5 - 0.44), K.mat(accent, 0.5, 0.0, 0.4))


static func park_small(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.15, d - 0.2), Vector3.ZERO, K.mat(Color(0.36, 0.62, 0.3), 0.95))
	K.box(root, Vector3(0.9, 0.17, d - 0.2), Vector3(0, 0, 0), K.mat(Color(0.82, 0.78, 0.68)))
	K.tree(root, Vector3(-1.0, 0.15, -0.9), rng.randf_range(0.7, 0.9), 0)
	K.tree(root, Vector3(1.1, 0.15, 0.8), rng.randf_range(0.6, 0.8), rng.randi() % 2)
	K.box(root, Vector3(0.9, 0.4, 0.3), Vector3(1.0, 0.15, -1.1), K.mat(Color(0.5, 0.35, 0.22)))


static func plaza(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.15, d - 0.2), Vector3.ZERO, K.mat(Color(0.82, 0.79, 0.72), 0.9))
	K.cyl(root, 2.0, 2.1, 0.5, Vector3(0, 0.15, 0), K.mat(Color(0.7, 0.68, 0.64)), 20)
	K.cyl(root, 1.8, 1.8, 0.05, Vector3(0, 0.6, 0), K.mat(Color(0.35, 0.6, 0.8), 0.05, 0.2), 20)
	K.cyl(root, 0.15, 0.25, 1.6, Vector3(0, 0.6, 0), K.mat(Color(0.7, 0.68, 0.64)), 8)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		K.tree(root, Vector3(cos(a) * w * 0.36, 0.15, sin(a) * d * 0.36), 0.7, 0)
	for i in 4:
		var a := TAU * i / 4.0
		var p := Vector3(cos(a) * 3.0, 0.15, sin(a) * 3.0)
		var bench := K.box(root, Vector3(1.2, 0.4, 0.4), p, K.mat(Color(0.5, 0.35, 0.22)))
		bench.rotation.y = -a + PI * 0.5


static func park_large(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.15, d - 0.2), Vector3.ZERO, K.mat(Color(0.34, 0.6, 0.28), 0.95))
	K.cyl(root, 3.0, 3.0, 0.06, Vector3(w * 0.15, 0.15, -d * 0.12), K.mat(Color(0.3, 0.55, 0.75), 0.05, 0.2), 20)
	var path := K.mat(Color(0.82, 0.78, 0.68))
	K.box(root, Vector3(w - 0.4, 0.17, 1.0), Vector3(0, 0, d * 0.25), path)
	K.box(root, Vector3(1.0, 0.17, d - 0.4), Vector3(-w * 0.25, 0, 0), path)
	for i in 14:
		var p := Vector3(rng.randf_range(-w * 0.45, w * 0.45), 0.15, rng.randf_range(-d * 0.45, d * 0.45))
		if absf(p.z - d * 0.25) < 1.2 or absf(p.x + w * 0.25) < 1.2 or p.distance_to(Vector3(w * 0.15, 0.15, -d * 0.12)) < 3.6:
			continue
		K.tree(root, p, rng.randf_range(0.7, 1.1), rng.randi() % 2, rng.randf_range(-0.05, 0.05))
	K.cyl(root, 1.2, 1.4, 0.4, Vector3(-w * 0.25, 0.15, d * 0.25), K.mat(Color(0.72, 0.7, 0.66)), 16)


## Road tile. `mask`: bit 1 = road to the north (-Z), 2 = east (+X), 4 = south (+Z), 8 = west (-X).
static var _lamp_mat: ShaderMaterial


static func lamp_material() -> ShaderMaterial:
	if _lamp_mat == null:
		_lamp_mat = ShaderMaterial.new()
		_lamp_mat.shader = load("res://shaders/night_light.gdshader")
	return _lamp_mat


## `avenue`: four lanes with a planted median on straight pieces.
## Kenney City Kit (Roads) tiles: base model -> the connection mask it has unrotated
## (bits: 1 = north/-Z, 2 = east/+X, 4 = south/+Z, 8 = west/-X).
const ROAD_TILES := {
	"road-straight": 10, "road-bend": 12, "road-intersection": 14, "road-crossroad": 15, "road-end-round": 2,
}
static var _road_scenes: Dictionary = {}


## Mask after turning a tile 90° counter-clockwise (seen from above): E->N, N->W, W->S, S->E.
static func _turn(m: int) -> int:
	var out := 0
	if m & 2: out |= 1
	if m & 1: out |= 8
	if m & 8: out |= 4
	if m & 4: out |= 2
	return out


## Places the kit tile that matches `mask`; returns false if the kit is missing.
static func _road_tile(root: Node3D, w: float, mask: int) -> bool:
	var want := mask
	if want == 0:
		want = 10
	var links := 0
	for bit in [1, 2, 4, 8]:
		if want & bit:
			links += 1
	var tile := "road-straight" if links == 2 and (want == 5 or want == 10) else \
		("road-bend" if links == 2 else ("road-intersection" if links == 3 else ("road-crossroad" if links == 4 else "road-end-round")))
	if not _road_scenes.has(tile):
		var path := "res://assets/roads/kit/%s.glb" % tile
		_road_scenes[tile] = load(path) if ResourceLoader.exists(path) else null
	var scene: PackedScene = _road_scenes[tile]
	if scene == null:
		return false
	var m := int(ROAD_TILES[tile])
	var k := 0
	while m != want and k < 4:
		m = _turn(m)
		k += 1
	if not _road_meshes.has(tile):
		var tmp := scene.instantiate()
		var mis := tmp.find_children("*", "MeshInstance3D", true, false)
		var src: Mesh = (mis[0] as MeshInstance3D).mesh if not mis.is_empty() else null
		if src:
			# The kit's palette is pale blue-grey; darken it to read as asphalt next to the city.
			src = src.duplicate()
			for i in src.get_surface_count():
				var mat := src.surface_get_material(i) as StandardMaterial3D
				if mat:
					mat = mat.duplicate() as StandardMaterial3D
					mat.albedo_color = Color(0.72, 0.71, 0.7)
					mat.roughness = 0.92
					src.surface_set_material(i, mat)
		_road_meshes[tile] = src
		tmp.free()
	var mesh: Mesh = _road_meshes[tile]
	if mesh == null:
		return false
	# Batched: the tile is drawn by the city's RoadBatch (one MultiMesh per tile model).
	var key := "%s@%.1f" % [tile, w]
	if not RoadBatch.has_mesh(key):
		var st := SurfaceTool.new()
		var baked := ArrayMesh.new()
		for si in mesh.get_surface_count():
			st.clear()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(mesh, si, Transform3D(Basis().scaled(Vector3(w, w, w) * 1.002), Vector3(0, 0.005, 0)))
			st.commit(baked)
			baked.surface_set_material(baked.get_surface_count() - 1, mesh.surface_get_material(si))
		RoadBatch.register_mesh(key, baked)
	var proxy := RoadProxy.new(key)
	proxy.transform = Transform3D(Basis(Vector3.UP, k * PI * 0.5), Vector3.ZERO)
	root.add_child(proxy)
	return true


static var _road_meshes: Dictionary = {}


## True when the Kenney road tiles are in the project (avenues stay procedural).
static func has_road_kit() -> bool:
	return ResourceLoader.exists("res://assets/roads/kit/road-straight.glb")


static func road(root: Node3D, w: float, mask: int, avenue: bool = false) -> void:
	if not avenue and _road_tile(root, w, mask):
		_batched_lamp(root, w, mask)
		return
	var asphalt := K.mat(Color(0.2, 0.21, 0.23), 0.92)
	var walk := K.mat(Color(0.7, 0.69, 0.67), 0.9)
	var line := K.mat(Color(0.95, 0.95, 0.9), 0.6)
	var h := w * 0.5
	var sw := 0.7
	K.box(root, Vector3(w, 0.1, w), Vector3.ZERO, asphalt)
	# Sidewalks on every side without a connection; corner blocks always.
	var dirs := [[1, Vector3(0, 0, -h + sw * 0.5), Vector3(w, 0.18, sw)], [2, Vector3(h - sw * 0.5, 0, 0), Vector3(sw, 0.18, w)],
		[4, Vector3(0, 0, h - sw * 0.5), Vector3(w, 0.18, sw)], [8, Vector3(-h + sw * 0.5, 0, 0), Vector3(sw, 0.18, w)]]
	for dd: Array in dirs:
		if mask & int(dd[0]) == 0:
			K.box(root, dd[2], dd[1], walk)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			K.box(root, Vector3(sw, 0.18, sw), Vector3(cx * (h - sw * 0.5), 0, cz * (h - sw * 0.5)), walk)
	# Centre dashes towards each connected side (none on junctions with 3+ links).
	var links := 0
	for bit in [1, 2, 4, 8]:
		if mask & bit:
			links += 1
	# Street lamp on straight pieces (glows at night).
	var straight_ns := mask == 5 or mask == 1 or mask == 4
	var straight_ew := mask == 10 or mask == 2 or mask == 8
	if straight_ns or straight_ew:
		_street_lamp(root, w, mask)
	if false:
		var pole := K.mat(Color(0.3, 0.32, 0.35), 0.6, 0.4)
		var lp := Vector3(h - 0.12, 0, 0) if straight_ns else Vector3(0, 0, h - 0.12)
		K.box(root, Vector3(0.12, 3.2, 0.12), lp, pole)
		var arm := Vector3(-0.45, 0, 0) if straight_ns else Vector3(0, 0, -0.45)
		K.box(root, Vector3(0.9, 0.08, 0.1) if straight_ns else Vector3(0.1, 0.08, 0.9), lp + arm + Vector3(0, 3.12, 0), pole)
		K.box(root, Vector3(0.36, 0.1, 0.22) if straight_ns else Vector3(0.22, 0.1, 0.36), lp + arm * 1.9 + Vector3(0, 3.02, 0), StylesCivic.lamp_material())
	if avenue and links <= 2:
		var ns_a := (mask & 1) != 0 or (mask & 4) != 0
		var ew_a := (mask & 2) != 0 or (mask & 8) != 0
		if ns_a != ew_a or links == 0:
			var along_z := ns_a and not ew_a
			var green := K.mat(Color(0.36, 0.55, 0.3), 0.95)
			var kerb := K.mat(Color(0.75, 0.74, 0.7), 0.9)
			var lane := K.mat(Color(0.95, 0.95, 0.9), 0.6)
			var len := w
			K.box(root, Vector3(0.62, 0.2, len) if along_z else Vector3(len, 0.2, 0.62), Vector3.ZERO, kerb)
			K.box(root, Vector3(0.5, 0.24, len) if along_z else Vector3(len, 0.24, 0.5), Vector3.ZERO, green)
			for side in [-1.0, 1.0]:
				for t in [-0.9, 1.1]:
					var pos := Vector3(side * 1.0, 0, t) if along_z else Vector3(t, 0, side * 1.0)
					K.box(root, Vector3(0.1, 0.11, 0.9) if along_z else Vector3(0.9, 0.11, 0.1), pos, lane)
			return
	if links <= 2:
		var ns := (mask & 1) != 0 or (mask & 4) != 0
		var ew := (mask & 2) != 0 or (mask & 8) != 0
		if links == 0:
			ns = false
			ew = true
		if ns and not ew:
			K.box(root, Vector3(0.12, 0.11, 1.3), Vector3(0, 0, -0.9), line)
			K.box(root, Vector3(0.12, 0.11, 1.3), Vector3(0, 0, 1.1), line)
		elif ew and not ns:
			K.box(root, Vector3(1.3, 0.11, 0.12), Vector3(-0.9, 0, 0), line)
			K.box(root, Vector3(1.3, 0.11, 0.12), Vector3(1.1, 0, 0), line)
	else:
		# zebra crossings at the mouth of each connected side
		for dd: Array in dirs:
			if mask & int(dd[0]):
				var along_x := int(dd[0]) == 1 or int(dd[0]) == 4
				for i in 4:
					var off := -0.9 + i * 0.6
					var p: Vector3 = (dd[1] as Vector3) * 0.82
					if along_x:
						K.box(root, Vector3(0.3, 0.11, 0.6), Vector3(off, 0, p.z), line)
					else:
						K.box(root, Vector3(0.6, 0.11, 0.3), Vector3(p.x, 0, off), line)


## Same lamp as _street_lamp, drawn by the RoadBatch (pole and glowing head = 2 MultiMeshes).
static func _batched_lamp(root: Node3D, w: float, mask: int) -> void:
	var straight_ns := mask == 5 or mask == 1 or mask == 4
	var straight_ew := mask == 10 or mask == 2 or mask == 8 or mask == 0
	if not (straight_ns or straight_ew):
		return
	var pole_key := "lamp_pole@%.1f" % w
	var head_key := "lamp_head@%.1f" % w
	if not RoadBatch.has_mesh(pole_key):
		# Built in the north-south layout; east-west lamps are the same turned by -90°.
		var tmp := Node3D.new()
		_street_lamp(tmp, w, 5)
		var pole_st := SurfaceTool.new()
		pole_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var head_st := SurfaceTool.new()
		head_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pole_mat: Material = null
		var head_mat: Material = null
		for c in tmp.get_children():
			var mi := c as MeshInstance3D
			if mi == null:
				continue
			var is_head := mi.material_override == StylesCivic.lamp_material()
			(head_st if is_head else pole_st).append_from(mi.mesh, 0, mi.transform)
			if is_head:
				head_mat = mi.material_override
			else:
				pole_mat = mi.material_override
		var pole := pole_st.commit()
		pole.surface_set_material(0, pole_mat)
		var head := head_st.commit()
		head.surface_set_material(0, head_mat)
		RoadBatch.register_mesh(pole_key, pole)
		RoadBatch.register_mesh(head_key, head)
		tmp.free()
	var turn := Basis() if straight_ns else Basis(Vector3.UP, -PI * 0.5)
	for key in [pole_key, head_key]:
		var p := RoadProxy.new(key)
		p.transform = Transform3D(turn, Vector3.ZERO)
		root.add_child(p)


## Street lamp on straight pieces (the head glows at night).
static func _street_lamp(root: Node3D, w: float, mask: int) -> void:
	var h := w * 0.5
	var straight_ns := mask == 5 or mask == 1 or mask == 4
	var straight_ew := mask == 10 or mask == 2 or mask == 8 or mask == 0
	if not (straight_ns or straight_ew):
		return
	var pole := K.mat(Color(0.3, 0.32, 0.35), 0.6, 0.4)
	var lp := Vector3(h - 0.18, 0, 0) if straight_ns else Vector3(0, 0, h - 0.18)
	K.box(root, Vector3(0.12, 3.2, 0.12), lp, pole)
	var arm := Vector3(-0.45, 0, 0) if straight_ns else Vector3(0, 0, -0.45)
	K.box(root, Vector3(0.9, 0.08, 0.1) if straight_ns else Vector3(0.1, 0.08, 0.9), lp + arm + Vector3(0, 3.12, 0), pole)
	K.box(root, Vector3(0.36, 0.1, 0.22) if straight_ns else Vector3(0.22, 0.1, 0.36), lp + arm * 1.9 + Vector3(0, 3.02, 0), StylesCivic.lamp_material())


static func university(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.45, 0.62, 0.35))
	var brick := K.facade(Color(0.72, 0.45, 0.33), {"floor_height": 3.4, "window_spacing": 1.8, "window_width": 0.45, "window_height": 0.6, "roof": Color(0.32, 0.33, 0.36)})
	K.box(root, Vector3(w - 2.0, 10.0, 4.0), Vector3(0, 0.1, -d * 0.5 + 3.0), brick)
	K.box(root, Vector3(4.0, 7.0, d - 5.0), Vector3(-w * 0.5 + 3.0, 0.1, 1.5), brick)
	K.box(root, Vector3(4.0, 7.0, d - 5.0), Vector3(w * 0.5 - 3.0, 0.1, 1.5), brick)
	K.box(root, Vector3(2.4, 16.0, 2.4), Vector3(0, 0.1, -d * 0.5 + 3.0), K.facade(Color(0.78, 0.5, 0.36), {"floor_height": 4.0, "window_spacing": 1.2, "window_width": 0.5, "window_height": 0.4}))
	K.cyl(root, 0.0, 1.9, 3.0, Vector3(0, 16.1, -d * 0.5 + 3.0), K.mat(Color(0.3, 0.45, 0.42), 0.6, 0.3), 4)
	K.box(root, Vector3(w - 10.0, 0.18, 1.2), Vector3(0, 0.1, 2.0), K.mat(Color(0.8, 0.77, 0.7)))
	for i in 4:
		K.tree(root, Vector3(-3.0 + i * 2.0, 0.1, d * 0.38), 0.7, 0)


static func hospital(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.72, 0.73, 0.74))
	var white := Color(0.96, 0.97, 0.98)
	var params := {"floor_height": 3.4, "window_spacing": 1.6, "window_width": 0.72, "window_height": 0.45, "glass": Color(0.22, 0.42, 0.55)}
	K.box(root, Vector3(w - 2.0, 6.8, d - 3.0), Vector3(0, 0.1, -0.6), K.facade(white, params))
	K.box(root, Vector3(w * 0.45, 17.0, d * 0.4), Vector3(-w * 0.12, 0.1, -d * 0.12), K.facade(white, params))
	K.cyl(root, 2.0, 2.0, 0.1, Vector3(-w * 0.12, 17.15, -d * 0.12), K.mat(Color(0.3, 0.3, 0.32)), 16)
	var red := K.mat(Color(0.9, 0.15, 0.15), 0.6, 0.0, 0.6)
	K.box(root, Vector3(2.2, 0.5, 0.12), Vector3(-w * 0.12, 13.5, -d * 0.12 + d * 0.2 + 0.05), red)
	K.box(root, Vector3(0.5, 2.2, 0.12), Vector3(-w * 0.12, 12.65, -d * 0.12 + d * 0.2 + 0.05), red)
	K.box(root, Vector3(4.0, 0.25, 2.6), Vector3(w * 0.25, 3.0, (d - 3.0) * 0.5 - 0.6 + 1.3), K.mat(Color(0.85, 0.86, 0.88), 0.4, 0.3))
