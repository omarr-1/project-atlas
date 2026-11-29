class_name StylesBusiness
extends RefCounted
## Procedural models: commercial, industrial and utility buildings. Front faces +Z.

const K := preload("res://scripts/buildings/visual_kit.gd")


static func shop(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.75, 0.74, 0.72))
	var wall := Color(0.92, 0.9, 0.86)
	K.box(root, Vector3(w - 0.6, 4.2, d - 1.2), Vector3(0, 0.1, -0.3), K.facade(wall, {"shop_front": 1.0, "floor_height": 4.2, "roof": Color(0.4, 0.4, 0.42)}))
	var awning := K.mat(def.color, 0.7)
	K.box(root, Vector3(w - 0.7, 0.12, 0.9), Vector3(0, 3.0, (d - 1.2) * 0.5 - 0.3 + 0.4), awning)
	K.box(root, Vector3(w * 0.5, 0.6, 0.12), Vector3(0, 3.5, (d - 1.2) * 0.5 - 0.24), K.mat(def.color.lightened(0.3), 0.5, 0.0, 1.2))
	K.box(root, Vector3(0.6, 0.6, 0.6), Vector3(w * 0.32, 4.3, -0.8), K.mat(Color(0.6, 0.6, 0.62)))


static func market(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.78, 0.76, 0.72))
	var base := K.facade(Color(0.85, 0.82, 0.76), {"shop_front": 1.0, "floor_height": 4.5, "roof": Color(0.3, 0.32, 0.35)})
	K.box(root, Vector3(w - 1.0, 4.5, d - 1.6), Vector3(0, 0.1, -0.2), base)
	# glass barrel-style roof made of ribs
	var glass := K.mat(Color(0.55, 0.75, 0.85, 0.6), 0.1, 0.2)
	K.gable(root, Vector3(w - 1.0, 1.8, d - 1.6), Vector3(0, 4.6, -0.2), glass, PI * 0.5)
	var rib := K.mat(def.color, 0.6)
	for i in 5:
		K.box(root, Vector3(0.15, 0.25, d - 1.4), Vector3(-w * 0.4 + i * w * 0.2, 4.6, -0.2), rib)
	for i in 3:
		K.box(root, Vector3(1.4, 0.1, 1.0), Vector3(-w * 0.3 + i * w * 0.3, 2.6, (d - 1.6) * 0.5 + 0.3), K.mat([Color(0.9, 0.3, 0.3), Color(0.95, 0.8, 0.3), Color(0.3, 0.6, 0.9)][i], 0.7))


static func office(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.72, 0.72, 0.74))
	var floors := maxi(def.floors, 6)
	var h := floors * 3.6
	var glass := {"curtain_wall": 1.0, "floor_height": 3.6, "window_spacing": 1.4, "glass": Color(0.2, 0.38, 0.55), "roof": Color(0.28, 0.3, 0.33), "frame": Color(0.75, 0.78, 0.82)}
	K.box(root, Vector3(w - 1.4, h, d - 1.4), Vector3(0, 0.1, 0), K.facade(Color(0.75, 0.78, 0.82), glass))
	K.box(root, Vector3(w - 1.0, 0.5, d - 1.0), Vector3(0, 0.1 + h, 0), K.mat(Color(0.82, 0.84, 0.86), 0.5, 0.3))
	K.box(root, Vector3(2.2, 2.0, 2.2), Vector3(0, 0.6 + h, 0), K.mat(Color(0.55, 0.57, 0.6)))
	K.box(root, Vector3(w - 0.8, 0.25, 1.8), Vector3(0, 3.4, (d - 1.4) * 0.5 + 0.7), K.mat(Color(0.85, 0.86, 0.88), 0.4, 0.4))


