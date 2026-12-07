class_name Terrain
extends Node3D
## The land: ground, river, forest, distant hills and the highway into the region.
## Writes water cells into the CityGrid and keeps a texture of the map for the ground/water shaders.
## Small "nature" trees inside owned land are cleared automatically when something is built on them.

const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const K := preload("res://scripts/buildings/visual_kit.gd")

var grid: CityGrid
var _map_image: Image
var _map_tex_linear: ImageTexture
var _ground_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _grid_strength := 0.0
var _grid_target := 0.0
var _nature: Dictionary = {}    # Vector2i -> Node3D
var _nature_root: Node3D
var _border_root: Node3D
var _seed := 7
## "classic": the first map (river through the middle at x≈60, used by tests, the bot and old
## saves). "east": the river runs through the far east and the town gets a lake instead.
var layout := "classic"


## Builds the whole landscape for `grid`. `seed_value` changes forest placement.
func generate(p_grid: CityGrid, seed_value: int = 7, p_layout: String = "classic") -> void:
	grid = p_grid
	layout = p_layout
	_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_carve_river()
	_build_map_texture()
	_build_ground()
	_build_water()
	_build_district_borders()
	_build_forest(rng)
	_build_hills(rng)
	_nature_root = Node3D.new()
	_nature_root.name = "Nature"
	add_child(_nature_root)
	_scatter_nature(rng)


func _carve_river() -> void:
	for y in range(grid.origin.y, grid.origin.y + grid.size.y):
		var xc := river_x_at(y)
		var half := 1.5 if layout == "classic" else 2.2
		for x in range(floori(xc - half), ceili(xc + half)):
			grid.set_type(Vector2i(x, y), CityGrid.CellType.WATER)
	if layout == "east":
		# Lake in the north-east corner of the starting land (water pumps, a nice view).
		for y in range(LAKE_CENTER.y - 6, LAKE_CENTER.y + 7):
			for x in range(LAKE_CENTER.x - 7, LAKE_CENTER.x + 8):
				var d := Vector2((x - LAKE_CENTER.x) / 5.0, (y - LAKE_CENTER.y) / 4.3)
				var wobble := 0.12 * sin(x * 1.3) + 0.1 * cos(y * 1.7)
				if d.length() < 1.0 + wobble:
					grid.set_type(Vector2i(x, y), CityGrid.CellType.WATER)


const LAKE_CENTER := Vector2i(63, 32)


## The river's centre line (cell x) at row `y`.
func river_x_at(y: int) -> float:
	if layout == "east":
		return 101.0 + 4.0 * sin(y * 0.085) + 2.0 * sin(y * 0.031 + 2.0)
	return 60.0 + 3.5 * sin(y * 0.11) + 1.5 * sin(y * 0.037 + 1.0)


func _build_map_texture() -> void:
	_map_image = Image.create(grid.size.x, grid.size.y, false, Image.FORMAT_RGBA8)
	_map_image.fill(Color(0, 0, 0, 0))
	refresh_map_texture()


## Call after districts change (owned land is drawn differently).
func refresh_map_texture() -> void:
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y) + grid.origin
			# Softened water mask (3x3 average) so river banks look curved, not blocky.
			var w := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n := Vector2i(clampi(x + dx, 0, grid.size.x - 1), clampi(y + dy, 0, grid.size.y - 1)) + grid.origin
					w += (1.0 if grid.get_type(n) == CityGrid.CellType.WATER else 0.0) * (2.0 if dx == 0 and dy == 0 else 1.0)
			w /= 10.0
			var o := 1.0 if grid.is_owned(c) else 0.0
			var old := _map_image.get_pixel(x, y)
			_map_image.set_pixel(x, y, Color(w, o, old.b, old.a))
	if _map_tex_linear == null:
		_map_tex_linear = ImageTexture.create_from_image(_map_image)
	else:
		_map_tex_linear.update(_map_image)
	if _ground_mat:
		_ground_mat.set_shader_parameter("map_linear", _map_tex_linear)
		_ground_mat.set_shader_parameter("map_nearest", _map_tex_linear)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(3200, 3200)
	plane.subdivide_width = 4
	plane.subdivide_depth = 4
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND_SHADER
	_ground_mat.set_shader_parameter("map_size_m", Vector2(grid.size) * CityGrid.CELL)
	_ground_mat.set_shader_parameter("cell", CityGrid.CELL)
	refresh_map_texture()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	mi.material_override = _ground_mat
	add_child(mi)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(grid.size.x * CityGrid.CELL, 3200)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("map_linear", _map_tex_linear)
	_water_mat.set_shader_parameter("map_size_m", Vector2(grid.size) * CityGrid.CELL)
	var mi := MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = plane
	mi.material_override = _water_mat
	mi.position.y = 0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Thin glowing outline around land the city owns.
