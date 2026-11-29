class_name StylesHomes
extends RefCounted
## Procedural models: residential buildings. Front door faces +Z.
## Every function gets the footprint size in metres (w along X, d along Z).

const K := preload("res://scripts/buildings/visual_kit.gd")


static func lot(root: Node3D, w: float, d: float, c: Color) -> void:
	K.box(root, Vector3(w - 0.2, 0.12, d - 0.2), Vector3.ZERO, K.mat(c, 0.95))


static func house(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	lot(root, w, d, Color(0.42, 0.62, 0.32))
	var walls := [Color(0.95, 0.92, 0.85), Color(0.86, 0.9, 0.93), Color(0.93, 0.85, 0.72), Color(0.8, 0.82, 0.78)]
	var roofs := [Color(0.55, 0.28, 0.22), Color(0.3, 0.32, 0.36), Color(0.42, 0.36, 0.33)]
	var wall: Color = walls[rng.randi() % walls.size()]
	var bw := w * 0.62
	var bd := d * 0.55
	var z := -d * 0.08
	K.box(root, Vector3(bw, 2.8, bd), Vector3(0, 0.1, z), K.facade(wall, {"floor_height": 2.8, "window_spacing": 1.6, "window_width": 0.45, "window_height": 0.42}))
	K.gable(root, Vector3(bw + 0.3, 1.4, bd + 0.35), Vector3(0, 2.9, z), K.mat(roofs[rng.randi() % roofs.size()], 0.8))
	K.box(root, Vector3(0.75, 1.9, 0.08), Vector3(rng.randf_range(-0.4, 0.4), 0.1, z + bd * 0.5), K.mat(Color(0.35, 0.25, 0.2)))
	# path, hedge and a tree in the garden
	K.box(root, Vector3(0.8, 0.14, d * 0.42), Vector3(0, 0.0, d * 0.28), K.mat(Color(0.75, 0.73, 0.7)))
	if rng.randf() < 0.7:
		K.tree(root, Vector3(-w * 0.32, 0.1, d * 0.3), rng.randf_range(0.5, 0.7), 0)
	K.box(root, Vector3(w - 0.4, 0.45, 0.25), Vector3(0, 0.1, -d * 0.42), K.mat(Color(0.25, 0.45, 0.22)))


static func townhouse(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	lot(root, w, d, Color(0.7, 0.7, 0.68))
	var palette := [Color(0.85, 0.55, 0.45), Color(0.95, 0.9, 0.8), Color(0.55, 0.62, 0.7), Color(0.78, 0.7, 0.55), Color(0.4, 0.42, 0.45)]
	var units := 3
	var uw := (w - 0.4) / units
	for i in units:
		var c: Color = palette[(i + rng.randi()) % palette.size()]
		var h := 6.0 + (0.6 if i % 2 == 0 else 0.0)
		var x := -w * 0.5 + 0.2 + uw * (i + 0.5)
		K.box(root, Vector3(uw - 0.06, h, d * 0.62), Vector3(x, 0.1, -d * 0.05),
			K.facade(c, {"floor_height": 3.0, "window_spacing": uw * 0.5, "window_width": 0.55, "window_height": 0.55, "roof": Color(0.3, 0.3, 0.32)}))
		K.box(root, Vector3(0.7, 2.0, 0.1), Vector3(x, 0.1, -d * 0.05 + d * 0.31), K.mat(Color(0.2, 0.22, 0.25)))
		K.box(root, Vector3(uw - 0.3, 0.6, 0.6), Vector3(x, 0.1, d * 0.38), K.mat(Color(0.35, 0.55, 0.3)))


static func apartment(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	lot(root, w, d, Color(0.72, 0.72, 0.7))
	var floors := maxi(def.floors, 3)
	var h := floors * 3.0
	var walls := [Color(0.93, 0.93, 0.9), Color(0.88, 0.8, 0.7), Color(0.78, 0.84, 0.88)]
	var wall: Color = walls[rng.randi() % walls.size()]
	var bw := w - 1.6
	var bd := d - 2.2
	K.box(root, Vector3(bw, h, bd), Vector3(0, 0.1, -0.3), K.facade(wall, {"window_spacing": 1.8, "window_width": 0.5, "window_height": 0.5, "roof": Color(0.35, 0.36, 0.38)}))
	# balconies on the front
	var bal := K.mat(Color(0.3, 0.32, 0.35), 0.6)
	for f in range(1, floors):
		for i in 3:
			K.box(root, Vector3(1.5, 0.12, 0.7), Vector3(-bw * 0.33 + i * bw * 0.33, 0.1 + f * 3.0, -0.3 + bd * 0.5 + 0.3), bal)
			K.box(root, Vector3(1.5, 0.5, 0.05), Vector3(-bw * 0.33 + i * bw * 0.33, 0.22 + f * 3.0, -0.3 + bd * 0.5 + 0.63), K.mat(Color(0.6, 0.75, 0.85, 0.55), 0.1))
	# roof details
	K.box(root, Vector3(1.6, 1.0, 1.4), Vector3(bw * 0.2, 0.1 + h, -0.6), K.mat(Color(0.55, 0.56, 0.58)))
	K.box(root, Vector3(0.9, 0.7, 0.9), Vector3(-bw * 0.25, 0.1 + h, 0.2), K.mat(Color(0.7, 0.7, 0.72)))
	K.tree(root, Vector3(w * 0.38, 0.1, d * 0.38), 0.55, 0)
	K.tree(root, Vector3(-w * 0.38, 0.1, d * 0.38), 0.6, 0)


static func tower(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	lot(root, w, d, Color(0.7, 0.7, 0.72))
	var floors := maxi(def.floors, 8)
	var h := floors * 3.0
	var wall := Color(0.82, 0.86, 0.9)
	var params := {"window_spacing": 1.5, "window_width": 0.66, "window_height": 0.62, "glass": Color(0.18, 0.28, 0.4), "roof": Color(0.3, 0.31, 0.33)}
	# podium + tower + setback crown
	K.box(root, Vector3(w - 0.8, 4.0, d - 0.8), Vector3(0, 0.1, 0), K.facade(Color(0.6, 0.62, 0.66), {"shop_front": 1.0, "floor_height": 4.0}))
	K.box(root, Vector3(w - 2.2, h - 4.0, d - 2.2), Vector3(0, 4.1, 0), K.facade(wall, params))
	K.box(root, Vector3(w - 3.4, 4.5, d - 3.4), Vector3(0, h + 0.1, 0), K.facade(wall, params))
	K.cyl(root, 0.06, 0.08, 4.0, Vector3(0.8, h + 4.6, 0.5), K.mat(Color(0.8, 0.8, 0.8), 0.4, 0.6))