static func farm(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.1, d - 0.2), Vector3.ZERO, K.mat(Color(0.45, 0.35, 0.25), 0.95))
	var crops := [Color(0.55, 0.75, 0.3), Color(0.85, 0.75, 0.35), Color(0.45, 0.65, 0.28)]
	var rows := 7
	for i in rows:
		var x := -w * 0.45 + (w * 0.62) * (i + 0.5) / rows
		K.box(root, Vector3(w * 0.62 / rows * 0.7, 0.35, d - 1.2), Vector3(x, 0.1, 0), K.mat(crops[(i / 3) % crops.size()], 0.95))
	var barn := K.mat(Color(0.7, 0.2, 0.15), 0.85)
	K.box(root, Vector3(3.2, 3.0, 4.5), Vector3(w * 0.32, 0.1, -d * 0.18), barn)
	K.gable(root, Vector3(3.6, 1.6, 4.8), Vector3(w * 0.32, 3.1, -d * 0.18), K.mat(Color(0.35, 0.33, 0.32)), PI * 0.5)
	K.cyl(root, 1.0, 1.0, 5.5, Vector3(w * 0.36, 0.1, d * 0.3), K.mat(Color(0.82, 0.83, 0.85), 0.5, 0.4))
	K.sphere(root, 1.0, Vector3(w * 0.36, 5.6, d * 0.3), K.mat(Color(0.82, 0.83, 0.85), 0.5, 0.4), 0.6)


static func workshop(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.55, 0.55, 0.55))
	var wall := K.facade(Color(0.72, 0.73, 0.75), {"floor_height": 5.0, "window_spacing": 3.0, "window_width": 0.6, "window_height": 0.3, "roof": Color(0.4, 0.42, 0.45)})
	K.box(root, Vector3(w - 1.2, 5.0, d - 2.0), Vector3(0, 0.1, -0.4), wall)
	_sawtooth(root, w - 1.2, d - 2.0, Vector3(0, 5.1, -0.4), 3)
	K.box(root, Vector3(2.6, 3.2, 0.1), Vector3(-w * 0.2, 0.1, -0.4 + (d - 2.0) * 0.5), K.mat(Color(0.95, 0.7, 0.25), 0.6))
	K.box(root, Vector3(1.2, 1.0, 1.2), Vector3(w * 0.3, 0.1, d * 0.38), K.mat(Color(0.5, 0.4, 0.3)))


static func factory(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.5, 0.5, 0.5))
	var wall := K.facade(Color(0.65, 0.66, 0.7), {"floor_height": 6.0, "window_spacing": 3.5, "window_width": 0.7, "window_height": 0.22, "roof": Color(0.38, 0.4, 0.42)})
	K.box(root, Vector3(w - 1.4, 6.0, d - 2.0), Vector3(-0.5, 0.1, -0.3), wall)
	_sawtooth(root, w - 1.4, d - 2.0, Vector3(-0.5, 6.1, -0.3), 5)
	var brick := K.mat(Color(0.55, 0.3, 0.25), 0.9)
	K.cyl(root, 0.7, 0.9, 16.0, Vector3(w * 0.38, 0.1, -d * 0.25), brick, 10)
	K.cyl(root, 0.75, 0.75, 0.6, Vector3(w * 0.38, 15.6, -d * 0.25), K.mat(Color(0.25, 0.25, 0.25)), 10)
	K.cyl(root, 0.5, 0.65, 11.0, Vector3(w * 0.38, 0.1, d * 0.12), brick, 10)
	var tank := K.mat(Color(0.85, 0.86, 0.88), 0.4, 0.5)
	K.cyl(root, 1.1, 1.1, 3.0, Vector3(w * 0.36, 0.1, d * 0.36), tank)


static func _sawtooth(root: Node3D, w: float, d: float, pos: Vector3, teeth: int) -> void:
	var roof := K.mat(Color(0.42, 0.44, 0.48), 0.8)
	var glass := K.mat(Color(0.5, 0.7, 0.8, 0.8), 0.15, 0.2)
	var tw := w / teeth
	for i in teeth:
		var x := pos.x - w * 0.5 + tw * (i + 0.5)
		K.box(root, Vector3(tw * 0.5, 1.6, d), Vector3(x - tw * 0.25, pos.y, pos.z), roof)
		K.box(root, Vector3(0.08, 1.6, d), Vector3(x, pos.y, pos.z), glass)


