class_name Traffic
extends Node3D
## Visible traffic. Cars drive the commuting routes computed by TrafficManager (home → work),
## so busy roads really look busy, and they slow down on congested road cells. How many are
## out follows the commuter count and the time of day (rush hour, quiet nights). A few service
## vehicles and delivery vans wander around. At night the cars switch their headlights on.
## Also draws the "Traffic" map layer: every road tile tinted green → yellow → red by congestion.

const CARS := ["sedan", "sedan-sports", "suv", "suv-luxury", "taxi", "van", "hatchback-sports", "delivery", "truck"]
const SERVICE_CARS := ["police", "ambulance", "firetruck", "garbage-truck"]
const SPEED := 7.0
const LANE := 0.9
const AVENUE_LANE := 1.55
const MAX_CARS := 70

var city: City
var _cars: Array[Dictionary] = []   # {node, path: PackedVector2Array, i, t, wander}
var _scenes: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _overlay: MultiMeshInstance3D


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 99
	city.commute.updated.connect(func() -> void:
		if _overlay and _overlay.visible:
			_refresh_overlay())


func _scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		_scenes[name] = load("res://assets/vehicles/%s.glb" % name)
	return _scenes[name]


func count() -> int:
	return _cars.size()


func _process(delta: float) -> void:
	if city == null:
		return
	var mult: float = SimClock.SPEEDS[city.clock.speed] if not city.showcase else 1.0
	if mult <= 0.0:
		return
	_balance_count()
	var grid := city.buildings.grid
	for i in range(_cars.size() - 1, -1, -1):
		var c := _cars[i]
		var path: PackedVector2Array = c.path
		var a_cell := Vector2i(path[c.i])
		var b_cell := Vector2i(path[c.i + 1])
		if not city.infrastructure.connected.has(b_cell) or not city.infrastructure.connected.has(a_cell):
			_remove(i)
			continue
		# Jammed cells are crawled through.
		var r := city.commute.ratio_at(b_cell)
		var slow := 1.0 / (1.0 + 2.2 * maxf(r - 0.7, 0.0))
		c.t += delta * SPEED * minf(mult, 2.0) * slow / CityGrid.CELL
		var arrived := false
		while c.t >= 1.0:
			c.t -= 1.0
			c.i += 1
			if c.i >= (c.path as PackedVector2Array).size() - 1:
				if c.wander:
					_extend_wander(c)
					if (c.path as PackedVector2Array).size() < 2:
						arrived = true
						break
				else:
					arrived = true
					break
		if arrived:
			_remove(i)
			continue
		path = c.path
		var a := grid.cell_to_world(Vector2i(path[c.i]))
		var b := grid.cell_to_world(Vector2i(path[c.i + 1]))
		var dir := (b - a).normalized() if b != a else Vector3.FORWARD
		var right := Vector3(-dir.z, 0, dir.x)
		var road := city.buildings.building_at(Vector2i(path[c.i + 1]))
		var lane := AVENUE_LANE if road and road.level >= 2 else LANE
		var node: Node3D = c.node
		node.position = a.lerp(b, c.t) + right * lane + Vector3(0, 0.1, 0)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))


func _balance_count() -> void:
	var roads: Array = city.infrastructure.connected.keys()
	var want := 0
	if roads.size() > 3:
		var activity := city.daynight.activity() if city.daynight else 0.6
		var base := city.commute.commuters / 6.0 if not city.showcase else 300.0 / 6.0
		if base < 1.0:
			base = city.population.population / 14.0
		var cap := [30, 50, MAX_CARS][clampi(Game.graphics_quality, 0, 2)] as int
		want = mini(mini(int(base * activity) + 2, cap), roads.size() / 2)
	while _cars.size() > want:
		_remove(_cars.size() - 1)
	var tries := 0
	while _cars.size() < want and tries < 4:
		tries += 1
		var path := city.commute.sample_route(_rng) if _rng.randf() > 0.15 else PackedVector2Array()
		var wander := path.size() < 2
		if wander:
			var start: Vector2i = roads[_rng.randi() % roads.size()]
			path = PackedVector2Array([Vector2(start)])
		var c := {"path": path, "i": 0, "t": 0.0, "wander": wander}
		if wander:
			_extend_wander(c)
			if (c.path as PackedVector2Array).size() < 2:
				continue
		var name: String = SERVICE_CARS[_rng.randi() % SERVICE_CARS.size()] if wander and _rng.randf() < 0.4 else CARS[_rng.randi() % CARS.size()]
		c["node"] = _make_car(name)
		_cars.append(c)


