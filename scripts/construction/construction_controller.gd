class_name ConstructionController
extends Node3D
## Player tools on the map:
##   SELECT   click a building to inspect it
##   BUILD    ghost preview follows the mouse, R rotates, left-click builds (repeatable), right-click/Esc stops
##   ROAD     drag to build a straight or L-shaped road
##   ZONE     drag a rectangle to paint a zone (or clear zones)
##   DEMOLISH click (or drag across) buildings to remove them

signal tool_changed(tool: Tool, def: BuildingDef)
## A walking citizen was clicked (id from Pedestrians, -1 = none).
signal person_selected(id: int)
signal selection_changed(building: Building)
## Text shown next to the mouse (empty = hide). ok = valid action.
signal hover_info(text: String, ok: bool)
signal feedback(text: String, ok: bool)

enum Tool { SELECT, BUILD, ROAD, ZONE, DEMOLISH, MOVE, AVENUE }

## Price of turning one road tile into an avenue.
const AVENUE_COST := 60

var enabled := true
var tool: Tool = Tool.SELECT
var def: BuildingDef
var zone_type: ZoningManager.Zone = ZoningManager.Zone.RESIDENTIAL
var rot := 0
var selected: Building
var hovered: Building
## Building being relocated with the MOVE tool.
var moving: Building

var city: City
var _ghost: Node3D
var _ghost_def: BuildingDef
var _ghost_ok_mat: StandardMaterial3D
var _ghost_bad_mat: StandardMaterial3D
var _foot: MeshInstance3D
var _drag_start := Vector2i(-1, -1)
var _dragging := false
var _hover_cell := Vector2i(-1, -1)
var _preview_tiles: Array[MeshInstance3D] = []
var _tile_mesh: BoxMesh


func setup(p_city: City) -> void:
	city = p_city
	city.camera_rig.right_clicked.connect(_on_right_click)
	_ghost_ok_mat = _overlay_mat(Color(0.3, 1.0, 0.5, 0.35))
	_ghost_bad_mat = _overlay_mat(Color(1.0, 0.25, 0.2, 0.45))
	_foot = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_foot.mesh = plane
	_foot.visible = false
	_foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_foot)
	_tile_mesh = BoxMesh.new()
	_tile_mesh.size = Vector3(CityGrid.CELL - 0.3, 0.12, CityGrid.CELL - 0.3)


static func _overlay_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = false
	return m


# ---------------------------------------------------------------- tool switching
func select_tool(t: Tool, p_def: BuildingDef = null) -> void:
	if not enabled:
		return
	if moving and is_instance_valid(moving) and t != Tool.MOVE:
		moving.set_highlight(Building.Highlight.NONE)
		moving = null
	tool = t
	def = p_def
	_dragging = false
	_clear_preview()
	_set_ghost(def if t == Tool.BUILD or t == Tool.MOVE else null)
	city.terrain.show_grid(t != Tool.SELECT or Game.show_grid_always)
	_set_hovered(null)
	if t != Tool.SELECT:
		select_building(null)
	tool_changed.emit(tool, def)
	hover_info.emit("", true)


func start_build(p_def: BuildingDef) -> void:
	if p_def.is_road():
		select_tool(Tool.ROAD, p_def)
	else:
		select_tool(Tool.BUILD, p_def)


func start_zoning(z: ZoningManager.Zone) -> void:
	zone_type = z
	select_tool(Tool.ZONE)


## Pick up an existing building and place it somewhere else (R rotates, click drops it).
func start_move(b: Building) -> void:
	if b == null or not is_instance_valid(b):
		return
	if b.def.is_road():
		feedback.emit("Roads can't be moved: demolish and redraw them", false)
		Sound.play("error")
		return
	var target := b
	rot = b.rot
	select_tool(Tool.MOVE, b.def)
	moving = target
	moving.set_highlight(Building.Highlight.SELECTED)
	feedback.emit("Moving %s: click a new spot · R rotates · right-click cancels" % b.def.display_name, true)


## Turns a building by 90° where it stands (free).
func rotate_in_place(b: Building) -> String:
	if b == null or b.def.is_road():
		return "Roads can't be rotated"
	var new_rot := (b.rot + 1) % 4
	var center := b.origin + (b.area() - Vector2i.ONE) / 2
	var origin := CityGrid.origin_for_center(center, b.def.size_rotated(new_rot))
	var why := city.buildings.move(b, origin, new_rot)
	if why != "":
		# Non-square buildings may not fit turned around their centre: try keeping the same corner.
		why = city.buildings.move(b, b.origin, new_rot)
	if why == "":
		Sound.play("tick")
		if b == selected:
			b.set_highlight(Building.Highlight.SELECTED)
			selection_changed.emit(b)
	return why