static func warehouse(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.55, 0.56, 0.58))
	K.box(root, Vector3(w - 1.0, 6.0, d - 2.4), Vector3(0, 0.1, -0.6), K.facade(def.color, {"floor_height": 6.0, "window_spacing": 4.0, "window_width": 0.3, "window_height": 0.12, "roof": Color(0.5, 0.52, 0.55)}))
	for i in 2:
		K.box(root, Vector3(2.4, 3.6, 0.1), Vector3(-w * 0.22 + i * w * 0.44, 0.1, -0.6 + (d - 2.4) * 0.5), K.mat(Color(0.82, 0.83, 0.85), 0.5, 0.3))
	for i in 3:
		K.box(root, Vector3(1.2, 1.0, 1.0), Vector3(-w * 0.3 + i * 1.4, 0.1, d * 0.4), K.mat([Color(0.8, 0.45, 0.2), Color(0.3, 0.5, 0.7), Color(0.4, 0.6, 0.35)][i]))


static func power_coal(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.45, 0.45, 0.47))
	var concrete := K.mat(Color(0.78, 0.78, 0.76), 0.95)
	K.cyl(root, 1.9, 2.6, 10.0, Vector3(-w * 0.22, 0.1, -d * 0.2), concrete, 16)
	K.cyl(root, 1.9, 2.6, 10.0, Vector3(w * 0.2, 0.1, -d * 0.2), concrete, 16)
	K.box(root, Vector3(w * 0.75, 7.0, 3.6), Vector3(0, 0.1, d * 0.22), K.facade(Color(0.6, 0.62, 0.66), {"floor_height": 7.0, "window_spacing": 2.5, "window_width": 0.5, "window_height": 0.15}))
	var brick := K.mat(Color(0.6, 0.3, 0.25), 0.9)
	K.cyl(root, 0.55, 0.75, 20.0, Vector3(w * 0.38, 0.1, d * 0.38), brick, 10)
	for i in 3:
		K.cyl(root, 0.58, 0.58, 0.5, Vector3(w * 0.38, 4.0 + i * 6.0, d * 0.38), K.mat(Color(0.9, 0.9, 0.9)), 10)
	K.box(root, Vector3(3.0, 1.2, 2.0), Vector3(-w * 0.32, 0.1, d * 0.38), K.mat(Color(0.12, 0.12, 0.12), 0.95))


static func wind(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(2.0, 0.3, 2.0), Vector3.ZERO, K.mat(Color(0.7, 0.7, 0.7)))
	var white := K.mat(Color(0.95, 0.95, 0.96), 0.5)
	K.cyl(root, 0.18, 0.35, 18.0, Vector3(0, 0.3, 0), white, 10)
	K.box(root, Vector3(0.6, 0.6, 1.6), Vector3(0, 18.0, -0.2), white)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 18.3, 0.7)
	root.add_child(rotor)
	for i in 3:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / 3.0
		rotor.add_child(arm)
		K.box(arm, Vector3(0.35, 7.0, 0.1), Vector3(0, 0, 0), white)
	rotor.set_script(preload("res://scripts/buildings/spinner.gd"))


static func solar(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.1, d - 0.2), Vector3.ZERO, K.mat(Color(0.5, 0.6, 0.4), 0.95))
	var panel := K.mat(Color(0.12, 0.18, 0.35), 0.15, 0.6)
	var legs := K.mat(Color(0.7, 0.7, 0.72), 0.5, 0.5)
	for r in 3:
		for c in 2:
			var p := Vector3(-w * 0.25 + c * w * 0.5, 0.1, -d * 0.32 + r * d * 0.32)
			K.box(root, Vector3(0.15, 0.9, 0.15), p, legs)
			var pm := K.box(root, Vector3(w * 0.42, 0.08, d * 0.24), p + Vector3(0, 0.9, 0), panel)
			pm.rotation.x = -0.45


