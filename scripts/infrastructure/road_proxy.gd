class_name RoadProxy
extends Node3D
## Marker for one batched road piece (see RoadBatch). Its transform places the piece.

var key := ""
var _batch: RoadBatch


func _init(p_key: String = "") -> void:
	key = p_key


func _enter_tree() -> void:
	_register.call_deferred()


func _register() -> void:
	if not is_inside_tree() or _batch:
		return
	_batch = RoadBatch.of(self)
	_batch.add(self)


## Placement in world space. Ignores the model's scale, so the little "pop in" animation of a
## freshly built road doesn't get baked into the batch.
func world_xform() -> Transform3D:
	var model := get_parent() as Node3D
	if model == null or model.get_parent() == null or not (model.get_parent() is Node3D):
		return global_transform
	var holder := model.get_parent() as Node3D
	return holder.global_transform * Transform3D(Basis.from_euler(model.rotation), model.position) * transform


func _exit_tree() -> void:
	if _batch:
		_batch.remove(self)
		_batch = null