func _move_here(cell: Vector2i) -> void:
	if moving == null or not is_instance_valid(moving):
		select_tool(Tool.SELECT)
		return
	var area := moving.def.size_rotated(rot)
	var origin := CityGrid.origin_for_center(cell, area)
	var why := _move_problem(origin)
	if why != "":
		feedback.emit(why, false)
		Sound.play("error")
		return
	var price := BuildingManager.move_price(moving.def)
	if not city.economy.spend(price, "construction"):
		feedback.emit("Not enough money", false)
		return
	var b := moving
	city.buildings.move(b, origin, rot)
	Sound.play("build")
	moving = null
	select_tool(Tool.SELECT)
	select_building(b)


func _move_problem(origin: Vector2i) -> String:
	var why := city.buildings.check_move(moving, origin, rot)
	if why != "":
		return why
	if not city.economy.can_afford(BuildingManager.move_price(moving.def)):
		return "Not enough money"
	return ""


func cancel() -> void:
	if tool != Tool.SELECT:
		select_tool(Tool.SELECT)
	elif selected:
		select_building(null)


func select_building(b: Building) -> void:
	if city.pedestrians.selected_id >= 0:
		city.pedestrians.select(-1)
		person_selected.emit(-1)
	if selected and is_instance_valid(selected):
		selected.set_highlight(Building.Highlight.NONE)
	selected = b
	if b:
		b.set_highlight(Building.Highlight.SELECTED)
		Sound.play("click")
	selection_changed.emit(b)


# ---------------------------------------------------------------- ghost
func _set_ghost(p_def: BuildingDef) -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_def = p_def
	_foot.visible = false
	if p_def == null:
		return
	_ghost = BuildingVisuals.build(p_def, 1)
	add_child(_ghost)
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false


func _paint_ghost(ok: bool) -> void:
	var m := _ghost_ok_mat if ok else _ghost_bad_mat
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = m
	_foot.material_override = m


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event.is_action_pressed("cancel"):
		if tool != Tool.SELECT or selected:
			cancel()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("build_rotate"):
		if tool == Tool.BUILD or tool == Tool.MOVE:
			rot = (rot + 1) % 4
			Sound.play("tick")
			_update_hover(_hover_cell, true)
		elif tool == Tool.SELECT and selected and is_instance_valid(selected):
			var why := rotate_in_place(selected)
			if why != "":
				feedback.emit(why, false)
				Sound.play("error")
		return
	if event.is_action_pressed("build_move"):
		if tool == Tool.SELECT and selected and is_instance_valid(selected):
			start_move(selected)
		return
	if event.is_action_pressed("tool_demolish"):
		select_tool(Tool.SELECT if tool == Tool.DEMOLISH else Tool.DEMOLISH)
		return
	if event.is_action_pressed("tool_road"):
		start_build(Catalog.get_building(&"road"))
		return
	if event is InputEventMouseMotion:
		var cell := _mouse_cell((event as InputEventMouseMotion).position)
		_update_hover(cell)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var cell := _mouse_cell(mb.position)
		if mb.pressed:
			_on_press(cell, mb.position)
		else:
			_on_release(cell)
		get_viewport().set_input_as_handled()


func _on_right_click() -> void:
	if enabled:
		cancel()


func _mouse_cell(screen: Vector2) -> Vector2i:
	var p: Variant = city.camera_rig.ground_point(screen)
	if p == null:
		return Vector2i(-1, -1)
	return city.buildings.grid.world_to_cell(p)


## Building under the mouse: physics pick (tall buildings) falling back to the grid cell.
func _pick_building(screen: Vector2, cell: Vector2i) -> Building:
	var cam := city.camera_rig.camera
	var from := cam.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen) * 2000.0, 1 << (Building.PICK_LAYER - 1))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider and hit.collider.has_meta("building"):
		var b: Variant = hit.collider.get_meta("building")
		if is_instance_valid(b):
			return b
	return city.buildings.building_at(cell)


func _update_hover(cell: Vector2i, force: bool = false) -> void:
	if cell == _hover_cell and not force:
		return
	_hover_cell = cell
	match tool:
		Tool.SELECT:
			_set_hovered(_pick_building(get_viewport().get_mouse_position(), cell))
			hover_info.emit("", true)
		Tool.DEMOLISH:
			var b := _pick_building(get_viewport().get_mouse_position(), cell)
			_set_hovered(b, Building.Highlight.DANGER)
			if b and _dragging:
				_demolish(b)
			hover_info.emit(("Demolish %s" % b.def.display_name) if b else "Demolish: click a building", b != null)
		Tool.BUILD, Tool.MOVE:
			_update_ghost(cell)
		Tool.ROAD, Tool.ZONE, Tool.AVENUE:
			if _dragging:
				_update_drag_preview(cell)
			else:
				_update_single_preview(cell)