static func water_pump(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.6, 0.62, 0.64))
	K.box(root, Vector3(2.0, 2.6, 2.0), Vector3(-0.6, 0.1, -0.5), K.facade(Color(0.85, 0.88, 0.92), {"floor_height": 2.6, "window_spacing": 1.0, "window_height": 0.25}))
	var pipe := K.mat(Color(0.25, 0.5, 0.85), 0.4, 0.5)
	K.cyl(root, 0.9, 0.9, 2.2, Vector3(0.9, 0.1, 0.8), pipe, 12)
	K.box(root, Vector3(0.3, 0.3, 2.4), Vector3(0.9, 0.8, -0.6), pipe)


static func water_tower(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.4, 0.15, d - 0.4), Vector3.ZERO, K.mat(Color(0.6, 0.62, 0.64)))
	var steel := K.mat(Color(0.55, 0.58, 0.62), 0.5, 0.6)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		K.cyl(root, 0.08, 0.1, 8.0, Vector3(cos(a) * 1.0, 0.1, sin(a) * 1.0), steel, 6)
	K.cyl(root, 0.15, 0.15, 8.0, Vector3(0, 0.1, 0), steel, 6)
	K.cyl(root, 1.6, 1.2, 1.2, Vector3(0, 7.8, 0), K.mat(def.color, 0.4, 0.3), 14)
	K.cyl(root, 1.6, 1.6, 2.0, Vector3(0, 9.0, 0), K.mat(def.color, 0.4, 0.3), 14)
	K.cyl(root, 0.0, 1.7, 0.9, Vector3(0, 11.0, 0), K.mat(Color(0.45, 0.5, 0.58), 0.5, 0.4), 14)


static func landfill(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	K.box(root, Vector3(w - 0.2, 0.12, d - 0.2), Vector3.ZERO, K.mat(Color(0.42, 0.38, 0.3), 0.95))
	var dirt := [Color(0.45, 0.4, 0.32), Color(0.5, 0.45, 0.38), Color(0.38, 0.42, 0.35)]
	for i in 5:
		var p := Vector3(rng.randf_range(-w * 0.3, w * 0.25), 0.1, rng.randf_range(-d * 0.3, d * 0.25))
		K.sphere(root, rng.randf_range(1.6, 2.6), p, K.mat(dirt[i % 3], 0.95), 0.45)
	K.box(root, Vector3(2.4, 2.6, 2.0), Vector3(w * 0.33, 0.1, d * 0.33), K.facade(Color(0.7, 0.72, 0.6), {"floor_height": 2.6, "window_spacing": 1.2, "window_height": 0.3}))
	K.box(root, Vector3(1.6, 1.0, 2.8), Vector3(w * 0.05, 0.1, d * 0.36), K.mat(Color(0.95, 0.7, 0.2)))
	# perimeter fence
	var fence := K.mat(Color(0.55, 0.57, 0.6), 0.5, 0.5)
	K.box(root, Vector3(w - 0.4, 1.2, 0.08), Vector3(0, 0.1, -d * 0.5 + 0.25), fence)
	K.box(root, Vector3(0.08, 1.2, d - 0.4), Vector3(-w * 0.5 + 0.25, 0.1, 0), fence)
	K.box(root, Vector3(0.08, 1.2, d - 0.4), Vector3(w * 0.5 - 0.25, 0.1, 0), fence)


static func recycling(root: Node3D, def: BuildingDef, w: float, d: float, rng: RandomNumberGenerator) -> void:
	StylesHomes.lot(root, w, d, Color(0.55, 0.6, 0.56))
	K.box(root, Vector3(w - 1.4, 6.0, d - 2.6), Vector3(0, 0.1, -0.6), K.facade(def.color, {"floor_height": 6.0, "window_spacing": 2.6, "window_width": 0.7, "window_height": 0.25, "roof": Color(0.35, 0.55, 0.4)}))
	K.box(root, Vector3(w - 2.0, 0.2, d - 3.2), Vector3(0, 6.1, -0.6), K.mat(Color(0.15, 0.22, 0.4), 0.15, 0.6))
	for i in 3:
		K.box(root, Vector3(1.2, 1.1, 1.2), Vector3(-w * 0.3 + i * 1.5, 0.1, d * 0.38), K.mat([Color(0.2, 0.5, 0.85), Color(0.3, 0.7, 0.35), Color(0.95, 0.8, 0.25)][i]))
