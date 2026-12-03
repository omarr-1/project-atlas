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
	if construction_left > 0:
		var full := BuildingVisuals.local_aabb(_model)
		var progress := 1.0 - float(construction_left) / maxf(def.build_days, 1)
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
		_status.font_size = 22
		_status.outline_size = 8
		_status.modulate = Color(1.0, 0.55, 0.48)
		_status.outline_modulate = Color(0.05, 0.14, 0.27, 0.9)
		add_child(_status)
	var top := BuildingVisuals.local_aabb(_model).end.y
	_status.position.y = top + 2.0
	_status.text = "⚠ " + STATE_TEXT[state]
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
		"construction_left": construction_left}