func _set_hovered(b: Building, h: Building.Highlight = Building.Highlight.HOVER) -> void:
	if hovered == b:
		return
	if hovered and is_instance_valid(hovered) and hovered != selected:
		hovered.set_highlight(Building.Highlight.NONE)
	hovered = b
	if b and b != selected:
		b.set_highlight(h)


func _update_ghost(cell: Vector2i) -> void:
	if _ghost == null:
		return
	var grid := city.buildings.grid
	if not grid.in_map(cell):
		_ghost.visible = false
		_foot.visible = false
		hover_info.emit("", true)
		return
	var area := def.size_rotated(rot)
	var origin := CityGrid.origin_for_center(cell, area)
	var why := _move_problem(origin) if tool == Tool.MOVE else placement_problem(def, origin, rot)
	var center := grid.area_center(origin, area)
	_ghost.visible = true
	_ghost.position = center + Vector3(0, 0.05, 0)
	_ghost.rotation.y = -rot * PI * 0.5
	_foot.visible = true
	_foot.position = center + Vector3(0, 0.08, 0)
	_foot.scale = Vector3(area.x * CityGrid.CELL, 1, area.y * CityGrid.CELL)
	_paint_ghost(why == "")
	var price := BuildingManager.move_price(def) if tool == Tool.MOVE else city.build_price(def)
	var text := "%s %s  ·  %s" % ["Move" if tool == Tool.MOVE else "", def.display_name, City.fmt_money(price)]
	text = text.strip_edges()
	if def.material_cost > 0 and tool == Tool.BUILD:
		text += "  (incl. %d t materials)" % roundi(def.material_cost * city.mods.mult("material_use"))
	if why != "":
		text += "\n" + why
	elif def.needs_road and not _touches_road(origin, area):
		text += "\nTip: needs a road next to it to work"
	text += "\nR rotate · right-click cancel"
	hover_info.emit(text, why == "")


## Everything that blocks building here, including money and unlocks ("" = OK).
func placement_problem(p_def: BuildingDef, origin: Vector2i, p_rot: int) -> String:
	if not city.is_available(p_def):
		return "Locked — " + city.lock_reason(p_def)
	var why := city.culture.wonder_problem(p_def)
	if why != "":
		return why
	why = city.count_problem(p_def)
	if why != "":
		return why
	why = city.buildings.check_placement(p_def, origin, p_rot)
	if why != "":
		return why
	if not city.economy.can_afford(city.build_price(p_def)):
		return "Not enough money"
	if TownHallRules.build_time(p_def) > 0.0 and p_def.build_days <= 0 and city.builders.free_count() <= 0:
		return "All builders are busy. Wait, speed one up with maths, or build a Builder's Hut."
	return ""


func _touches_road(origin: Vector2i, area: Vector2i) -> bool:
	for x in range(-1, area.x + 1):
		for y in range(-1, area.y + 1):
			if (x == -1 or y == -1 or x == area.x or y == area.y) and city.buildings.is_road_at(origin + Vector2i(x, y)):
				return true
	return false


func _on_press(cell: Vector2i, screen: Vector2) -> void:
	match tool:
		Tool.SELECT:
			var pid := city.pedestrians.pick(screen)
			if pid >= 0:
				select_building(null)
				city.pedestrians.select(pid)
				Sound.play("click")
				person_selected.emit(pid)
			else:
				select_building(_pick_building(screen, cell))
		Tool.BUILD:
			_build_here(cell)
		Tool.MOVE:
			_move_here(cell)
		Tool.DEMOLISH:
			_dragging = true
			var b := _pick_building(screen, cell)
			if b:
				_demolish(b)
		Tool.ROAD, Tool.ZONE, Tool.AVENUE:
			if city.buildings.grid.in_map(cell):
				_drag_start = cell
				_dragging = true
				_update_drag_preview(cell)


func _on_release(cell: Vector2i) -> void:
	if not _dragging:
		return
	_dragging = false
	if tool == Tool.ROAD:
		_finish_road(cell)
	elif tool == Tool.AVENUE:
		_finish_avenue(cell)
	elif tool == Tool.ZONE:
		_finish_zone(cell)
	_clear_preview()
	_update_hover(cell, true)


