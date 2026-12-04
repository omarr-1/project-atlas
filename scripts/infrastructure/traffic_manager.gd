class_name TrafficManager
extends Node
## Commuting simulation. Every working citizen travels from their home to a job and back:
## workers leave each home building, are spread over the reachable workplaces (more jobs and a
## shorter trip attract more of them) and follow the quickest route on the road network.
## Each road cell counts how many commuters pass per day; volume / capacity is its congestion.
##
## Congestion feeds back:
## - routes avoid jammed roads (so a second, parallel road really takes traffic away),
## - workplaces on a jammed street lose productivity (staff arrive late),
## - long commutes make citizens unhappy (the "Traffic" line in satisfaction).
## Avenues (upgraded roads) carry ~2.5× more and are a bit faster.
##
## Routing is spread over days: a few origins are recomputed each day (round-robin) and their
## contributions cached, so the cost per day stays small whatever the city size.

signal updated

const CAPACITY_ROAD := 200.0
const CAPACITY_AVENUE := 500.0
const COST_ROAD := 10
const COST_AVENUE := 7
const MINUTES_PER_COST := 0.06        # 10 cost units = 0.6 minutes per cell at free flow
const MINUTES_FIXED := 4.0            # leaving home, parking, walking in
const ORIGINS_PER_DAY := 12
const DESTINATIONS_PER_ORIGIN := 8
const BUCKETS := 64                   # > max cost of one cell

var city: City
## cell -> commuters per day
var volume: Dictionary = {}
## cell -> volume / capacity
var ratio: Dictionary = {}
var avg_commute := 0.0                # minutes, one way
var commuters := 0.0
var congested_cells := 0              # cells over capacity
var worst_ratio := 0.0

var _w := 0
var _h := 0
var _o := Vector2i.ZERO                # grid origin: index i <-> cell (i % _w, i / _w) + _o
var _road := PackedByteArray()        # 0 none, 1 road, 2 avenue (connected cells only)
var _penalty := PackedInt32Array()
var _dist := PackedInt32Array()
var _parent := PackedInt32Array()
var _origins: Array[Dictionary] = []  # {cell:int, workers:float}
var _dests: Array[Dictionary] = []    # {cell:int, jobs:float}
var _contrib: Dictionary = {}         # origin cell -> {cells: PackedInt32Array, flows: PackedFloat32Array, minutes: float, workers: float, routes: Array}
var _cursor := 0
var _queue := 0                       # origins still to route (worked off a little every frame)
const FRAME_BUDGET_USEC := 1500       # time per frame for routing in normal play
var _dirty := true
var _refresh_days := 0


func setup(p_city: City) -> void:
	city = p_city
	_w = city.buildings.grid.size.x
	_h = city.buildings.grid.size.y
	_o = city.buildings.grid.origin
	_road.resize(_w * _h)
	_penalty.resize(_w * _h)
	_dist.resize(_w * _h)
	_parent.resize(_w * _h)
	_dist.fill(1 << 30)   # kept "unvisited"; each search resets only the cells it touched
	_parent.fill(-1)
	for s in [city.buildings.building_added, city.buildings.building_removed, city.buildings.building_moved]:
		(s as Signal).connect(func(_b: Building) -> void: _dirty = true)


func mark_dirty() -> void:
	_dirty = true


static func capacity_of(b: Building) -> float:
	return CAPACITY_AVENUE if b.level >= 2 else CAPACITY_ROAD


func capacity_at(cell: Vector2i) -> float:
	var b := city.buildings.building_at(cell)
	return capacity_of(b) if b and b.def.is_road() else CAPACITY_ROAD


## 0..1+ congestion at a road cell.
func ratio_at(cell: Vector2i) -> float:
	return float(ratio.get(cell, 0.0))


## Productivity factor for a workplace: staff stuck in jams arrive late.
func access_factor(b: Building) -> float:
	if b.def.jobs <= 0:
		return 1.0
	var c := _access_cell(b)
	if c < 0:
		return 1.0
	var r := float(ratio.get(_cell(c), 0.0))
	return 1.0 - 0.35 * clampf((r - 1.0) / 1.0, 0.0, 1.0)


## Satisfaction change from commuting (≤ 0).
func satisfaction_effect() -> float:
	if commuters < 1.0:
		return 0.0
	return -clampf((avg_commute - 12.0) * 0.6, 0.0, 10.0)


