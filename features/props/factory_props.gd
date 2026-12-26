class_name FactoryProps
extends RefCounted
## Workshop machinery built from primitives with worn-metal surfaces. Each one
## replaces a toy-like kit model and keeps its exact footprint, so layouts,
## collision and navigation stay the same.

const SIZES: Dictionary[String, Vector3] = {
	"factory_box": Vector3(1.1, 0.55, 1.0),
	"factory_conveyor": Vector3(1.3, 0.546, 1.316),
	"factory_scanner": Vector3(0.7, 1.07, 1.6),
	"factory_machine": Vector3(1.2, 1.29, 1.5),
	"factory_cutting": Vector3(1.95, 1.078, 1.95),
	"factory_pipe": Vector3(1.0, 1.0, 1.016),
}


static func build(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"factory_box":
			_cartons(root)
		"factory_conveyor":
			_conveyor(root)
		"factory_scanner":
			_console(root)
		"factory_machine":
			_motor_unit(root)
		"factory_cutting":
			_cutting_table(root)
		_:
			_valve_stand(root)
	return root


static func _paint(colour: String) -> StandardMaterial3D:
	return IndustrialGraphics.surface("chipped_paint", 1.0, Color(colour))


static func _wood() -> StandardMaterial3D:
	return IndustrialGraphics.surface("mill_floor", 1.6, Color(0.95, 0.86, 0.72))


static func _cartons(root: Node3D) -> void:
	var wood := _wood()
	var card := IndustrialGraphics.surface("cardboard", 0.8)
	var tape := IndustrialGraphics.material(Color("#6d5a3c"))
	for z: float in [-0.44, 0.0, 0.44]:
		IndustrialGraphics.box(root, Vector3(0, 0.045, z), Vector3(1.08, 0.09, 0.1), wood)
	for index in 6:
		IndustrialGraphics.box(root, Vector3(-0.475 + index * 0.19, 0.102, 0), Vector3(0.13, 0.024, 0.98), wood)
	# Two big cartons and two small ones, slightly out of line.
	var cartons: Array[AABB] = [
		AABB(Vector3(-0.27, 0.114, -0.22), Vector3(0.5, 0.42, 0.5)), AABB(Vector3(0.27, 0.114, -0.23), Vector3(0.48, 0.36, 0.48)),
		AABB(Vector3(-0.25, 0.114, 0.27), Vector3(0.52, 0.28, 0.42)), AABB(Vector3(0.29, 0.114, 0.26), Vector3(0.44, 0.39, 0.44)),
	]
	for index in cartons.size():
		var at := cartons[index].position
		var size := cartons[index].size
		var turn := (index % 3 - 1) * 0.05
		IndustrialGraphics.box(root, at + Vector3.UP * size.y * 0.5, size, card).rotation.y = turn
		IndustrialGraphics.box(root, at + Vector3.UP * (size.y * 0.5 + 0.001), Vector3(0.055, size.y + 0.002, size.z + 0.004), tape).rotation.y = turn


static func _conveyor(root: Node3D) -> void:
	var frame := _paint("#b39650")
	var leg := _paint("#666f72")
	var roller := _paint("#a9aba6")
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(root, Vector3(side * 0.62, 0.46, 0), Vector3(0.05, 0.16, 1.31), frame)
		for z: float in [-0.52, 0.52]:
			IndustrialGraphics.box(root, Vector3(side * 0.6, 0.2, z), Vector3(0.06, 0.4, 0.06), leg)
			IndustrialGraphics.box(root, Vector3(side * 0.6, 0.012, z), Vector3(0.13, 0.024, 0.13), leg)
	for z: float in [-0.52, 0.52]:
		IndustrialGraphics.box(root, Vector3(0, 0.16, z), Vector3(1.18, 0.05, 0.04), leg)
	for index in 11:
		var z := -0.58 + index * 0.116
		IndustrialGraphics.rod(root, Vector3(-0.6, 0.49, z), Vector3(0.6, 0.49, z), 0.042, 0.042, roller, 12)


## Control desk: sloped panel with gauges, switches and dead lamps.
static func _console(root: Node3D) -> void:
	var casing := _paint("#92a698")
	var panel := _paint("#525c59")
	var dark := IndustrialGraphics.material(Color("#191c1b"))
	var dial := IndustrialGraphics.material(Color("#b9b49c"))
	var lens: Array[StandardMaterial3D] = [IndustrialGraphics.material(Color("#7a2a20")),
		IndustrialGraphics.material(Color("#8a7a2c")), IndustrialGraphics.material(Color("#2f5b3a"))]
	IndustrialGraphics.box(root, Vector3(0, 0.05, 0), Vector3(0.6, 0.1, 1.5), dark)
	IndustrialGraphics.box(root, Vector3(0, 0.43, 0), Vector3(0.66, 0.68, 1.58), casing)
	for z: float in [-0.39, 0.39]:
		for side: float in [-1.0, 1.0]:
			IndustrialGraphics.box(root, Vector3(side * 0.334, 0.43, z), Vector3(0.012, 0.56, 0.68), panel)
			IndustrialGraphics.box(root, Vector3(side * 0.344, 0.45, z + 0.27), Vector3(0.012, 0.1, 0.025), dark)
	# Wedge that carries the sloped panel.
	var wedge := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.left_to_right = 1.0
	prism.size = Vector3(0.64, 0.24, 1.56)
	prism.material = casing
	wedge.mesh = prism
	wedge.position = Vector3(0, 0.85, 0)
	root.add_child(wedge)
	var slope := Node3D.new()
	slope.position = Vector3(0, 0.86, 0)
	slope.rotation.z = 0.42
	root.add_child(slope)
	IndustrialGraphics.box(slope, Vector3.ZERO, Vector3(0.68, 0.1, 1.58), casing)
	IndustrialGraphics.box(slope, Vector3(0, 0.052, 0), Vector3(0.58, 0.01, 1.46), panel)
	for index in 4:
		var z := -0.54 + index * 0.36
		IndustrialGraphics.rod(slope, Vector3(0.13, 0.05, z), Vector3(0.13, 0.08, z), 0.105, 0.1, dark, 18)
		IndustrialGraphics.rod(slope, Vector3(0.13, 0.08, z), Vector3(0.13, 0.083, z), 0.085, 0.085, dial, 18)
		IndustrialGraphics.box(slope, Vector3(0.145, 0.086, z + 0.01), Vector3(0.07, 0.004, 0.008), dark).rotation.y = 0.6 * index
	for index in 9:
		var z := -0.6 + index * 0.15
		IndustrialGraphics.rod(slope, Vector3(-0.09, 0.05, z), Vector3(-0.09, 0.075, z), 0.02, 0.017, lens[index % 3], 10)
		IndustrialGraphics.rod(slope, Vector3(-0.2, 0.05, z), Vector3(-0.215, 0.1, z), 0.008, 0.011, dial, 8)


## Electric motor driving a gearbox through a guarded belt, on a bolted base.
static func _motor_unit(root: Node3D) -> void:
	var green := _paint("#7fa88d")
	var dark := _paint("#5a6663")
	var steel := _paint("#9b9d98")
	var concrete := IndustrialGraphics.surface("concrete_floor", 1.6)
	IndustrialGraphics.box(root, Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.5), concrete)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(root, Vector3(side * 0.42, 0.2, 0), Vector3(0.12, 0.12, 1.36), dark)
		for z: float in [-0.6, 0.0, 0.6]:
			IndustrialGraphics.rod(root, Vector3(side * 0.42, 0.26, z), Vector3(side * 0.42, 0.29, z), 0.03, 0.03, steel, 6)
	var motor := Vector3(0.05, 0.56, 0.36)
	IndustrialGraphics.box(root, motor + Vector3.DOWN * 0.24, Vector3(0.62, 0.12, 0.44), dark)
	IndustrialGraphics.rod(root, motor - Vector3.RIGHT * 0.38, motor + Vector3.RIGHT * 0.38, 0.25, 0.25, green, 20)
	for index in 9:
		var x := -0.3 + index * 0.075
		IndustrialGraphics.rod(root, motor + Vector3.RIGHT * x, motor + Vector3.RIGHT * (x + 0.02), 0.285, 0.285, green, 20)
	IndustrialGraphics.rod(root, motor + Vector3.RIGHT * 0.38, motor + Vector3.RIGHT * 0.46, 0.23, 0.17, dark, 20)
	IndustrialGraphics.box(root, motor + Vector3(-0.05, 0.31, 0), Vector3(0.24, 0.12, 0.18), dark)
	var gear := Vector3(0.05, 0.66, -0.34)
	IndustrialGraphics.box(root, gear, Vector3(0.66, 0.78, 0.56), green)
	IndustrialGraphics.box(root, gear + Vector3.UP * 0.42, Vector3(0.74, 0.07, 0.64), dark)
	IndustrialGraphics.rod(root, gear + Vector3(0.33, 0.06, 0), gear + Vector3(0.41, 0.06, 0), 0.21, 0.21, dark, 20)
	IndustrialGraphics.rod(root, gear + Vector3(0.41, 0.06, 0), gear + Vector3(0.52, 0.06, 0), 0.06, 0.06, steel, 12)
	for index in 8:
		var around := Vector3(0, sin(index * TAU / 8.0), cos(index * TAU / 8.0)) * 0.17
		IndustrialGraphics.rod(root, gear + Vector3(0.41, 0.06, 0) + around, gear + Vector3(0.43, 0.06, 0) + around, 0.02, 0.02, steel, 6)
	IndustrialGraphics.rod(root, gear + Vector3(0.12, 0.45, 0.1), gear + Vector3(0.12, 0.62, 0.1), 0.05, 0.05, steel, 12)
	# Mesh belt guard along the left side.
	var guard := _paint("#c09a45")
	IndustrialGraphics.box(root, Vector3(-0.48, 0.6, 0.0), Vector3(0.14, 0.6, 1.16), guard)
	for index in 7:
		IndustrialGraphics.box(root, Vector3(-0.555, 0.6, -0.45 + index * 0.15), Vector3(0.012, 0.46, 0.06), dark)


