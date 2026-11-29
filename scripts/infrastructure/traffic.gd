class_name Traffic
extends Node3D
## Ambient traffic (visual only — the game does not simulate traffic jams).
## Cars wander along the connected road network on the right-hand lane; their number follows
## the population. They stop while the game is paused and speed up with the game speed.

const CARS := ["sedan", "sedan-sports", "suv", "suv-luxury", "taxi", "van", "hatchback-sports", "delivery", "truck"]
const SERVICE_CARS := ["police", "ambulance", "firetruck", "garbage-truck"]
const SPEED := 7.0
const LANE := 0.9
const MAX_CARS := 60

var city: City
var _cars: Array[Dictionary] = []   # {node, from, to, t}
var _scenes: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 99


func _scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		_scenes[name] = load("res://assets/vehicles/%s.glb" % name)
	return _scenes[name]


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
		if not city.infrastructure.connected.has(c.to):
			_remove(i)
			continue
		c.t += delta * SPEED * minf(mult, 2.0) / CityGrid.CELL
		if c.t >= 1.0:
			c.t -= 1.0
			var nxt := _next(c.to, c.to - c.from)
			c.from = c.to
			c.to = nxt
		var a := grid.cell_to_world(c.from)
		var b := grid.cell_to_world(c.to)
		var dir := (b - a).normalized() if b != a else Vector3.FORWARD
		var right := Vector3(-dir.z, 0, dir.x)
		var node: Node3D = c.node
		node.position = a.lerp(b, c.t) + right * LANE + Vector3(0, 0.1, 0)
		var target_yaw := atan2(dir.x, dir.z)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, 1.0 - exp(-10.0 * delta))


func _next(cell: Vector2i, heading: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for o: Vector2i in BuildingManager.NEIGHBOURS:
		var n := cell + o
		if o == -heading:
			continue
		if city.infrastructure.connected.has(n):
			options.append(n)
	if options.is_empty():
		return cell - heading  # dead end: U-turn
	# Prefer going straight.
	if options.has(cell + heading) and _rng.randf() < 0.6:
		return cell + heading
	return options[_rng.randi() % options.size()]


func _balance_count() -> void:
	var roads: Array = city.infrastructure.connected.keys()
	var want := 0
	if roads.size() > 3:
		var pop := city.population.population if not city.showcase else 400.0
		want = mini(mini(int(pop / 12.0), MAX_CARS), roads.size() / 2)
	while _cars.size() > want:
		_remove(_cars.size() - 1)
	var tries := 0
	while _cars.size() < want and tries < 5:
		tries += 1
		var start: Vector2i = roads[_rng.randi() % roads.size()]
		var heading: Vector2i = BuildingManager.NEIGHBOURS[_rng.randi() % 4]
		var nxt := _next(start, heading)
		if nxt == start - heading and not city.infrastructure.connected.has(nxt):
			continue
		var name: String = SERVICE_CARS[_rng.randi() % SERVICE_CARS.size()] if _rng.randf() < 0.08 else CARS[_rng.randi() % CARS.size()]
		var node := _scene(name).instantiate() as Node3D
		node.scale = Vector3.ONE * 1.25
		for gi in node.find_children("*", "GeometryInstance3D", true, false):
			var g := gi as GeometryInstance3D
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.visibility_range_end = 320.0
		add_child(node)
		_cars.append({"node": node, "from": start, "to": nxt, "t": _rng.randf()})


func _remove(i: int) -> void:
	(_cars[i].node as Node3D).queue_free()
	_cars.remove_at(i)