## Routes actually driven (lists of cells), for the visual cars.
func sample_route(rng: RandomNumberGenerator) -> PackedVector2Array:
	if _contrib.is_empty():
		return PackedVector2Array()
	# Pick an origin weighted by how many people leave from it.
	var keys := _contrib.keys()
	var fallback := PackedVector2Array()
	for tries in 8:
		var e: Dictionary = _contrib[keys[rng.randi() % keys.size()]]
		var routes: Array = e.routes
		if routes.is_empty():
			continue
		var r: PackedVector2Array = routes[rng.randi() % routes.size()]
		if rng.randf() < clampf(float(e.workers) / 40.0, 0.25, 1.0):
			return r
		fallback = r
	return fallback


# ---------------------------------------------------------------- daily update
func daily() -> void:
	_refresh_days += 1
	if _refresh_days >= 5 and not _dirty:
		# Employment shifts every day: refresh who commutes, routes follow over the next days.
		_refresh_days = 0
		_rebuild_network()
	if _dirty:
		_refresh_days = 0
		_rebuild_network()
		_dirty = false
		# Recompute everything right away after the network changed (small cities) or spread it out.
		_queue = mini(_origins.size(), 60)
	else:
		_queue += mini(ORIGINS_PER_DAY, _origins.size())
	_queue = mini(_queue, maxi(_origins.size(), 1) * 2)
	if city.sync_simulation:
		# Tools stepping many days at once (tests, CityBot): route everything now.
		while _queue > 0:
			_route_next()
			_queue -= 1
	_sum()


## Normal play: route a few origins per frame within a small time budget, so the work never
## lands on one frame (it used to take ~40 ms on a laptop at once).
func _process(_delta: float) -> void:
	if _queue <= 0 or city == null:
		return
	var t0 := Time.get_ticks_usec()
	while _queue > 0 and Time.get_ticks_usec() - t0 < FRAME_BUDGET_USEC:
		_route_next()
		_queue -= 1
	if _queue <= 0:
		_sum()


func _idx(c: Vector2i) -> int:
	return (c.y - _o.y) * _w + (c.x - _o.x)


func _cell(i: int) -> Vector2i:
	return Vector2i(i % _w, i / _w) + _o


func _rebuild_network() -> void:
	_road.fill(0)
	for c: Vector2i in city.infrastructure.connected:
		var b := city.buildings.building_at(c)
		_road[_idx(c)] = 2 if b and b.level >= 2 else 1
	var pop := city.population
	var employed := pop.employed
	var housing := 0.0
	var homes: Array[Building] = []
	_dests.clear()
	for b: Building in city.buildings.buildings.values():
		if b.def.is_road() or not city.infrastructure.has_access(b):
			continue
		if b.def.housing > 0 and not b.under_construction():
			homes.append(b)
			housing += b.def.housing * b.power()
		elif b.def.jobs > 0:
			var c := _access_cell(b)
			var jobs := b.def.jobs * b.power() * maxf(pop.staffing_of(b), 0.0)
			if c >= 0 and jobs > 0.5:
				_dests.append({"cell": c, "jobs": jobs})
	# Group homes by the road cell they open onto.
	var by_cell: Dictionary = {}
	for b in homes:
		var c := _access_cell(b)
		if c < 0:
			continue
		var w := employed * (b.def.housing * b.power()) / maxf(housing, 1.0)
		by_cell[c] = float(by_cell.get(c, 0.0)) + w
	_origins.clear()
	for c: int in by_cell:
		if float(by_cell[c]) > 0.2:
			_origins.append({"cell": c, "workers": float(by_cell[c])})
	# Drop cached routes of origins that no longer exist.
	for c: int in _contrib.keys():
		if not by_cell.has(c):
			_contrib.erase(c)
	_cursor = 0


## Road cell index a building opens onto (-1 = none).
func _access_cell(b: Building) -> int:
	var cells := b.cells()
	for c in cells:
		for o: Vector2i in BuildingManager.NEIGHBOURS:
			var n := c + o
			if not city.buildings.grid.in_map(n):
				continue
			if _road[_idx(n)] != 0:
				return _idx(n)
	return -1


func _route_next() -> void:
	if _origins.is_empty():
		return
	_cursor = _cursor % _origins.size()
	var o: Dictionary = _origins[_cursor]
	_cursor += 1
	_route_origin(int(o.cell), float(o.workers))


