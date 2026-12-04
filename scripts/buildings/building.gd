class_name Building
extends Node3D
## A building placed in the city. Holds its grid position and state; the look comes from BuildingVisuals.

enum State { OPERATING, NO_POWER, NO_WATER, NO_ROAD, NO_WORKERS, UNDERFUNDED, CONSTRUCTION }
enum Highlight { NONE, HOVER, SELECTED, DANGER }

const PICK_LAYER := 2
const STATE_TEXT := {
	State.OPERATING: "Operating",
	State.NO_POWER: "No electricity",
	State.NO_WATER: "No water",
	State.NO_ROAD: "No road access",
	State.NO_WORKERS: "Not enough workers",
	State.UNDERFUNDED: "Underfunded",
	State.CONSTRUCTION: "Under construction",
}

static var _overlays: Dictionary = {}

var uid: int = 0
var def: BuildingDef
var origin: Vector2i
var rot: int = 0
var level: int = 1
var state: State = State.OPERATING
var road_mask: int = 0

## Built by private developers on zoned land (no maintenance for the city).
var private: bool = false
## Days of construction left (wonders). 0 = finished.
var construction_left: int = 0
## Builder work in progress on this building: "" (none), "build" or "upgrade", and 0..1 done.
var job_kind := ""
var job_progress := 0.0
## Coins waiting to be collected (shops, factories, tech) and how many fit.
var stored := 0.0
var store_cap := 0.0

var _model: Node3D
var _status: Label3D
var _body: StaticBody3D
var _highlight: Highlight = Highlight.NONE


func setup(p_def: BuildingDef, p_origin: Vector2i, p_rot: int, p_uid: int, grid: CityGrid) -> void:
	def = p_def
	origin = p_origin
	rot = p_rot % 4
	uid = p_uid
	name = "%s_%d" % [def.id, uid]
	position = grid.area_center(origin, area())
	_rebuild_model()


## How much a building does compared to level 1 (homes, jobs, output, upkeep).
func power() -> float:
	return 1.0 + 0.5 * (level - 1)


## Not working yet: a wonder being built, or a builder still constructing it.
func under_construction() -> bool:
	return construction_left > 0 or job_kind == "build"


func area() -> Vector2i:
	return def.size_rotated(rot)


func cells() -> Array[Vector2i]:
	return CityGrid.area_cells(origin, area())


## Roads re-draw themselves when their neighbours change.
func set_road_mask(mask: int) -> void:
	if mask == road_mask and _model:
		return
	road_mask = mask
	_rebuild_model()


func _rebuild_model() -> void:
	if _model:
		_model.queue_free()
	if _body:
		_body.queue_free()
	_model = BuildingVisuals.build(def, uid * 7919, road_mask | (16 if def.is_road() and level >= 2 else 0))
	_model.rotation.y = -rot * PI * 0.5
	add_child(_model)
	_decorate_level()
	if construction_left > 0 or job_kind != "":
		var full := BuildingVisuals.local_aabb(_model)
		var progress := 1.0 - float(construction_left) / maxf(def.build_days, 1) if construction_left > 0 else job_progress
		if job_kind == "upgrade":
			# Upgrades keep the building standing, wrapped in scaffolding that grows with the work.
			var up := Node3D.new()
			StylesWonders.scaffold(up, def.footprint.x * CityGrid.CELL, def.footprint.y * CityGrid.CELL, maxf(full.size.y + 1.0, 4.0), clampf(0.25 + progress * 0.75, 0.0, 1.0))
			_model.add_child(up)
			up.scale = Vector3(1.0 / maxf(_model.scale.x, 0.01), 1.0 / maxf(_model.scale.y, 0.01), 1.0 / maxf(_model.scale.z, 0.01))
			progress = 1.0
		if progress >= 1.0:
			pass
		else:
			_model.scale = Vector3(1, clampf(progress, 0.04, 1.0), 1)
			var sc := Node3D.new()
			StylesWonders.scaffold(sc, def.footprint.x * CityGrid.CELL, def.footprint.y * CityGrid.CELL, maxf(full.size.y, 4.0), progress)
			_model.add_child(sc)
			sc.scale = Vector3(1, 1.0 / _model.scale.y, 1)
	# Invisible box used for mouse picking.
	var aabb := BuildingVisuals.local_aabb(_model)
	_body = StaticBody3D.new()
	_body.collision_layer = 1 << (PICK_LAYER - 1)
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var a := area()
	box.size = Vector3(a.x * CityGrid.CELL - 0.2, maxf(aabb.size.y, 0.4), a.y * CityGrid.CELL - 0.2)
	cs.shape = box
	cs.position.y = box.size.y * 0.5
	_body.add_child(cs)
	_body.set_meta("building", self)
	add_child(_body)
	set_highlight(_highlight)


## Builder work changed (started, progressed, finished): redraw the scaffold.
func refresh_job_visual() -> void:
	if is_inside_tree():
		_rebuild_model()


