class_name StylesWonders
extends RefCounted
## Procedural models for world wonders (and the defense command). Front faces +Z.

const K := preload("res://scripts/buildings/visual_kit.gd")

static func _plinth(root: Node3D, w: float, d: float, c: Color = Color(0.82, 0.78, 0.7)) -> void:
	K.box(root, Vector3(w - 0.3, 0.35, d - 0.3), Vector3.ZERO, K.mat(c, 0.9))


static func pyramid(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.85, 0.76, 0.55))
	var stone := K.mat(def.color, 0.95)
	var p := K.cyl(root, 0.0, (w - 1.2) * 0.7071, 8.5, Vector3(0, 0.35, 0), stone, 4)
	p.rotation.y = PI * 0.25
	var cap := K.cyl(root, 0.0, 0.75, 0.9, Vector3(0, 8.0, 0), K.mat(Color(1.0, 0.82, 0.35), 0.3, 0.8, 0.4), 4)
	cap.rotation.y = PI * 0.25
	for i in 2:
		K.box(root, Vector3(0.6, 1.6, 0.6), Vector3(-1.8 + i * 3.6, 0.35, d * 0.5 - 0.6), K.mat(Color(0.75, 0.65, 0.45)))


static func gardens(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.8, 0.74, 0.6))
	var stone := K.mat(Color(0.86, 0.78, 0.62), 0.9)
	var green := K.mat(Color(0.32, 0.6, 0.28), 0.9)
	for lvl in 4:
		var s := (w - 1.0) * (1.0 - lvl * 0.2)
		var y := 0.35 + lvl * 1.8
		K.box(root, Vector3(s, 1.6, s), Vector3(0, y, 0), stone)
		K.box(root, Vector3(s + 0.3, 0.25, s + 0.3), Vector3(0, y + 1.6, 0), green)
		for k in 4:
			var a := TAU * k / 4.0 + lvl * 0.4
			K.tree(root, Vector3(cos(a) * s * 0.38, y + 1.85, sin(a) * s * 0.38), 0.45, k % 2)
	K.cyl(root, 0.08, 0.08, 7.2, Vector3(w * 0.42, 0.35, d * 0.42), K.mat(Color(0.4, 0.65, 0.9, 0.7), 0.1), 6)


static func colossus(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.7, 0.68, 0.64))
	K.box(root, Vector3(w * 0.7, 2.0, d * 0.7), Vector3(0, 0.35, 0), K.mat(Color(0.75, 0.72, 0.66)))
	var bronze := K.mat(def.color, 0.35, 0.75)
	var base := 2.35
	K.box(root, Vector3(0.7, 4.2, 0.8), Vector3(-0.7, base, 0), bronze)
	K.box(root, Vector3(0.7, 4.2, 0.8), Vector3(0.7, base, 0), bronze)
	K.box(root, Vector3(2.4, 4.4, 1.3), Vector3(0, base + 4.1, 0), bronze)
	K.sphere(root, 0.7, Vector3(0, base + 9.2, 0), bronze)
	var arm := K.box(root, Vector3(0.5, 3.6, 0.5), Vector3(1.4, base + 7.6, 0), bronze)
	arm.rotation.z = -0.25
	K.box(root, Vector3(0.45, 2.6, 0.45), Vector3(-1.4, base + 5.8, 0), bronze)
	K.cyl(root, 0.35, 0.2, 0.6, Vector3(1.95, base + 11.1, 0), K.mat(Color(1.0, 0.7, 0.3), 0.4, 0.0, 3.0), 8)


static func library(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d)
	var marble := Color(0.95, 0.93, 0.87)
	for i in 3:
		K.box(root, Vector3(w - 1.0 - i * 0.4, 0.3, d - 1.0 - i * 0.4), Vector3(0, 0.35 + i * 0.3, 0), K.mat(marble.darkened(0.05 * i)))
	K.box(root, Vector3(w - 3.0, 5.0, d - 4.0), Vector3(0, 1.25, -0.8), K.facade(marble, {"floor_height": 5.0, "window_spacing": 2.0, "window_width": 0.35, "window_height": 0.6}))
	var col := K.mat(marble, 0.6)
	for i in 8:
		K.cyl(root, 0.28, 0.3, 4.6, Vector3(-w * 0.38 + i * w * 0.108, 1.25, d * 0.5 - 1.7), col, 10)
	K.box(root, Vector3(w - 2.4, 0.6, 1.6), Vector3(0, 5.85, d * 0.5 - 1.8), K.mat(marble))
	K.gable(root, Vector3(w - 2.4, 1.6, 1.6), Vector3(0, 6.45, d * 0.5 - 1.8), K.mat(marble))
	K.cyl(root, 2.6, 2.6, 1.6, Vector3(0, 6.25, -1.2), K.mat(marble), 20)
	K.sphere(root, 2.6, Vector3(0, 7.85, -1.2), K.mat(Color(0.75, 0.6, 0.35), 0.4, 0.6), 1.0)