## Wandering vehicles (services, deliveries) pick a few junctions ahead at random.
func _extend_wander(c: Dictionary) -> void:
	var path: PackedVector2Array = c.path
	var keep := path.slice(maxi(c.i, 0))
	c.i = 0
	var cur := Vector2i(keep[keep.size() - 1])
	var heading: Vector2i = Vector2i(keep[keep.size() - 1] - keep[keep.size() - 2]) if keep.size() >= 2 else BuildingManager.NEIGHBOURS[_rng.randi() % 4]
	for n in 6:
		var options: Array[Vector2i] = []
		for o: Vector2i in BuildingManager.NEIGHBOURS:
			if o != -heading and city.infrastructure.connected.has(cur + o):
				options.append(cur + o)
		var nxt := cur - heading
		if not options.is_empty():
			nxt = (cur + heading) if options.has(cur + heading) and _rng.randf() < 0.6 else options[_rng.randi() % options.size()]
		if not city.infrastructure.connected.has(nxt):
			break
		heading = nxt - cur
		cur = nxt
		keep.append(Vector2(cur))
	c.path = keep


static var _car_meshes: Dictionary = {}   # car model -> merged ArrayMesh (body, wheels, headlights)


## One mesh per car model: all its parts merged by material, headlights included, so a car
## is one object to draw instead of six or seven.
func _car_mesh(name: String) -> Mesh:
	if _car_meshes.has(name):
		return _car_meshes[name]
	var node := _scene(name).instantiate() as Node3D
	var tools: Dictionary = {}   # Material -> SurfaceTool
	var order: Array[Material] = []
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var t := mi.transform
		var p := mi.get_parent()
		while p != node and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			if not tools.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
				order.append(mat)
			(tools[mat] as SurfaceTool).append_from(mi.mesh, si, t)
	# Headlights (dark by day, glow at night).
	var box := BuildingVisuals.local_aabb(node)
	var lamp := StylesCivic.lamp_material()
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var m := BoxMesh.new()
		m.size = Vector3(0.14, 0.08, 0.04)
		lst.append_from(m, 0, Transform3D(Basis(), Vector3(box.get_center().x + side * box.size.x * 0.3, box.position.y + box.size.y * 0.32, box.end.z + 0.01)))
	var out := ArrayMesh.new()
	for mat in order:
		(tools[mat] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	lst.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, lamp)
	node.free()
	_car_meshes[name] = out
	return out


func _make_car(name: String) -> Node3D:
	var node := Node3D.new()
	node.scale = Vector3.ONE * 1.25
	var mi := MeshInstance3D.new()
	mi.mesh = _car_mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 320.0
	node.add_child(mi)
	add_child(node)
	return node


func _remove(i: int) -> void:
	(_cars[i].node as Node3D).queue_free()
	_cars.remove_at(i)


# ---------------------------------------------------------------- traffic map layer
func show_overlay(on: bool) -> void:
	if on and _overlay == null:
		var quad := PlaneMesh.new()
		quad.size = Vector2(CityGrid.CELL * 0.92, CityGrid.CELL * 0.92)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		quad.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = quad
		_overlay = MultiMeshInstance3D.new()
		_overlay.multimesh = mm
		_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_overlay)
	if _overlay:
		_overlay.visible = on
		if on:
			_refresh_overlay()


static func congestion_color(r: float) -> Color:
	if r < 0.6:
		return Color(0.25, 0.85, 0.4).lerp(Color(1.0, 0.85, 0.2), r / 0.6)
	return Color(1.0, 0.85, 0.2).lerp(Color(0.95, 0.15, 0.15), clampf((r - 0.6) / 0.6, 0.0, 1.0))


func _refresh_overlay() -> void:
	var cells: Array = city.infrastructure.connected.keys()
	var mm := _overlay.multimesh
	mm.instance_count = cells.size()
	var grid := city.buildings.grid
	for i in cells.size():
		var c: Vector2i = cells[i]
		mm.set_instance_transform(i, Transform3D(Basis(), grid.cell_to_world(c) + Vector3(0, 0.32, 0)))
		var col := congestion_color(city.commute.ratio_at(c))
		col.a = 0.75
		mm.set_instance_color(i, col)