## Cloth under a hinged blade on a long-legged steel bench.
static func _cutting_table(root: Node3D) -> void:
	var steel := _paint("#87938f")
	var dark := _paint("#363c3b")
	var blade := _paint("#b4b6b0")
	var cloth := IndustrialGraphics.textured_material(Color("#5f5a50"), IndustrialGraphics.Finish.TEXTILE)
	var top := _wood()
	IndustrialGraphics.box(root, Vector3(0, 0.82, 0), Vector3(1.93, 0.07, 1.93), top)
	IndustrialGraphics.box(root, Vector3(0, 0.76, 0), Vector3(1.8, 0.07, 1.8), steel)
	IndustrialGraphics.box(root, Vector3(0, 0.24, 0), Vector3(1.7, 0.035, 1.6), steel)
	for x: float in [-0.84, 0.84]:
		for z: float in [-0.84, 0.84]:
			IndustrialGraphics.box(root, Vector3(x, 0.37, z), Vector3(0.09, 0.74, 0.09), steel)
			IndustrialGraphics.box(root, Vector3(x, 0.01, z), Vector3(0.16, 0.02, 0.16), dark)
	for layer in 4:
		IndustrialGraphics.box(root, Vector3(0.18 + layer * 0.015, 0.863 + layer * 0.014, 0.1 - layer * 0.02),
			Vector3(1.2 - layer * 0.05, 0.012, 1.3 - layer * 0.04), cloth)
	IndustrialGraphics.rod(root, Vector3(-0.75, 0.93, -0.8), Vector3(-0.75, 0.93, 0.8), 0.075, 0.075, cloth, 16)
	IndustrialGraphics.box(root, Vector3(0, 0.9, -0.86), Vector3(1.86, 0.09, 0.06), dark)
	IndustrialGraphics.box(root, Vector3(0.1, 0.965, -0.8), Vector3(1.6, 0.07, 0.016), blade)
	IndustrialGraphics.rod(root, Vector3(0.8, 0.95, -0.8), Vector3(0.93, 1.06, -0.72), 0.022, 0.022, dark, 10)
	for index in 3:
		IndustrialGraphics.rod(root, Vector3(-0.5 + index * 0.45, 0.36, -0.6), Vector3(-0.5 + index * 0.45, 0.36, 0.6),
			0.1, 0.1, cloth, 14)


