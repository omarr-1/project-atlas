class_name BuildingVisuals
extends RefCounted
## Builds the 3D model for a BuildingDef: an imported model if `def.model` is set,
## otherwise a procedural style from the style libraries below.

## style key -> [library script, function name]
static var STYLES := {
	&"house": [StylesHomes, "house"],
	&"townhouse": [StylesHomes, "townhouse"],
	&"apartment": [StylesHomes, "apartment"],
	&"tower": [StylesHomes, "tower"],
	&"shop": [StylesBusiness, "shop"],
	&"market": [StylesBusiness, "market"],
	&"office": [StylesBusiness, "office"],
	&"farm": [StylesBusiness, "farm"],
	&"workshop": [StylesBusiness, "workshop"],
	&"factory": [StylesBusiness, "factory"],
	&"warehouse": [StylesBusiness, "warehouse"],
	&"power_coal": [StylesBusiness, "power_coal"],
	&"wind": [StylesBusiness, "wind"],
	&"solar": [StylesBusiness, "solar"],
	&"water_pump": [StylesBusiness, "water_pump"],
	&"water_tower": [StylesBusiness, "water_tower"],
	&"town_hall": [StylesCivic, "town_hall"],
	&"clinic": [StylesCivic, "clinic"],
	&"school": [StylesCivic, "school"],
	&"fire_station": [StylesCivic, "fire_station"],
	&"police": [StylesCivic, "police"],
	&"park_small": [StylesCivic, "park_small"],
	&"plaza": [StylesCivic, "plaza"],
	&"park_large": [StylesCivic, "park_large"],
	&"university": [StylesCivic, "university"],
	&"hospital": [StylesCivic, "hospital"],
	&"landfill": [StylesBusiness, "landfill"],
	&"recycling": [StylesBusiness, "recycling"],
	&"pyramid": [StylesWonders, "pyramid"],
	&"gardens": [StylesWonders, "gardens"],
	&"colossus": [StylesWonders, "colossus"],
	&"library": [StylesWonders, "library"],
	&"bazaar": [StylesWonders, "bazaar"],
	&"colosseum": [StylesWonders, "colosseum"],
	&"statue": [StylesWonders, "statue"],
	&"iron_tower": [StylesWonders, "iron_tower"],
	&"space_center": [StylesWonders, "space_center"],
	&"defense": [StylesWonders, "defense"],
}


static func has_style(key: StringName) -> bool:
	return key == &"road" or STYLES.has(key)


## Model in local space: footprint centred on the origin, unrotated (w along X, d along Z).
static func build(def: BuildingDef, seed_value: int = 0, road_mask: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var w := def.footprint.x * CityGrid.CELL
	var d := def.footprint.y * CityGrid.CELL
	if def.model or not def.models.is_empty():
		var scene: PackedScene = def.model if def.model else def.models[absi(seed_value) % def.models.size()]
		_imported(root, def, scene, w, d)
		return root
	if def.visual == &"road":
		if road_mask & 16 == 0 and StylesCivic.has_road_kit():
			# Kenney road tile + street lamp (not merged: the tile is a textured mesh).
			StylesCivic.road(root, w, road_mask & 15, false)
			return root
		var key := "road|%.1f|%d" % [w, road_mask]
		if VisualKit._merged_cache.has(key):
			VisualKit.merge_static(root, key)
		else:
			StylesCivic.road(root, w, road_mask & 15, road_mask & 16 != 0)
			VisualKit.merge_static(root, key)
		for mi in root.get_children():
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return root
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var entry: Array = STYLES.get(def.visual, STYLES[&"house"])
	(entry[0] as Script).call(entry[1], root, def, w, d, rng)
	VisualKit.merge_static(root)
	return root


## Lot + an imported model scaled to fit the footprint (front of Kenney models faces +Z).
static func _imported(root: Node3D, def: BuildingDef, scene: PackedScene, w: float, d: float) -> void:
	var lot_color := {
		BuildingDef.Category.RESIDENTIAL: Color(0.42, 0.62, 0.32),
		BuildingDef.Category.COMMERCIAL: Color(0.74, 0.73, 0.71),
		BuildingDef.Category.INDUSTRIAL: Color(0.55, 0.55, 0.56),
		BuildingDef.Category.TECH: Color(0.62, 0.66, 0.68),
	}.get(def.category, Color(0.7, 0.7, 0.7)) as Color
	if def.category == BuildingDef.Category.RESIDENTIAL and def.footprint.x * def.footprint.y > 2:
		lot_color = Color(0.74, 0.73, 0.71)
	StylesHomes.lot(root, w, d, lot_color)
	var holder := Node3D.new()
	holder.name = "Imported"
	root.add_child(holder)
	var m := scene.instantiate() as Node3D
	holder.add_child(m)
	var box := local_aabb(holder)
	if box.size.x <= 0.0 or box.size.z <= 0.0:
		return
	var s := minf(w * def.model_fill / box.size.x, d * def.model_fill / box.size.z)
	holder.scale = Vector3(s, s * def.model_height, s)
	var c := box.get_center()
	holder.position = Vector3(-c.x * s, 0.11 - box.position.y * s * def.model_height, -c.z * s)
	add_night_windows(holder)


static var _night_mats: Dictionary = {}   # Texture2D -> ShaderMaterial
static var _night_shader: Shader


## Swaps imported models' material for one whose glass glows at night (shaders/night_windows.gdshader).
static func add_night_windows(node: Node) -> void:
	if _night_shader == null:
		_night_shader = load("res://shaders/night_windows.gdshader")
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m == null or m.albedo_texture == null:
			continue
		var sm: ShaderMaterial = _night_mats.get(m.albedo_texture)
		if sm == null:
			sm = ShaderMaterial.new()
			sm.shader = _night_shader
			sm.set_shader_parameter("albedo_tex", m.albedo_texture)
			_night_mats[m.albedo_texture] = sm
		for si in mi.mesh.get_surface_count():
			var sm_i := mi.get_active_material(si) as BaseMaterial3D
			if sm_i and sm_i.albedo_texture == m.albedo_texture:
				mi.set_surface_override_material(si, sm)


## Bounding box of all meshes under `node` in its local space.
static func local_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != node and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box := xf * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
