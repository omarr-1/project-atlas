class_name Pedestrians
extends Node3D
## Citizens walking on the sidewalks. Every walker has an identity (name, home, job, mood,
## opinion — see NpcManager) and can be clicked. The named characters of NpcManager walk here
## too, wearing coloured caps, with a "!" above their head when they have a request.
## Everyone is drawn with four MultiMeshes (torso, head, left leg, right leg), so even
## a few hundred walkers cost only four draw calls. Their number follows the population.
## Walkers stay on one side of the street, pick a random way at each junction and
## swing their legs and arms while they walk. Hidden when the camera is far away.
## Close to the camera, walkers (and always the named characters) are drawn as animated
## Kenney Mini Characters instead ("avatars", a small pool reassigned twice a second).

const MAX_PEOPLE := 220
const SPEED := 1.4             # m/s at game speed 1
const SIDEWALK := 1.62         # distance from the road centre line
const HIDE_DISTANCE := 230.0   # camera distance above which walkers are not drawn
const SCALE := 1.15            # a little bigger than life so they read from the city camera
const AVATARS := 32            # animated characters near the camera
const AVATAR_HEIGHT := 2.0     # metres (same as the blocky walkers × SCALE)
const AVATAR_RANGE := 70.0     # only walkers this close to the camera focus get one
const CITIZEN_MODELS := ["character-female-a", "character-male-a", "character-female-b", "character-male-b",
	"character-female-c", "character-male-c", "character-female-d", "character-male-d", "character-female-e",
	"character-male-e", "character-female-f", "character-male-f"]
## One model per NpcManager character (same order).
const NPC_MODELS := ["character-worker", "character-female-b", "character-male-c", "character-female-d",
	"character-male-e", "character-female-f"]

const SHIRTS := [Color(0.85, 0.25, 0.22), Color(0.2, 0.45, 0.85), Color(0.95, 0.8, 0.25), Color(0.25, 0.65, 0.4),
	Color(0.92, 0.92, 0.9), Color(0.35, 0.35, 0.4), Color(0.85, 0.5, 0.2), Color(0.6, 0.35, 0.7), Color(0.4, 0.75, 0.8)]
const PANTS := [Color(0.15, 0.18, 0.28), Color(0.25, 0.25, 0.27), Color(0.45, 0.38, 0.3), Color(0.2, 0.3, 0.45)]
const SKIN := [Color(0.98, 0.82, 0.68), Color(0.87, 0.68, 0.52), Color(0.66, 0.47, 0.33), Color(0.45, 0.3, 0.2)]

var city: City
var _people: Array[Dictionary] = []   # {from, to, t, side, phase, pos, yaw, speed}
var _rng := RandomNumberGenerator.new()
var _torso: MultiMeshInstance3D
var _head: MultiMeshInstance3D
var _leg_l: MultiMeshInstance3D
var _leg_r: MultiMeshInstance3D
var _colors_dirty := false
var _hat: MultiMeshInstance3D
var _markers: Dictionary = {}       # npc id -> Label3D
var _bubbles: Array[Label3D] = []
var _bubble_owner: Array[int] = [-1, -1]
var _bubble_time: Array[float] = [0.0, 0.0]
var _bubble_timer := 2.0
var _ring: MeshInstance3D
var _next_id := 1
var _npcs_spawned := false
var _avatar_pool: Array[Dictionary] = []   # {node, anim, model, person}
var _avatar_timer := 0.0
var _scenes: Dictionary = {}
## id of the clicked walker (-1 = none).
var selected_id := -1