## Flanged riser with a bonnet valve and a side branch.
static func _valve_stand(root: Node3D) -> void:
	var pipe := _paint("#7ea399")
	var flange := _paint("#626b68")
	var red := _paint("#a2402f")
	var concrete := IndustrialGraphics.surface("concrete_floor", 1.6)
	IndustrialGraphics.box(root, Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 1.016), concrete)
	var axis := Vector3(0, 0.42, 0)
	IndustrialGraphics.rod(root, axis + Vector3.FORWARD * 0.5, axis + Vector3.BACK * 0.5, 0.17, 0.17, pipe, 20)
	for z: float in [-0.48, -0.2, 0.2, 0.48]:
		IndustrialGraphics.rod(root, axis + Vector3.BACK * (z - 0.025), axis + Vector3.BACK * (z + 0.025), 0.24, 0.24, flange, 20)
	IndustrialGraphics.ellipsoid(root, axis, Vector3(0.46, 0.44, 0.42), pipe)
	IndustrialGraphics.rod(root, axis, axis + Vector3.UP * 0.34, 0.13, 0.09, pipe, 16)
	IndustrialGraphics.rod(root, axis + Vector3.UP * 0.28, axis + Vector3.UP * 0.32, 0.17, 0.17, flange, 16)
	IndustrialGraphics.rod(root, axis + Vector3.UP * 0.32, axis + Vector3.UP * 0.55, 0.022, 0.022, flange, 10)
	var wheel := axis + Vector3.UP * 0.53
	for index in 16:
		var from := Vector3(cos(index * TAU / 16.0), 0, sin(index * TAU / 16.0)) * 0.21
		var to := Vector3(cos((index + 1) * TAU / 16.0), 0, sin((index + 1) * TAU / 16.0)) * 0.21
		IndustrialGraphics.rod(root, wheel + from, wheel + to, 0.018, 0.018, red, 6)
		if index % 4 == 0:
			IndustrialGraphics.rod(root, wheel, wheel + from, 0.013, 0.013, red, 6)
	for z: float in [-0.34, 0.34]:
		IndustrialGraphics.box(root, Vector3(0, 0.18, z), Vector3(0.3, 0.18, 0.08), flange)
	IndustrialGraphics.rod(root, axis + Vector3(0, 0, 0.34), axis + Vector3(0.44, 0, 0.34), 0.08, 0.08, pipe, 14)
	IndustrialGraphics.rod(root, axis + Vector3(0.42, 0, 0.34), axis + Vector3(0.46, 0, 0.34), 0.13, 0.13, flange, 14)