## Dijkstra (Dial's bucket queue) from one origin; spreads its workers over the best workplaces.
func _route_origin(start: int, workers: float) -> void:
	var touched := PackedInt32Array()
	touched.append(start)
	var buckets: Array[Array] = []
	for i in BUCKETS:
		buckets.append([])
	_dist[start] = 0
	buckets[0].append(start)
	var pending := 1
	var cost := 0
	while pending > 0:
		var bi := cost % BUCKETS
		var bucket: Array = buckets[bi]
		if bucket.is_empty():
			cost += 1
			continue
		var cur: int = bucket.pop_back()
		pending -= 1
		if _dist[cur] != cost:
			continue   # stale entry
		var x := cur % _w
		var y := cur / _w
		for k in 4:
			var nx := x + (1 if k == 0 else (-1 if k == 1 else 0))
			var ny := y + (1 if k == 2 else (-1 if k == 3 else 0))
			if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
				continue
			var n := ny * _w + nx
			var kind := _road[n]
			if kind == 0:
				continue
			var nd := cost + (COST_AVENUE if kind == 2 else COST_ROAD) + _penalty[n]
			if nd < _dist[n]:
				if _dist[n] >= (1 << 30):
					touched.append(n)
				_dist[n] = nd
				_parent[n] = cur
				buckets[nd % BUCKETS].append(n)
				pending += 1
	# Gravity model over the reachable workplaces.
	var scored: Array = []
	for d in _dests:
		var dc: int = d.cell
		if _dist[dc] >= (1 << 30):
			continue
		var minutes := _dist[dc] * MINUTES_PER_COST
		scored.append([float(d.jobs) / pow(1.0 + minutes / 6.0, 2.0), dc])
	var entry := {"cells": PackedInt32Array(), "flows": PackedFloat32Array(), "minutes": 0.0, "workers": workers, "routes": []}
	if scored.is_empty():
		_contrib[start] = entry
		_reset(touched)
		return
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	scored.resize(mini(scored.size(), DESTINATIONS_PER_ORIGIN))
	var total := 0.0
	for s: Array in scored:
		total += float(s[0])
	var flow_by_cell: Dictionary = {}
	var minutes_sum := 0.0
	for s: Array in scored:
		var share := workers * float(s[0]) / total
		var dc: int = s[1]
		minutes_sum += share * _dist[dc] * MINUTES_PER_COST
		var cur := dc
		var path := PackedVector2Array()
		while cur != -1:
			flow_by_cell[cur] = float(flow_by_cell.get(cur, 0.0)) + share * 2.0   # there and back
			if (entry.routes as Array).size() < 3:
				path.append(Vector2(_cell(cur)))
			cur = _parent[cur]
		if (entry.routes as Array).size() < 3 and path.size() >= 2:
			path.reverse()
			(entry.routes as Array).append(path)
	# (Packed arrays are values: fill local copies, then store them.)
	var cells := PackedInt32Array()
	var flows := PackedFloat32Array()
	for c: int in flow_by_cell:
		cells.append(c)
		flows.append(float(flow_by_cell[c]))
	entry.cells = cells
	entry.flows = flows
	entry.minutes = MINUTES_FIXED + minutes_sum / maxf(workers, 0.001)
	_contrib[start] = entry
	_reset(touched)


func _reset(touched: PackedInt32Array) -> void:
	for i in touched:
		_dist[i] = 1 << 30
		_parent[i] = -1


func _sum() -> void:
	var vol := PackedFloat32Array()
	vol.resize(_w * _h)
	var minutes := 0.0
	commuters = 0.0
	for c: int in _contrib:
		var e: Dictionary = _contrib[c]
		var cells: PackedInt32Array = e.cells
		var flows: PackedFloat32Array = e.flows
		for i in cells.size():
			vol[cells[i]] += flows[i]
		commuters += float(e.workers)
		minutes += float(e.minutes) * float(e.workers)
	volume.clear()
	ratio.clear()
	congested_cells = 0
	worst_ratio = 0.0
	var delay := 0.0
	for i in vol.size():
		if _road[i] == 0:
			_penalty[i] = 0
			continue
		var cap := CAPACITY_AVENUE if _road[i] == 2 else CAPACITY_ROAD
		var r := vol[i] / cap
		var cell := _cell(i)
		if vol[i] > 0.0:
			volume[cell] = vol[i]
			ratio[cell] = r
		if r > 1.0:
			congested_cells += 1
		worst_ratio = maxf(worst_ratio, r)
		# Jammed cells cost more time (and routing avoids them next time).
		_penalty[i] = mini(int(14.0 * maxf(r - 0.75, 0.0) * maxf(r - 0.75, 0.0) * 4.0), 40)
		delay += vol[i] * _penalty[i] * MINUTES_PER_COST
	avg_commute = (minutes + delay * 0.5) / maxf(commuters, 1.0) if commuters > 0.0 else 0.0
	updated.emit()


## Worst roads, for the dashboard: [{cell, ratio, volume}]
func worst(n: int) -> Array:
	var list: Array = []
	for c: Vector2i in ratio:
		list.append({"cell": c, "ratio": ratio[c], "volume": volume[c]})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.ratio) > float(b.ratio))
	list.resize(mini(n, list.size()))
	return list