func setup(p_city: City) -> void:
	city = p_city
	_rng.seed = 314
	_torso = _make_layer(_box(Vector3(0.42, 0.62, 0.26)))
	var head := SphereMesh.new()
	head.radius = 0.15
	head.height = 0.3
	head.radial_segments = 8
	head.rings = 4
	_head = _make_layer(head)
	_leg_l = _make_layer(_box(Vector3(0.15, 0.8, 0.17), Vector3(0, -0.4, 0)))
	_leg_r = _make_layer(_box(Vector3(0.15, 0.8, 0.17), Vector3(0, -0.4, 0)))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.16
	cap.bottom_radius = 0.19
	cap.height = 0.16
	cap.radial_segments = 10
	_hat = _make_layer(cap, NpcManager.CHARACTERS.size())
	for c: Dictionary in NpcManager.CHARACTERS:
		var l := _label(52, UIKit.WARN)
		l.text = "!"
		_markers[c.id] = l
	for i in 2:
		var b := _label(22, Color(1, 1, 1))
		b.width = 300.0
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubbles.append(b)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	torus.rings = 24
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = UIKit.ACCENT
	rm.no_depth_test = true
	torus.material = rm
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.visible = false
	add_child(_ring)


func _label(size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0009
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.04, 0.12, 0.25)
	l.visible = false
	add_child(l)
	return l

## A box whose pivot is offset (legs swing from the hip).
static func _box(size: Vector3, offset: Vector3 = Vector3.ZERO) -> Mesh:
	var b := BoxMesh.new()
	b.size = size
	if offset == Vector3.ZERO:
		return b
	var st := SurfaceTool.new()
	st.append_from(b, 0, Transform3D(Basis(), offset))
	return st.commit()


func _make_layer(mesh: Mesh, instances: int = MAX_PEOPLE) -> MultiMeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = instances
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func count() -> int:
	return _people.size()


func _process(delta: float) -> void:
	if city == null:
		return
	var far := city.camera_rig.distance > HIDE_DISTANCE
	visible = not far
	var mult: float = SimClock.SPEEDS[city.clock.speed] if not city.showcase else 1.0
	_balance_count()
	if far:
		return
	if mult <= 0.0:
		_avatar_timer -= delta
		if _avatar_timer <= 0.0:
			_avatar_timer = 0.5
			_assign_avatars()
		_upload()
		_update_overlays(delta)
		return
	var grid := city.buildings.grid
	var step := delta * SPEED * minf(mult, 3.0)
	for i in range(_people.size() - 1, -1, -1):
		var p := _people[i]
		if not city.infrastructure.connected.has(p.to):
			if p.has("npc"):
				_respawn(p)
				continue
			_people.remove_at(i)
			_colors_dirty = true
			continue
		p.t += step * float(p.speed) / CityGrid.CELL
		if p.t >= 1.0:
			p.t -= 1.0
			var nxt := _next(p.to, p.to - p.from)
			p.from = p.to
			p.to = nxt
		var a := grid.cell_to_world(p.from)
		var b := grid.cell_to_world(p.to)
		var dir := (b - a).normalized() if b != a else Vector3.FORWARD
		var right := Vector3(-dir.z, 0, dir.x)
		var target := a.lerp(b, p.t) + right * SIDEWALK * float(p.side)
		# Smooth corners instead of teleporting across the street.
		var k := 1.0 - exp(-6.0 * delta * minf(mult, 3.0))
		p.pos = (p.pos as Vector3).lerp(target, k)
		p.yaw = lerp_angle(float(p.yaw), atan2(dir.x, dir.z), k)
		p.phase = float(p.phase) + step * float(p.speed) * 4.2
	_avatar_timer -= delta
	if _avatar_timer <= 0.0:
		_avatar_timer = 0.5
		_assign_avatars()
	_upload()
	_update_overlays(delta)


# ---------------------------------------------------------------- animated avatars
func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var path := "res://assets/people/%s.glb" % model
		_scenes[model] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[model]


func _model_of(p: Dictionary) -> String:
	if p.has("npc"):
		return NPC_MODELS[int(p.hat) % NPC_MODELS.size()]
	return CITIZEN_MODELS[int(p.id) % CITIZEN_MODELS.size()]