func _build_district_borders() -> void:
	if _border_root:
		_border_root.queue_free()
	_border_root = Node3D.new()
	_border_root.name = "DistrictBorders"
	add_child(_border_root)
	var m := K.mat(Color(1.0, 0.85, 0.4, 0.85), 0.5, 0.0, 1.5)
	for r in grid.districts:
		var a := grid.cell_to_world(r.position) - Vector3(CityGrid.CELL, 0, CityGrid.CELL) * 0.5
		var b := grid.cell_to_world(r.end - Vector2i.ONE) + Vector3(CityGrid.CELL, 0, CityGrid.CELL) * 0.5
		var w := b.x - a.x
		var d := b.z - a.z
		K.box(_border_root, Vector3(w, 0.08, 0.35), Vector3((a.x + b.x) * 0.5, 0.02, a.z), m)
		K.box(_border_root, Vector3(w, 0.08, 0.35), Vector3((a.x + b.x) * 0.5, 0.02, b.z), m)
		K.box(_border_root, Vector3(0.35, 0.08, d), Vector3(a.x, 0.02, (a.z + b.z) * 0.5), m)
		K.box(_border_root, Vector3(0.35, 0.08, d), Vector3(b.x, 0.02, (a.z + b.z) * 0.5), m)


## Zones are drawn on empty zoned cells (alpha channel = zone type / 8).
func set_zones(zones: Dictionary, p_grid: CityGrid) -> void:
	for y in grid.size.y:
		for x in grid.size.x:
			var c := _map_image.get_pixel(x, y)
			c.a = 0.0
			_map_image.set_pixel(x, y, c)
	for cell: Vector2i in zones:
		if p_grid.occupant(cell) != 0:
			continue
		var c := _map_image.get_pixelv(grid.local(cell))
		c.a = float(zones[cell]) / 8.0
		_map_image.set_pixelv(grid.local(cell), c)
	_map_tex_linear.update(_map_image)


## Heat-map overlay (pollution, coverage...). `values`: cell -> 0..1; empty dictionary hides it.
func set_overlay(values: Dictionary, color: Color) -> void:
	for y in grid.size.y:
		for x in grid.size.x:
			var c := _map_image.get_pixel(x, y)
			c.b = 0.0
			_map_image.set_pixel(x, y, c)
	for cell: Vector2i in values:
		if not grid.in_map(cell):
			continue
		var c := _map_image.get_pixelv(grid.local(cell))
		c.b = clampf(float(values[cell]), 0.0, 1.0)
		_map_image.set_pixelv(grid.local(cell), c)
	_map_tex_linear.update(_map_image)
	_ground_mat.set_shader_parameter("overlay_on", not values.is_empty())
	_ground_mat.set_shader_parameter("overlay_color", color)


func districts_changed() -> void:
	refresh_map_texture()
	_build_district_borders()
	# Clear the forest on newly owned land.
	for n in get_children():
		if n is MultiMeshInstance3D:
			n.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	_build_forest(rng)
	_scatter_nature(rng)


## Fades the construction grid in or out.
func show_grid(on: bool) -> void:
	_grid_target = 1.0 if on else 0.0


func _process(delta: float) -> void:
	if not is_equal_approx(_grid_strength, _grid_target):
		_grid_strength = move_toward(_grid_strength, _grid_target, delta * 4.0)
		_ground_mat.set_shader_parameter("grid_strength", _grid_strength)


# ---------------------------------------------------------------- vegetation
## Dense forest outside the owned land: Kenney Nature Kit trees, one MultiMesh per model.
## Clumps of leafy trees, pine woods to the north, autumn colours mixed in, plus bushes and rocks.
var _scattered: Array[Rect2i] = []   # districts that already got their nature groups


## Rebuilds the forest (after the graphics quality changed).
func rebuild_forest() -> void:
	for c in get_children():
		if String(c.name).begins_with("Forest_"):
			c.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	_build_forest(rng)


