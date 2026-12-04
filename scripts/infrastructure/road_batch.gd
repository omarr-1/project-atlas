class_name RoadBatch
extends Node3D
## Draws every road tile and street lamp of the city with a handful of MultiMeshes
## (one per tile model, plus lamp poles and lamp heads) instead of one object per road cell.
## Road models only hold small RoadProxy markers; the proxies register here when they enter
## the scene and leave when the road is demolished or rebuilt.

const GROUP := &"road_batch"

var _proxies: Dictionary = {}   # mesh key -> {RoadProxy: true}
var _layers: Dictionary = {}    # mesh key -> MultiMeshInstance3D
var _dirty: Dictionary = {}     # mesh key -> true
var _queued := false
static var _meshes: Dictionary = {}   # mesh key -> Mesh


## The batch for the scene `node` is in (created under the City on first use).
static func of(node: Node) -> RoadBatch:
	var b := node.get_tree().get_first_node_in_group(GROUP) as RoadBatch
	if b:
		return b
	var host: Node = node
	while host.get_parent() and not (host is City):
		host = host.get_parent()
	b = RoadBatch.new()
	b.name = "RoadBatch"
	b.add_to_group(GROUP)
	host.add_child(b)
	return b


static func register_mesh(key: String, mesh: Mesh) -> void:
	_meshes[key] = mesh


static func has_mesh(key: String) -> bool:
	return _meshes.has(key)


func add(p: RoadProxy) -> void:
	if not _proxies.has(p.key):
		_proxies[p.key] = {}
	(_proxies[p.key] as Dictionary)[p] = true
	_mark(p.key)


func remove(p: RoadProxy) -> void:
	if _proxies.has(p.key):
		(_proxies[p.key] as Dictionary).erase(p)
		_mark(p.key)


func _mark(key: String) -> void:
	_dirty[key] = true
	if not _queued:
		_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_queued = false
	for key: String in _dirty:
		var mesh: Mesh = _meshes.get(key)
		if mesh == null:
			continue
		var mmi: MultiMeshInstance3D = _layers.get(key)
		if mmi == null:
			mmi = MultiMeshInstance3D.new()
			mmi.name = "Roads_" + key
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mmi.multimesh = mm
			add_child(mmi)
			_layers[key] = mmi
		var list: Array = (_proxies.get(key, {}) as Dictionary).keys()
		var mm := mmi.multimesh
		mm.instance_count = list.size()
		for i in list.size():
			var p := list[i] as RoadProxy
			mm.set_instance_transform(i, global_transform.affine_inverse() * p.world_xform())
	_dirty.clear()


## Number of road pieces drawn (for tests).
func count(key: String) -> int:
	return (_proxies.get(key, {}) as Dictionary).size()