## Which walkers get an animated avatar: the named characters, then the nearest to the camera.
func _assign_avatars() -> void:
	if _scene(CITIZEN_MODELS[0]) == null:
		return
	var focus := city.camera_rig.target
	var near: Array = []
	for i in _people.size():
		var p := _people[i]
		var d := (p.pos as Vector3).distance_to(focus)
		if p.has("npc") or d < AVATAR_RANGE:
			near.append([-1.0 if p.has("npc") else d, int(p.id)])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var wanted := {}
	for e: Array in near.slice(0, AVATARS):
		wanted[int(e[1])] = true
	# Avatars no longer wanted go back to a hidden spare pool (re-used, never freed: creating
	# a skinned character costs a few milliseconds, which showed up as stutter).
	var by_person := {}
	for av in _avatar_pool:
		if wanted.has(int(av.person)):
			by_person[int(av.person)] = av
		else:
			(av.node as Node3D).visible = false
			if av.anim:
				(av.anim as AnimationPlayer).pause()
			if not _spare.has(av.model):
				_spare[av.model] = []
			(_spare[av.model] as Array).append(av)
	_avatar_pool.clear()
	var created := 0
	for id: int in wanted:
		if by_person.has(id):
			_avatar_pool.append(by_person[id])
			continue
		var p := person(id)
		var model := _model_of(p)
		var av: Dictionary = {}
		if _spare.has(model) and not (_spare[model] as Array).is_empty():
			av = (_spare[model] as Array).pop_back()
		else:
			# At most a few new characters per update, so the cost is spread over time.
			if created >= MAX_NEW_AVATARS:
				continue
			var scene := _scene(model)
			if scene == null:
				continue
			var node := scene.instantiate() as Node3D
			add_child(node)
			created += 1
			var anim: AnimationPlayer = null
			var aps := node.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				anim = aps[0]
			av = {"node": node, "anim": anim, "model": model}
		av.person = id
		(av.node as Node3D).visible = true
		if av.anim:
			(av.anim as AnimationPlayer).play("walk")
			(av.anim as AnimationPlayer).seek(randf() * 0.8)
		_avatar_pool.append(av)
	_avatar_ids.clear()
	for av in _avatar_pool:
		_avatar_ids[int(av.person)] = av


var _avatar_ids: Dictionary = {}   # person id -> avatar
var _spare: Dictionary = {}        # model -> Array of hidden avatars ready for re-use
const MAX_NEW_AVATARS := 3


func _upload() -> void:
	var n := _people.size()
	var walking := city.clock.speed > 0 or city.showcase
	for layer: MultiMeshInstance3D in [_torso, _head, _leg_l, _leg_r]:
		layer.multimesh.visible_instance_count = n
	var recolor := _colors_dirty
	_colors_dirty = false
	for i in n:
		var p := _people[i]
		if recolor:
			_paint(i, p)
		var base := Transform3D(Basis(Vector3.UP, float(p.yaw)).scaled(Vector3.ONE * SCALE), p.pos)
		var av: Dictionary = _avatar_ids.get(int(p.id), {})
		if not av.is_empty():
			# Drawn by its animated avatar: hide the blocky body.
			var node := av.node as Node3D
			node.transform = Transform3D(Basis(Vector3.UP, float(p.yaw)).scaled(Vector3.ONE * _avatar_scale()), p.pos)
			var anim := av.anim as AnimationPlayer
			if anim:
				var clip := "walk" if walking else "idle"
				if anim.current_animation != clip:
					anim.play(clip)
				anim.speed_scale = float(p.speed) * (minf(float(SimClock.SPEEDS[city.clock.speed]), 3.0) if not city.showcase else 1.0) if walking else 1.0
			var hidden := Transform3D(Basis().scaled(Vector3.ZERO), p.pos)
			for layer: MultiMeshInstance3D in [_torso, _head, _leg_l, _leg_r]:
				layer.multimesh.set_instance_transform(i, hidden)
			if p.has("npc"):
				_hat.multimesh.set_instance_transform(int(p.hat), Transform3D(Basis().scaled(Vector3.ZERO), p.pos))
			continue
		var swing := sin(float(p.phase)) * 0.55
		var bob := absf(cos(float(p.phase))) * 0.05
		_torso.multimesh.set_instance_transform(i, base * Transform3D(Basis(), Vector3(0, 1.12 + bob, 0)))
		_head.multimesh.set_instance_transform(i, base * Transform3D(Basis(), Vector3(0, 1.6 + bob, 0)))
		_leg_l.multimesh.set_instance_transform(i, base * Transform3D(Basis(Vector3.RIGHT, swing), Vector3(-0.11, 0.82 + bob, 0)))
		_leg_r.multimesh.set_instance_transform(i, base * Transform3D(Basis(Vector3.RIGHT, -swing), Vector3(0.11, 0.82 + bob, 0)))
		if p.has("npc"):
			_hat.multimesh.set_instance_transform(int(p.hat), base * Transform3D(Basis(), Vector3(0, 1.79 + bob, 0)))


