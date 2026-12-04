class_name NatureKit
extends RefCounted
## Trees, bushes, rocks and flowers from the Kenney Nature Kit (assets/nature, CC0).
## Each model is one mesh; we use the mesh directly in MultiMeshes (forest) or small
## MeshInstance3D groups (nature on owned land, removed when you build there).

const DIR := "res://assets/nature/%s.glb"
const LEAFY := ["tree_oak", "tree_default", "tree_detailed", "tree_fat", "tree_tall", "tree_plateau"]
const FALL := ["tree_oak_fall", "tree_default_fall", "tree_detailed_fall"]
const PINES := ["tree_pineRoundB", "tree_pineTallA", "tree_pineDefaultA", "tree_cone", "tree_simple"]
## Low-poly picks for the far forest (50–130 triangles each).
const FAR_LEAFY := ["tree_fat", "tree_tall", "tree_default"]
const FAR_FALL := ["tree_default_fall"]
const FAR_PINES := ["tree_pineTallA", "tree_simple", "tree_cone"]
const SMALL_TREES := ["tree_small", "tree_simple", "tree_oak", "tree_default"]
const BUSHES := ["plant_bushLarge", "plant_bush", "plant_bushDetailed", "grass_large"]
const ROCKS := ["rock_largeA", "rock_tallB", "stone_largeC", "stump_round", "log"]
const FLOWERS := ["flower_redA", "flower_yellowB", "flower_purpleA", "mushroom_redGroup"]

static var _cache: Dictionary = {}   # name -> Mesh (standing on y = 0)


## The model's mesh, moved so its base sits on y = 0. Null if the file is missing.
static func mesh(name: String) -> Mesh:
	if _cache.has(name):
		return _cache[name]
	var m: Mesh = null
	var path := DIR % name
	if ResourceLoader.exists(path):
		var scene := (load(path) as PackedScene).instantiate()
		var mis := scene.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			var src := (mis[0] as MeshInstance3D).mesh
			var base := -src.get_aabb().position.y
			# Bake the base offset so instances can be placed straight on the ground.
			var out := ArrayMesh.new()
			for s in src.get_surface_count():
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.append_from(src, s, Transform3D(Basis(), Vector3(0, base, 0)))
				st.commit(out)
				out.surface_set_material(s, _tint(src.surface_get_material(s)))
			m = out
		scene.free()
	_cache[name] = m
	return m


## Model height in model units (for picking a scale that gives a height in metres).
static func height(name: String) -> float:
	var m := mesh(name)
	return m.get_aabb().size.y if m else 1.0


## Places one model under `parent` with its top at roughly `metres` high.
static func place(parent: Node3D, name: String, pos: Vector3, metres: float, yaw: float) -> MeshInstance3D:
	var m := mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var s := metres / maxf(height(name), 0.01)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos)
	parent.add_child(mi)
	return mi


## The kit's foliage is a cool teal; warm it up to match the city's greens.
const TINTS := {
	"leafsGreen": Color(0.36, 0.62, 0.27), "leafsDark": Color(0.2, 0.43, 0.25), "grass": Color(0.42, 0.66, 0.3),
	"leafsFall": Color(0.92, 0.55, 0.2), "woodBark": Color(0.45, 0.32, 0.22), "woodBarkDark": Color(0.35, 0.25, 0.18),
}
static var _tinted: Dictionary = {}


static func _tint(m: Material) -> Material:
	var sm := m as StandardMaterial3D
	if sm == null or not TINTS.has(sm.resource_name):
		return m
	if not _tinted.has(sm.resource_name):
		var t := sm.duplicate() as StandardMaterial3D
		t.albedo_color = TINTS[sm.resource_name]
		t.roughness = 0.9
		_tinted[sm.resource_name] = t
	return _tinted[sm.resource_name]