func _build_here(cell: Vector2i) -> void:
	var area := def.size_rotated(rot)
	var origin := CityGrid.origin_for_center(cell, area)
	var why := placement_problem(def, origin, rot)
	if why != "":
		feedback.emit(why, false)
		Sound.play("error")
		return
	var pay := city.pay_for(def)
	if pay != "":
		feedback.emit(pay, false)
		Sound.play("error")
		return
	var b := city.buildings.place(def, origin, rot)
	if b:
		# Wonders have their own long construction; everything else needs a builder for a while.
		if def.build_days <= 0:
			city.builders.start_build(b)
		Sound.play("build")
		_update_hover(cell, true)


func _demolish(b: Building) -> void:
	if b == selected:
		select_building(null)
	var why := city.buildings.demolish(b.uid)
	if why != "":
		feedback.emit(why, false)
		Sound.play("error")
	else:
		hovered = null
		Sound.play("demolish")


# ---------------------------------------------------------------- roads & zones
## Cells of an L-shaped path: along X first, then along Y.
static func road_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step_x := 1 if b.x >= a.x else -1
	for x in range(a.x, b.x + step_x, step_x):
		out.append(Vector2i(x, a.y))
	var step_y := 1 if b.y >= a.y else -1
	for y in range(a.y + step_y, b.y + step_y, step_y):
		out.append(Vector2i(b.x, y))
	return out


static func rect_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var hi := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	return CityGrid.area_cells(lo, hi - lo + Vector2i.ONE)


func _drag_cells(cell: Vector2i) -> Array[Vector2i]:
	if tool == Tool.ROAD or tool == Tool.AVENUE:
		return road_path(_drag_start, cell)
	return rect_cells(_drag_start, cell)


func _update_single_preview(cell: Vector2i) -> void:
	_clear_preview()
	if not city.buildings.grid.in_map(cell):
		hover_info.emit("", true)
		return
	if tool == Tool.AVENUE:
		var p := _avenue_price(cell)
		_show_tiles([cell], [p >= 0])
		hover_info.emit("Avenue · carries 2.5× more traffic · %s  —  drag along a road" % City.fmt_money(maxi(p, 0)) if p != 0 else "Already an avenue", p > 0)
		return
	if tool == Tool.ROAD:
		var ok := _road_cell_ok(cell)
		_show_tiles([cell], [ok])
		hover_info.emit("Road · %s per tile  —  drag to draw" % City.fmt_money(city.build_price(def)), ok)
	else:
		var ok := city.zoning.can_zone(cell)
		_show_tiles([cell], [ok])
		hover_info.emit("%s  —  drag to paint" % _zone_name(), ok)


func _update_drag_preview(cell: Vector2i) -> void:
	var cells := _drag_cells(cell)
	if tool == Tool.AVENUE:
		var a_oks: Array[bool] = []
		var total := 0
		var tiles := 0
		for c in cells:
			var p := _avenue_price(c)
			a_oks.append(p >= 0)
			if p > 0:
				total += p
				tiles += 1
		_show_tiles(cells, a_oks)
		hover_info.emit("%d avenue tiles · %s" % [tiles, City.fmt_money(total)], tiles > 0)
		return
	var oks: Array[bool] = []
	var n := 0
	for c in cells:
		var ok := _road_cell_ok(c) if tool == Tool.ROAD else city.zoning.can_zone(c)
		oks.append(ok)
		if ok and not (tool == Tool.ROAD and city.buildings.is_road_at(c)):
			n += 1
	_show_tiles(cells, oks)
	if tool == Tool.ROAD:
		hover_info.emit("%d road tiles · %s" % [n, City.fmt_money(n * city.build_price(def))], n > 0)
	else:
		var cost := 0 if zone_type == ZoningManager.Zone.NONE else n * ZoningManager.COST_PER_CELL
		hover_info.emit("%s · %d cells · %s" % [_zone_name(), n, City.fmt_money(cost)], n > 0)


func _road_cell_ok(c: Vector2i) -> bool:
	return city.buildings.is_road_at(c) or city.buildings.check_placement(def, c, 0) == ""


func _zone_name() -> String:
	if zone_type == ZoningManager.Zone.NONE:
		return "Remove zoning"
	return ZoningManager.ZONES[zone_type].name


func _finish_road(cell: Vector2i) -> void:
	var built := 0
	var price := city.build_price(def)
	for c in road_path(_drag_start, cell):
		if city.buildings.is_road_at(c) or city.buildings.check_placement(def, c, 0) != "":
			continue
		if city.pay_for(def) != "":
			feedback.emit("Ran out of money after %d tiles" % built, false)
			break
		if city.buildings.place(def, c, 0):
			built += 1
	if built > 0:
		Sound.play("road")
		feedback.emit("Built %d road tiles (%s)" % [built, City.fmt_money(built * price)], true)