func _build_forest(rng: RandomNumberGenerator) -> void:
	# Grouped by (model, area) so the camera can skip areas it doesn't see. The ring near the
	# city uses every model and casts shadows; the far ring uses only low-poly models and no
	# shadows (that's most of the trees, and shadows would double their cost).
	var by_key: Dictionary = {}   # "model|area" -> Array[Transform3D]
	var hw_z := grid.cell_to_world(Vector2i(0, 48)).z
	var river_x := grid.cell_to_world(Vector2i(roundi(river_x_at(48)), 0)).x
	var R := 1000.0
	var NEAR := 380.0
	var count := [9000, 15000, 22000][clampi(Game.graphics_quality, 0, 2)] as int
	for i in count:
		var a := rng.randf() * TAU
		var dist := 250.0 + (R - 250.0) * pow(rng.randf(), 1.4)
		var p := Vector3(cos(a) * dist, 0, sin(a) * dist)
		if rng.randf() < 0.35:
			p = Vector3(rng.randf_range(-300, 300), 0, rng.randf_range(-300, 300))
		var cell := grid.world_to_cell(p)
		if grid.in_map(cell):
			if grid.is_owned(cell) or grid.get_type(cell) == CityGrid.CellType.WATER:
				continue
			if absi(cell.y - 48) <= 2:  # keep the highway corridor clear
				continue
		elif absf(p.z - hw_z) < 10 and p.x < 0:
			continue
		elif absf(p.x - river_x) < 14:
			continue
		var clump := sin(p.x * 0.018) * cos(p.z * 0.022) + sin((p.x + p.z) * 0.007) * 0.5
		if clump + rng.randf() * 0.9 < 0.15:
			continue
		var near := maxf(absf(p.x), absf(p.z)) < NEAR
		var kind := rng.randf()
		var model: String
		var metres: float
		if near and kind < 0.05:
			model = NatureKit.ROCKS[rng.randi() % 3]
			metres = rng.randf_range(1.0, 3.0)
		elif near and kind < 0.14:
			model = NatureKit.BUSHES[rng.randi() % 3]
			metres = rng.randf_range(1.0, 1.8)
		else:
			var pine_chance := clampf(0.45 - p.z / 1600.0, 0.15, 0.85)
			var pine := rng.randf() < pine_chance
			var fall := not pine and rng.randf() < 0.18
			var pool: Array = (NatureKit.PINES if pine else (NatureKit.FALL if fall else NatureKit.LEAFY)) if near else \
				(NatureKit.FAR_PINES if pine else (NatureKit.FAR_FALL if fall else NatureKit.FAR_LEAFY))
			model = pool[rng.randi() % pool.size()]
			metres = rng.randf_range(7.0, 12.0) if pine else rng.randf_range(6.0, 9.5)
		var s := metres / NatureKit.height(model)
		var area := "near" if near else ("%d%d" % [1 if p.x > 0 else 0, 1 if p.z > 0 else 0])
		var key := model + "|" + area
		if not by_key.has(key):
			by_key[key] = [] as Array[Transform3D]
		(by_key[key] as Array[Transform3D]).append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s)), p))
	for key: String in by_key:
		var model := key.get_slice("|", 0)
		var mesh := NatureKit.mesh(model)
		if mesh == null:
			continue
		var xforms: Array[Transform3D] = by_key[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Forest_" + key.replace("|", "_")
		mmi.multimesh = mm
		var near_key := key.ends_with("|near")
		if not near_key or model in NatureKit.BUSHES or model in NatureKit.ROCKS:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _build_hills(rng: RandomNumberGenerator) -> void:
	var m := K.mat(Color(0.32, 0.47, 0.27), 0.95)
	for i in 30:
		var a := TAU * i / 30.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(820, 1150)
		var s := SphereMesh.new()
		s.radius = rng.randf_range(90, 170)
		s.height = s.radius * rng.randf_range(0.5, 0.9)
		s.radial_segments = 10
		s.rings = 5
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = m
		mi.position = Vector3(cos(a) * r, -s.height * 0.15, sin(a) * r)
		add_child(mi)


## A few groups of trees on owned land; they disappear when you build there.
## Newly bought land keeps part of its forest (denser groups) until you build there.
func _scatter_nature(rng: RandomNumberGenerator) -> void:
	for r in grid.districts:
		if _scattered.has(r):
			continue
		_scattered.append(r)
		var density := 0.05 if r == Progression.START_DISTRICT else 0.09
		for i in int(r.get_area() * density):
			var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
			if _nature.has(c) or grid.get_type(c) == CityGrid.CellType.WATER or absi(c.y - 48) <= 3 or grid.occupant(c) != 0:
				continue
			var n := Node3D.new()
			n.position = grid.cell_to_world(c)
			_nature_root.add_child(n)
			var roll := rng.randf()
			if roll < 0.6:
				for t in rng.randi_range(1, 3):
					NatureKit.place(n, NatureKit.SMALL_TREES[rng.randi() % NatureKit.SMALL_TREES.size()],
						Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3)), rng.randf_range(4.0, 6.5), rng.randf() * TAU)
			elif roll < 0.85:
				for t in rng.randi_range(2, 4):
					NatureKit.place(n, NatureKit.BUSHES[rng.randi() % NatureKit.BUSHES.size()],
						Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng.randf_range(0.6, 1.2), rng.randf() * TAU)
				NatureKit.place(n, NatureKit.FLOWERS[rng.randi() % NatureKit.FLOWERS.size()],
					Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2)), 0.5, rng.randf() * TAU)
			else:
				NatureKit.place(n, NatureKit.ROCKS[rng.randi() % NatureKit.ROCKS.size()],
					Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), rng.randf_range(0.8, 1.6), rng.randf() * TAU)
			_nature[c] = n