static func bazaar(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.85, 0.75, 0.6))
	var wall := K.facade(Color(0.92, 0.82, 0.66), {"floor_height": 4.0, "window_spacing": 1.6, "window_width": 0.4, "window_height": 0.55, "shop_front": 1.0})
	K.box(root, Vector3(w - 1.2, 4.0, d - 1.2), Vector3(0, 0.35, 0), wall)
	var dome := K.mat(def.color, 0.5, 0.3)
	for x in 3:
		for z in 3:
			var p := Vector3(-w * 0.3 + x * w * 0.3, 4.35, -d * 0.3 + z * d * 0.3)
			K.sphere(root, 1.6 if (x == 1 and z == 1) else 1.1, p, dome, 0.9)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		K.cyl(root, 0.3, 0.4, 9.0, Vector3(c.x * (w * 0.5 - 0.8), 0.35, c.y * (d * 0.5 - 0.8)), K.mat(Color(0.95, 0.9, 0.8)), 8)
		K.cyl(root, 0.0, 0.45, 1.2, Vector3(c.x * (w * 0.5 - 0.8), 9.35, c.y * (d * 0.5 - 0.8)), dome, 8)


static func colosseum(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d)
	var stone := K.mat(def.color, 0.9)
	var dark := K.mat(Color(0.45, 0.4, 0.34), 0.9)
	K.cyl(root, (w - 1.0) * 0.32, (w - 1.0) * 0.32, 0.4, Vector3(0, 0.35, 0), K.mat(Color(0.8, 0.7, 0.5)), 24)
	var n := 28
	var rx := (w - 1.2) * 0.46
	var rz := (d - 1.2) * 0.4
	for tier in 3:
		for i in n:
			var a := TAU * i / n
			var p := Vector3(cos(a) * rx, 0.35 + tier * 2.4, sin(a) * rz)
			var seg := K.box(root, Vector3(0.75, 2.2 if tier < 2 else 1.6, 0.55), p, stone)
			seg.rotation.y = -a
			if tier < 2 and i % 2 == 0:
				var arch := K.box(root, Vector3(0.4, 1.3, 0.58), p, dark)
				arch.rotation.y = -a


static func statue(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.7, 0.7, 0.68))
	var stone := K.mat(Color(0.75, 0.72, 0.66))
	K.box(root, Vector3(w * 0.6, 3.5, d * 0.6), Vector3(0, 0.35, 0), stone)
	K.cyl(root, 1.0, 1.4, 1.0, Vector3(0, 3.85, 0), stone, 8)
	var copper := K.mat(def.color, 0.55, 0.3)
	K.cyl(root, 0.7, 1.15, 7.0, Vector3(0, 4.85, 0), copper, 10)
	K.sphere(root, 0.55, Vector3(0, 12.4, 0), copper)
	K.cyl(root, 0.0, 0.7, 0.7, Vector3(0, 12.8, 0), copper, 7)
	var arm := K.box(root, Vector3(0.35, 3.2, 0.35), Vector3(0.75, 10.4, 0), copper)
	arm.rotation.z = -0.15
	K.cyl(root, 0.3, 0.15, 0.5, Vector3(1.0, 13.6, 0), K.mat(Color(1.0, 0.78, 0.35), 0.3, 0.6, 2.5), 8)


static func iron_tower(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.6, 0.62, 0.5))
	var iron := K.mat(def.color, 0.55, 0.6)
	var h := 30.0
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var leg := K.box(root, Vector3(0.45, h * 0.52, 0.45), Vector3.ZERO, iron)
		leg.rotation = Vector3(c.y * 0.17, 0, -c.x * 0.17)
		leg.position = Vector3(c.x * w * 0.18, 0.35 + h * 0.26, c.y * d * 0.18)
	K.box(root, Vector3(w * 0.62, 0.4, d * 0.62), Vector3(0, 6.0, 0), iron)
	K.box(root, Vector3(w * 0.36, 0.35, d * 0.36), Vector3(0, 14.5, 0), iron)
	K.cyl(root, 0.35, 1.3, 13.0, Vector3(0, 14.8, 0), iron, 4)
	K.cyl(root, 0.08, 0.35, 4.0, Vector3(0, 27.8, 0), iron, 4)
	K.sphere(root, 0.25, Vector3(0, 31.9, 0), K.mat(Color(1.0, 0.85, 0.4), 0.3, 0.0, 3.0))