## Cost to make `c` an avenue: -1 = impossible, 0 = already one.
func _avenue_price(c: Vector2i) -> int:
	var b := city.buildings.building_at(c)
	if b and b.def.is_road():
		return 0 if b.level >= 2 else AVENUE_COST
	var road := Catalog.get_building(&"road")
	if city.buildings.check_placement(road, c, 0) == "":
		return int(city.build_price(road)) + AVENUE_COST
	return -1


func start_avenue() -> void:
	select_tool(Tool.AVENUE, Catalog.get_building(&"road"))


func _finish_avenue(cell: Vector2i) -> void:
	var done := 0
	var spent := 0
	var road := Catalog.get_building(&"road")
	for c in road_path(_drag_start, cell):
		var p := _avenue_price(c)
		if p <= 0:
			continue
		if not city.economy.can_afford(p):
			feedback.emit("Ran out of money after %d tiles" % done, false)
			break
		var b := city.buildings.building_at(c)
		if b == null:
			if city.pay_for(road) != "":
				break
			b = city.buildings.place(road, c, 0)
			if b == null:
				continue
		city.economy.spend(AVENUE_COST, "construction")
		city.buildings.upgrade_road(b)
		done += 1
		spent += p
	if done > 0:
		Sound.play("road")
		feedback.emit("Built %d avenue tiles (%s)" % [done, City.fmt_money(spent)], true)


func _finish_zone(cell: Vector2i) -> void:
	var cells := rect_cells(_drag_start, cell)
	var valid: Array[Vector2i] = []
	for c in cells:
		if city.zoning.can_zone(c):
			valid.append(c)
	var cost := 0 if zone_type == ZoningManager.Zone.NONE else valid.size() * ZoningManager.COST_PER_CELL
	if not city.economy.spend(cost, "construction"):
		feedback.emit("Not enough money", false)
		Sound.play("error")
		return
	var n := city.zoning.paint(valid, zone_type)
	if n > 0:
		Sound.play("zone")


func _show_tiles(cells: Array[Vector2i], oks: Array[bool]) -> void:
	while _preview_tiles.size() < cells.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _tile_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_preview_tiles.append(mi)
	for i in _preview_tiles.size():
		var mi := _preview_tiles[i]
		if i < cells.size():
			mi.visible = true
			mi.position = city.buildings.grid.cell_to_world(cells[i]) + Vector3(0, 0.12, 0)
			var col := _ghost_ok_mat if oks[i] else _ghost_bad_mat
			if tool == Tool.ZONE and oks[i] and zone_type != ZoningManager.Zone.NONE:
				col = _zone_mat(zone_type)
			mi.material_override = col
		else:
			mi.visible = false


var _zone_mats: Dictionary = {}


func _zone_mat(z: ZoningManager.Zone) -> StandardMaterial3D:
	if not _zone_mats.has(z):
		var c: Color = ZoningManager.ZONES[z].color
		_zone_mats[z] = _overlay_mat(Color(c.r, c.g, c.b, 0.5))
	return _zone_mats[z]


func _clear_preview() -> void:
	for mi in _preview_tiles:
		mi.visible = false


# ---------------------------------------------------------------- upgrades
## Upgrades a building (to its `upgrade_to` type, or +1 level). Returns "" or the reason.
func upgrade(b: Building) -> String:
	var info := upgrade_info(b)
	if info.has("error"):
		return info.error
	if city.builders.free_count() <= 0:
		return "All builders are busy"
	if not city.economy.spend(float(info.cost), "construction"):
		return "Not enough money"
	city.builders.start_upgrade(b)
	selection_changed.emit(b)
	Sound.play("build")
	return ""


## {cost, to?} or {error}.
func upgrade_info(b: Building) -> Dictionary:
	if b == null or b.def.is_road():
		return {"error": "Can't be upgraded"}
	if b.job_kind != "" or b.under_construction():
		return {"error": "A builder is already working here"}
	var th := city.town_hall_level()
	var top := TownHallRules.max_level(b.def, th)
	if b.level >= top:
		if b.def.category == BuildingDef.Category.WONDERS:
			return {"error": "Wonders are already perfect"}
		if b.def.id == &"town_hall" or b.level >= TownHallRules.MAX_LEVEL:
			return {"error": "Fully upgraded"}
		return {"error": "Level %d needs Town Hall %d" % [b.level + 1, th + 1]}
	return {"cost": TownHallRules.upgrade_cost(b.def, b.level), "level": b.level + 1,
		"time": TownHallRules.upgrade_time(b.def, b.level)}