func clear_nature(cells: Array[Vector2i]) -> void:
	for c in cells:
		var n: Node3D = _nature.get(c)
		if n:
			n.queue_free()
			_nature.erase(c)


func has_nature(c: Vector2i) -> bool:
	return _nature.has(c)


## Highway from the outside world to the west edge of the map (decoration; the in-map part is real road).
func build_highway_outside(row: int) -> void:
	var z := grid.cell_to_world(Vector2i(0, row)).z
	var edge_x := grid.world_bounds().position.x
	var length := 900.0
	var asphalt := K.mat(Color(0.2, 0.21, 0.23), 0.92)
	K.box(self, Vector3(length, 0.1, CityGrid.CELL), Vector3(edge_x - length * 0.5, 0.0, z), asphalt)
	K.box(self, Vector3(length, 0.11, 0.12), Vector3(edge_x - length * 0.5, 0.0, z), K.mat(Color(0.95, 0.8, 0.3)))
	K.box(self, Vector3(length, 0.16, 0.6), Vector3(edge_x - length * 0.5, 0.0, z - CityGrid.CELL * 0.5 + 0.3), K.mat(Color(0.6, 0.6, 0.6)))
	K.box(self, Vector3(length, 0.16, 0.6), Vector3(edge_x - length * 0.5, 0.0, z + CityGrid.CELL * 0.5 - 0.3), K.mat(Color(0.6, 0.6, 0.6)))


# ---------------------------------------------------------------- rival skylines
var _skylines: Dictionary = {}   # rival id -> {node, pop}


## Distant silhouettes of the rival cities on the horizon; they grow with their population.
func update_rival_skylines(rivals: Array[Dictionary]) -> void:
	for r in rivals:
		var pop := float(r.population)
		var old: Dictionary = _skylines.get(r.id, {})
		if not old.is_empty() and absf(pop - float(old.pop)) < float(old.pop) * 0.12:
			continue
		if not old.is_empty():
			(old.node as Node3D).queue_free()
		_skylines[r.id] = {"node": _make_skyline(r.def, pop), "pop": pop}


func _make_skyline(d: RivalDef, pop: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Skyline_" + String(d.id)
	add_child(root)
	var a := deg_to_rad(d.angle)
	var dir := Vector3(sin(a), 0, -cos(a))
	root.position = dir * 1250.0
	root.rotation.y = -a
	root.scale = Vector3.ONE * 1.7
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(d.id)
	var count := clampi(10 + int(pop / 120.0), 10, 70)
	var maxh := 14.0 + pop / 90.0
	var wall := Color(0.62, 0.66, 0.74).lerp(d.color, 0.15)
	var mat := K.facade(wall, {"window_spacing": 2.4, "glass": Color(0.25, 0.32, 0.42)})
	for i in count:
		var p := Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-40, 40))
		var center_k := 1.0 - absf(p.x) / 110.0
		var h := rng.randf_range(6.0, maxh) * (0.4 + center_k)
		var w := rng.randf_range(8.0, 18.0)
		K.box(root, Vector3(w, h, w * rng.randf_range(0.7, 1.3)), p, mat)
	# Banner in the rival's colour
	K.box(root, Vector3(0.8, 40.0, 0.8), Vector3(0, 0, 50), K.mat(Color(0.85, 0.85, 0.85)))
	K.box(root, Vector3(10.0, 6.0, 0.3), Vector3(5.4, 33.0, 50), K.mat(d.color, 0.6, 0.0, 0.6))
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