func _next(cell: Vector2i, heading: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for o: Vector2i in BuildingManager.NEIGHBOURS:
		if o == -heading:
			continue
		if city.infrastructure.connected.has(cell + o):
			options.append(cell + o)
	if options.is_empty():
		return cell - heading
	if options.has(cell + heading) and _rng.randf() < 0.55:
		return cell + heading
	return options[_rng.randi() % options.size()]


func _balance_count() -> void:
	var roads: Array = city.infrastructure.connected.keys()
	var want := 0
	if roads.size() > 3:
		var pop := city.population.population if not city.showcase else 500.0
		var activity := city.daynight.activity() if city.daynight else 0.6
		want = mini(mini(int(pop / 4.0 * (0.35 + 0.65 * activity)), MAX_PEOPLE), roads.size() * 3)
	if not _npcs_spawned and roads.size() > 3 and not city.showcase:
		_spawn_npcs(roads)
	want += _npc_count()
	if _people.size() > want:
		_people.resize(want)
	var tries := 0
	while _people.size() < want and tries < 6:
		tries += 1
		var start: Vector2i = roads[_rng.randi() % roads.size()]
		var heading: Vector2i = BuildingManager.NEIGHBOURS[_rng.randi() % 4]
		var nxt := _next(start, heading)
		var i := _people.size()
		var pos := city.buildings.grid.cell_to_world(start)
		var p := {"from": start, "to": nxt, "t": _rng.randf(), "side": 1 if _rng.randf() < 0.5 else -1,
			"phase": _rng.randf() * TAU, "pos": pos, "yaw": 0.0, "speed": _rng.randf_range(0.8, 1.2),
			"shirt": SHIRTS[_rng.randi() % SHIRTS.size()], "skin": SKIN[_rng.randi() % SKIN.size()],
			"pants": PANTS[_rng.randi() % PANTS.size()], "id": _next_id}
		_next_id += 1
		p["who"] = city.npcs.make_citizen(_rng)
		_people.append(p)
		_paint(i, p)


func _paint(i: int, p: Dictionary) -> void:
	_torso.multimesh.set_instance_color(i, p.shirt)
	_head.multimesh.set_instance_color(i, p.skin)
	_leg_l.multimesh.set_instance_color(i, p.pants)
	_leg_r.multimesh.set_instance_color(i, p.pants)


# ---------------------------------------------------------------- named characters
func _npc_count() -> int:
	return NpcManager.CHARACTERS.size() if _npcs_spawned else 0


func _spawn_npcs(roads: Array) -> void:
	_npcs_spawned = true
	var list: Array[Dictionary] = []
	for i in NpcManager.CHARACTERS.size():
		var c: Dictionary = NpcManager.CHARACTERS[i]
		var p := {"t": 0.0, "side": 1, "phase": 0.0, "pos": Vector3.ZERO, "yaw": 0.0, "speed": 0.85,
			"shirt": c.shirt, "skin": SKIN[i % SKIN.size()], "pants": PANTS[i % PANTS.size()],
			"id": _next_id, "npc": c.id, "hat": i}
		_next_id += 1
		_respawn(p)
		_hat.multimesh.set_instance_color(i, c.hat)
		list.append(p)
	_hat.multimesh.visible_instance_count = list.size()
	list.append_array(_people)
	_people = list
	_colors_dirty = true


func _respawn(p: Dictionary) -> void:
	var roads: Array = city.infrastructure.connected.keys()
	if roads.is_empty():
		return
	var start: Vector2i = roads[_rng.randi() % roads.size()]
	p.from = start
	p.to = _next(start, BuildingManager.NEIGHBOURS[_rng.randi() % 4])
	p.pos = city.buildings.grid.cell_to_world(start)


# ---------------------------------------------------------------- picking & overlays
func person(id: int) -> Dictionary:
	for p in _people:
		if int(p.id) == id:
			return p
	return {}


func position_of(id: int) -> Variant:
	var p := person(id)
	return null if p.is_empty() else p.pos


## id of the walker under the mouse (or -1).
func pick(screen: Vector2) -> int:
	if not visible:
		return -1
	var cam := city.camera_rig.camera
	var best := -1
	var best_d := 26.0
	for p in _people:
		var head: Vector3 = (p.pos as Vector3) + Vector3.UP * 1.2 * SCALE
		if cam.is_position_behind(head):
			continue
		var d := cam.unproject_position(head).distance_to(screen)
		if p.has("npc"):
			d *= 0.7   # named characters are easier to hit
		if d < best_d:
			best_d = d
			best = int(p.id)
	return best


func select(id: int) -> void:
	selected_id = id
	_ring.visible = id >= 0


func _update_overlays(delta: float) -> void:
	# Selection ring under the clicked walker.
	if selected_id >= 0:
		var sp := person(selected_id)
		if sp.is_empty():
			select(-1)
		else:
			_ring.position = (sp.pos as Vector3) + Vector3.UP * 0.12
	# "!" / "..." above the named characters.
	for p in _people:
		if not p.has("npc"):
			continue
		var l: Label3D = _markers[p.npc]
		var m := city.npcs.marker(p.npc)
		l.visible = m != ""
		l.text = m
		l.position = (p.pos as Vector3) + Vector3.UP * 2.75
	# Speech bubbles: now and then a nearby citizen says what they think.
	var near := city.camera_rig.distance < 120.0
	for i in _bubbles.size():
		var b := _bubbles[i]
		_bubble_time[i] -= delta
		var owner := person(_bubble_owner[i]) if _bubble_owner[i] >= 0 else {}
		if _bubble_time[i] <= 0.0 or owner.is_empty() or not near:
			b.visible = false
			_bubble_owner[i] = -1
			continue
		b.position = (owner.pos as Vector3) + Vector3.UP * 2.45
	_bubble_timer -= delta
	if _bubble_timer > 0.0 or not near or _people.is_empty():
		return
	_bubble_timer = _rng.randf_range(2.5, 4.5)
	var slot := _bubble_owner.find(-1)
	if slot < 0:
		return
	var cam := city.camera_rig.camera
	var vp := get_viewport().get_visible_rect()
	for tries in 8:
		var p: Dictionary = _people[_rng.randi() % _people.size()]
		if p.has("npc") or not p.has("who") or cam.is_position_behind(p.pos):
			continue
		if not vp.grow(-80).has_point(cam.unproject_position(p.pos)):
			continue
		_bubble_owner[slot] = int(p.id)
		_bubble_time[slot] = 4.5
		_bubbles[slot].text = "\"%s\"" % city.npcs.thought_for(p.who)
		_bubbles[slot].visible = true
		return


static var _avatar_scale_cache := 0.0


## Scale that makes a Mini Character AVATAR_HEIGHT metres tall.
func _avatar_scale() -> float:
	if _avatar_scale_cache <= 0.0:
		var sc := _scene(CITIZEN_MODELS[0])
		var h := 1.0
		if sc:
			var n := sc.instantiate() as Node3D
			h = BuildingVisuals.local_aabb(n).size.y
			n.free()
		_avatar_scale_cache = AVATAR_HEIGHT / maxf(h, 0.1)
	return _avatar_scale_cache
