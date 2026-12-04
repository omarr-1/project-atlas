class_name BuilderManager
extends Node
## Clash-style builders. Every new building and every upgrade needs a free builder for a while
## (a timer in game seconds: pausing stops it, fast-forward speeds it up). You start with
## FREE_BUILDERS; each Builder's Hut adds one. A correct maths answer halves the time left.

signal jobs_changed
signal job_finished(b: Building, kind: String)

const FREE_BUILDERS := 2
const MAX_BUILDERS := 5

var city: City
## Active jobs: {uid, kind ("build"/"upgrade"), total, left}
var jobs: Array[Dictionary] = []


func setup(p_city: City) -> void:
	city = p_city
	city.buildings.building_removed.connect(func(b: Building) -> void:
		var before := jobs.size()
		jobs = jobs.filter(func(j: Dictionary) -> bool: return int(j.uid) != b.uid)
		if jobs.size() != before:
			jobs_changed.emit())


func total() -> int:
	var n := FREE_BUILDERS
	for b: Building in city.buildings.buildings.values():
		if b.def.id == &"builder_hut" and not b.under_construction():
			n += 1
	return mini(n, MAX_BUILDERS)


func busy() -> int:
	return jobs.size()


func free_count() -> int:
	return maxi(total() - busy(), 0)


func job_of(b: Building) -> Dictionary:
	for j in jobs:
		if int(j.uid) == b.uid:
			return j
	return {}


## Starts constructing a freshly placed building (the building doesn't work until it's done).
func start_build(b: Building) -> void:
	var t := TownHallRules.build_time(b.def)
	if t <= 0.0:
		return
	_add(b, "build", t)


## Starts an upgrade to the next level (the building keeps working meanwhile).
func start_upgrade(b: Building) -> void:
	_add(b, "upgrade", TownHallRules.upgrade_time(b.def, b.level))


func _add(b: Building, kind: String, t: float) -> void:
	jobs.append({"uid": b.uid, "kind": kind, "total": t, "left": t})
	b.job_kind = kind
	b.job_progress = 0.0
	b.refresh_job_visual()
	jobs_changed.emit()


func _process(delta: float) -> void:
	if city == null or jobs.is_empty():
		return
	var speed: float = SimClock.SPEEDS[city.clock.speed]
	if speed <= 0.0:
		return
	advance(delta * speed)


## Advances every job by `seconds` of game time.
func advance(seconds: float) -> void:
	var done: Array[Dictionary] = []
	for j in jobs:
		j.left = maxf(float(j.left) - seconds, 0.0)
		var b: Building = city.buildings.buildings.get(int(j.uid))
		if b == null:
			continue
		var p := 1.0 - float(j.left) / maxf(float(j.total), 0.001)
		# Re-draw the scaffold now and then, not every frame.
		if int(p * 10.0) != int(b.job_progress * 10.0):
			b.job_progress = p
			b.refresh_job_visual()
		b.job_progress = p
		if float(j.left) <= 0.0:
			done.append(j)
	for j in done:
		_finish(j)


## Halves the time left (a correct speed-up answer). Returns seconds saved.
func speed_up(b: Building) -> float:
	var j := job_of(b)
	if j.is_empty():
		return 0.0
	var saved := float(j.left) * 0.5
	if float(j.left) < 15.0:
		saved = float(j.left)
	j.left = float(j.left) - saved
	if float(j.left) <= 0.0:
		_finish(j)
	return saved


## Finishes every job at once (tests, tools).
func finish_all() -> void:
	for j in jobs.duplicate():
		_finish(j)


func _finish(j: Dictionary) -> void:
	if not jobs.has(j):
		return
	jobs.erase(j)
	var b: Building = city.buildings.buildings.get(int(j.uid))
	if b:
		var kind := String(j.kind)
		b.job_kind = ""
		b.job_progress = 0.0
		if kind == "upgrade":
			b.level += 1
		b.refresh_job_visual()
		b.celebrate(kind)
		city.xp.add(int(maxf(10.0, (TownHallRules.upgrade_cost(b.def, b.level) if kind == "upgrade" else b.def.build_cost) / 40.0)),
			"%s %s" % [b.def.display_name, "level %d" % b.level if kind == "upgrade" else "built"])
		if kind == "upgrade":
			city.notify("%s reached level %d!" % [b.def.display_name, b.level], "good")
			if b.def.id == &"town_hall":
				city.notify("Town Hall %d: new buildings and higher levels unlocked!" % b.level, "good")
		Sound.play("success")
		job_finished.emit(b, kind)
		city.buildings.building_moved.emit(b)   # networks, capacities and panels refresh
	jobs_changed.emit()


func serialize() -> Array:
	var out := []
	for j in jobs:
		out.append({"uid": int(j.uid), "kind": String(j.kind), "total": float(j.total), "left": float(j.left)})
	return out


func deserialize(data: Array, uid_map: Dictionary) -> void:
	jobs.clear()
	for e: Dictionary in data:
		var uid := int(uid_map.get(int(e.get("uid", -1)), -1))
		var b: Building = city.buildings.buildings.get(uid)
		if b == null:
			continue
		jobs.append({"uid": uid, "kind": String(e.get("kind", "build")), "total": float(e.get("total", 10.0)), "left": float(e.get("left", 0.0))})
		b.job_kind = String(e.get("kind", "build"))
		b.job_progress = 1.0 - float(e.get("left", 0.0)) / maxf(float(e.get("total", 1.0)), 0.001)
		b.refresh_job_visual()
	jobs_changed.emit()