static func space_center(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	_plinth(root, w, d, Color(0.6, 0.6, 0.62))
	var white := K.mat(Color(0.95, 0.95, 0.97), 0.5)
	K.box(root, Vector3(w * 0.45, 6.0, d * 0.7), Vector3(-w * 0.22, 0.35, 0), K.facade(Color(0.85, 0.86, 0.9), {"floor_height": 6.0, "window_spacing": 3.0, "window_width": 0.8, "window_height": 0.2}))
	K.cyl(root, 1.6, 1.6, 0.6, Vector3(w * 0.22, 0.35, 0), K.mat(Color(0.4, 0.4, 0.42)), 16)
	K.cyl(root, 0.9, 0.9, 14.0, Vector3(w * 0.22, 0.95, 0), white, 14)
	K.cyl(root, 0.0, 0.9, 3.0, Vector3(w * 0.22, 14.95, 0), K.mat(Color(0.9, 0.3, 0.25), 0.5), 14)
	for i in 3:
		var a := TAU * i / 3.0
		K.box(root, Vector3(0.15, 2.5, 1.0), Vector3(w * 0.22 + cos(a) * 0.9, 0.95, sin(a) * 0.9), K.mat(Color(0.25, 0.3, 0.5)))
	var steel := K.mat(Color(0.75, 0.3, 0.2), 0.6, 0.4)
	K.box(root, Vector3(0.6, 16.0, 0.6), Vector3(w * 0.22 + 2.0, 0.35, 0), steel)
	K.box(root, Vector3(1.8, 0.25, 0.4), Vector3(w * 0.22 + 1.2, 10.0, 0), steel)


static func defense(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.45, 0.5, 0.4))
	K.box(root, Vector3(w - 1.4, 5.0, d - 2.4), Vector3(0, 0.1, -0.4), K.facade(Color(0.55, 0.6, 0.5), {"floor_height": 2.5, "window_spacing": 2.2, "window_width": 0.6, "window_height": 0.18, "roof": Color(0.35, 0.38, 0.33)}))
	K.cyl(root, 1.2, 1.2, 0.3, Vector3(w * 0.25, 5.1, -0.4), K.mat(Color(0.3, 0.3, 0.3)), 16)
	K.box(root, Vector3(0.2, 3.0, 0.2), Vector3(-w * 0.3, 5.1, -0.8), K.mat(Color(0.8, 0.8, 0.8)))
	K.box(root, Vector3(1.0, 0.6, 0.03), Vector3(-w * 0.3 + 0.5, 7.4, -0.8), K.mat(Color(0.3, 0.5, 0.9)))


## Wooden scaffolding shown while a wonder is under construction (progress 0..1).
static func scaffold(root: Node3D, w: float, d: float, height: float, progress: float) -> void:
	var wood := K.mat(Color(0.75, 0.6, 0.38), 0.9)
	var h := maxf(height * progress, 1.0)
	var cols := 4
	for i in cols + 1:
		for j in [0, cols]:
			for p: Vector2 in [Vector2(i, j), Vector2(j, i)]:
				var x := -w * 0.45 + w * 0.9 * p.x / cols
				var z := -d * 0.45 + d * 0.9 * p.y / cols
				K.box(root, Vector3(0.12, h, 0.12), Vector3(x, 0.1, z), wood)
	var levels := maxi(int(h / 2.5), 1)
	for l in levels + 1:
		var y := minf(l * 2.5, h)
		K.box(root, Vector3(w * 0.92, 0.1, 0.12), Vector3(0, y, -d * 0.45), wood)
		K.box(root, Vector3(w * 0.92, 0.1, 0.12), Vector3(0, y, d * 0.45), wood)
		K.box(root, Vector3(0.12, 0.1, d * 0.92), Vector3(-w * 0.45, y, 0), wood)
		K.box(root, Vector3(0.12, 0.1, d * 0.92), Vector3(w * 0.45, y, 0), wood)
	# crane
	var crane := K.mat(Color(1.0, 0.75, 0.2), 0.6)
	K.box(root, Vector3(0.35, height * 1.15, 0.35), Vector3(w * 0.55, 0.1, -d * 0.55), crane)
	var jib := K.box(root, Vector3(w * 0.9, 0.3, 0.3), Vector3(w * 0.2, height * 1.15, -d * 0.55), crane)
	jib.rotation.y = 0.6