## Higher levels look grander: taller, then a flag, a gold border, a glowing beacon, gold stars.
func _decorate_level() -> void:
	if level < 2 or def.is_road() or def.category == BuildingDef.Category.WONDERS:
		return
	var box := BuildingVisuals.local_aabb(_model)
	if def.model or not def.models.is_empty():
		_model.scale.y *= minf(1.0 + 0.05 * (level - 1), 1.45)
	var top := box.end.y
	var w := def.footprint.x * CityGrid.CELL
	var d := def.footprint.y * CityGrid.CELL
	var deco := Node3D.new()
	deco.name = "LevelDeco"
	_model.add_child(deco)
	deco.scale = Vector3(1.0, 1.0 / maxf(_model.scale.y, 0.01), 1.0)
	var gold := VisualKit.mat(Color(1.0, 0.78, 0.2), 0.3, 0.7)
	var cat_col: Color = BuildingDef.CATEGORY_COLORS.get(def.category, Color(0.3, 0.6, 1.0))
	var top_s := top * _model.scale.y
	if level >= 3:
		# Flag on a pole at a roof corner (gold from level 7).
		var px := box.position.x + box.size.x * 0.85
		var pz := box.position.z + box.size.z * 0.15
		VisualKit.box(deco, Vector3(0.12, 2.6, 0.12), Vector3(px, top_s + 1.3, pz), VisualKit.mat(Color(0.85, 0.85, 0.88), 0.4, 0.6))
		VisualKit.box(deco, Vector3(1.3, 0.75, 0.06), Vector3(px + 0.7, top_s + 2.15, pz), gold if level >= 7 else VisualKit.mat(cat_col, 0.6))
	if level >= 5:
		# Gold border around the plot.
		for side in [[Vector3(w, 0.22, 0.25), Vector3(0, 0.11, d * 0.5 - 0.1)], [Vector3(w, 0.22, 0.25), Vector3(0, 0.11, -d * 0.5 + 0.1)],
				[Vector3(0.25, 0.22, d), Vector3(w * 0.5 - 0.1, 0.11, 0)], [Vector3(0.25, 0.22, d), Vector3(-w * 0.5 + 0.1, 0.11, 0)]]:
			VisualKit.box(deco, side[0], side[1], gold)
	if level >= 7:
		# Beacon on the roof that glows at night.
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.45
		sp.height = 0.9
		m.mesh = sp
		m.material_override = StylesCivic.lamp_material()
		m.position = Vector3(box.get_center().x, top_s + 0.6, box.get_center().z)
		deco.add_child(m)
	if level >= 9:
		# A ring of gold stars spinning over the roof.
		var ring := Node3D.new()
		ring.set_script(load("res://scripts/buildings/spin_y.gd"))
		ring.position = Vector3(box.get_center().x, top_s + 2.2, box.get_center().z)
		deco.add_child(ring)
		for i in 5:
			var a := TAU * i / 5.0
			VisualKit.box(ring, Vector3(0.45, 0.45, 0.12), Vector3(cos(a) * 1.4, 0, sin(a) * 1.4), gold, a)


## Confetti and a bounce when a builder finishes.
func celebrate(kind: String) -> void:
	if not is_inside_tree() or _model == null:
		return
	var top := BuildingVisuals.local_aabb(_model).end.y
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 60 if kind == "upgrade" else 30
	p.lifetime = 1.6
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 11.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.35
	var q := QuadMesh.new()
	q.size = Vector2(1, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = mat
	p.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.85, 0.2), Color(0.3, 0.8, 1), Color(1, 0.4, 0.5), Color(0.5, 0.9, 0.4)])
	g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	p.color_initial_ramp = g
	p.position = Vector3(0, top + 1.0, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
	var target := _model.scale
	_model.scale = target * Vector3(1.0, 0.82, 1.0)
	var tw := create_tween()
	tw.tween_property(_model, "scale", target, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Little "construction" animation when placed.
func play_build_animation() -> void:
	_model.scale = Vector3(1, 0.05, 1)
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Floating warning above buildings that are not working.
## Advances construction by one day; returns true when it just finished.
func advance_construction() -> bool:
	if construction_left <= 0:
		return false
	construction_left -= 1
	if construction_left == 0 or construction_left % 5 == 0:
		_rebuild_model()
	return construction_left == 0


func refresh_status_icon() -> void:
	var show_it := state != State.OPERATING and state != State.CONSTRUCTION and not def.is_road()
	if not show_it:
		if _status:
			_status.visible = false
		return
	if _status == null:
		_status = Label3D.new()
		_status.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_status.no_depth_test = true
		_status.fixed_size = true
		_status.pixel_size = 0.0009
		_status.font_size = 34
		_status.outline_size = 8
		_status.modulate = Color(1.0, 0.55, 0.48)
		_status.outline_modulate = Color(0.05, 0.14, 0.27, 0.9)
		add_child(_status)
	var top := BuildingVisuals.local_aabb(_model).end.y
	_status.position.y = top + 2.0
	# Just the warning sign over the map (the reason is in the info panel and the news):
	# long text floating over the city ran into the HUD and panels.
	_status.text = "⚠"
	_status.visible = true


func set_highlight(h: Highlight) -> void:
	_highlight = h
	var overlay: Material = _overlay(h)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = overlay


static func _overlay(h: Highlight) -> Material:
	if h == Highlight.NONE:
		return null
	if not _overlays.has(h):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = {Highlight.HOVER: Color(1, 1, 1, 0.12), Highlight.SELECTED: Color(0.3, 0.85, 1.0, 0.3),
			Highlight.DANGER: Color(1.0, 0.2, 0.15, 0.4)}[h]
		_overlays[h] = m
	return _overlays[h]


func serialize() -> Dictionary:
	return {"uid": uid, "id": String(def.id), "origin": [origin.x, origin.y], "rot": rot, "level": level, "private": private,
		"construction_left": construction_left, "stored": stored}
