class_name IndustrialFurniture
extends RefCounted

const SIZES: Dictionary[String, Vector3] = {
	"pallet_rack": Vector3(1.7, 2.05, 0.78),
	"sewing_station": Vector3(1.46, 1.15, 0.69),
	"fabric_rack": Vector3(1.44, 1.52, 0.65),
}
const SEWING_MACHINE: PackedScene = preload("res://assets/models/poly_google_sewing/sewing-machine.glb")
const ROLL_COLOURS: Array[Color] = [
	Color(0.49, 0.41, 0.32), Color(0.35, 0.45, 0.42), Color(0.43, 0.30, 0.33),
	Color(0.30, 0.36, 0.48), Color(0.54, 0.50, 0.41),
]


static func create(id: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GameConfig.LAYER_WORLD
	var size := SIZES[id]
	var steel := IndustrialGraphics.textured_material(Color(0.31, 0.37, 0.37), IndustrialGraphics.Finish.METAL)
	steel.metallic = 0.52
	steel.roughness = 0.69
	var wood := IndustrialGraphics.textured_material(Color(0.45, 0.35, 0.26), IndustrialGraphics.Finish.WOOD)
	if id == "sewing_station":
		_make_station(body, steel, wood)
	else:
		_make_rack(body, steel, wood, size, id == "fabric_rack")
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = size.y * 0.5
	body.add_child(collision)
	return body


static func _make_station(body: Node3D, steel: StandardMaterial3D, wood: StandardMaterial3D) -> void:
	var felt := IndustrialGraphics.material(Color(0.26, 0.36, 0.33))
	var wear := IndustrialGraphics.material(Color(0.52, 0.41, 0.29))
	var rubber := IndustrialGraphics.material(Color(0.11, 0.13, 0.12))
	IndustrialGraphics.box(body, Vector3(0.0, 0.75, 0.0), Vector3(1.46, 0.09, 0.69), wood)
	IndustrialGraphics.box(body, Vector3(0.0, 0.750, 0.336), Vector3(1.42, 0.045, 0.021), wear)
	IndustrialGraphics.box(body, Vector3(-0.49, 0.800, 0.02), Vector3(0.34, 0.01, 0.52), felt)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.23, 0.23]:
			IndustrialGraphics.box(body, Vector3(side * 0.57, 0.35, z), Vector3(0.062, 0.70, 0.067), steel)
			IndustrialGraphics.box(body, Vector3(side * 0.57, 0.024, z), Vector3(0.11, 0.045, 0.115), rubber)
		IndustrialGraphics.box(body, Vector3(side * 0.57, 0.15, 0.0), Vector3(0.065, 0.055, 0.49), steel)
		IndustrialGraphics.rod(body, Vector3(side * 0.57, 0.16, 0.2),
			Vector3(side * 0.57, 0.64, -0.2), 0.021, 0.021, steel, 8)
	IndustrialGraphics.box(body, Vector3(0.0, 0.15, 0.071), Vector3(1.10, 0.053, 0.055), steel)
	IndustrialGraphics.box(body, Vector3(0.16, 0.18, 0.11), Vector3(0.23, 0.042, 0.23), rubber).rotation.x = 0.24
	IndustrialGraphics.box(body, Vector3(0.47, 0.62, 0.12), Vector3(0.29, 0.17, 0.30), wood)
	IndustrialGraphics.box(body, Vector3(0.47, 0.63, 0.281), Vector3(0.083, 0.03, 0.026), steel)
	IndustrialGraphics.rod(body, Vector3(-0.56, 0.80, 0.10), Vector3(-0.56, 0.86, 0.10), 0.036, 0.036, wear)
	_add_machine(body)


static func _add_machine(body: Node3D) -> void:
	var machine := SEWING_MACHINE.instantiate() as Node3D
	var bounds := ModelBounds.local_aabb(machine)
	var ratio := Vector3(0.86, 0.34, 0.5) / bounds.size
	var fit := minf(ratio.x, minf(ratio.y, ratio.z))
	var center := bounds.get_center()
	machine.scale = Vector3.ONE * fit
	machine.position = Vector3(0.0, 0.795, 0.0) - Vector3(center.x, bounds.position.y, center.z) * fit
	PropFactory.weather(machine)
	body.add_child(machine)


static func _make_rack(body: Node3D, steel: StandardMaterial3D, wood: StandardMaterial3D,
		size: Vector3, fabric: bool) -> void:
	var front := IndustrialGraphics.material(Color(0.51, 0.38, 0.24) if fabric else Color(0.62, 0.35, 0.16))
	var brace := IndustrialGraphics.material(Color(0.16, 0.20, 0.19))
	var empty := IndustrialGraphics.material(Color(0.105, 0.092, 0.072))
	var paper := IndustrialGraphics.material(Color(0.60, 0.53, 0.38))
	var rolls: Array[StandardMaterial3D] = []
	if fabric:
		for colour in ROLL_COLOURS:
			rolls.append(IndustrialGraphics.textured_material(colour, IndustrialGraphics.Finish.TEXTILE))
	_build_rack_frame(body, steel, brace, size)
	for row in 3:
		var y := 0.14 + row * (size.y - 0.48) * 0.5
		IndustrialGraphics.box(body, Vector3(0.0, y, 0.0), Vector3(size.x - 0.04, 0.038, size.z - 0.04), wood)
		IndustrialGraphics.box(body, Vector3(0.0, y - 0.017, size.z * 0.46), Vector3(size.x, 0.063, 0.045), front)
		IndustrialGraphics.box(body, Vector3(size.x * 0.35, y - 0.009, size.z * 0.492), Vector3(0.14, 0.031, 0.003), paper)
		for index in 3:
			if row == 2 and index == 1:
				continue
			var x := (index - 1.0) * size.x * 0.285 + (float(row % 2) - 0.5) * 0.045
			if fabric:
				_add_roll(body, Vector3(x, y + 0.131, 0.0), rolls[(index + 2 * row) % rolls.size()], paper, empty)
			else:
				_add_parcel(body, Vector3(x, y, 0.0), size, index, wood, paper)


static func _build_rack_frame(body: Node3D, steel: StandardMaterial3D, brace: StandardMaterial3D,
		size: Vector3) -> void:
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var foot := Vector3(x * (size.x - 0.13), 0.016, z * (size.z - 0.13))
			IndustrialGraphics.box(body, foot, Vector3(0.13, 0.032, 0.13), brace)
			IndustrialGraphics.box(body, Vector3(foot.x, size.y * 0.5, foot.z),
				Vector3(0.063, size.y, 0.068), steel)
		var left := Vector3(x * (size.x - 0.12), 0.20, -size.z * 0.37)
		var right := Vector3(left.x, size.y - 0.14, size.z * 0.37)
		IndustrialGraphics.rod(body, left, right, 0.017, 0.017, brace, 8)
		IndustrialGraphics.rod(body, Vector3(left.x, left.y, right.z), Vector3(right.x, right.y, left.z),
			0.017, 0.017, brace, 8)


static func _add_parcel(body: Node3D, at: Vector3, size: Vector3, index: int,
		wood: StandardMaterial3D, paper: StandardMaterial3D) -> void:
	var height := 0.22 + index * 0.048
	var dimensions := Vector3(size.x * 0.244, height, size.z * 0.72)
	var centre := at + Vector3(0.0, height * 0.5 + 0.022, 0.0)
	IndustrialGraphics.box(body, centre, dimensions, wood)
	IndustrialGraphics.box(body, centre + Vector3(0.0, height * 0.5 + 0.002, 0.0),
		Vector3(0.044, 0.005, dimensions.z + 0.006), paper)
	IndustrialGraphics.box(body, centre + Vector3(-0.058, 0.032, dimensions.z * 0.5 + 0.001),
		Vector3(0.09, 0.057, 0.004), paper)


static func _add_roll(body: Node3D, at: Vector3, cloth: StandardMaterial3D,
		paper: StandardMaterial3D, empty: StandardMaterial3D) -> void:
	IndustrialGraphics.rod(body, at - Vector3(0.0, 0.0, 0.25), at + Vector3(0.0, 0.0, 0.245),
		0.106, 0.108, cloth, 16)
	IndustrialGraphics.rod(body, at + Vector3(0.0, 0.0, 0.244), at + Vector3(0.0, 0.0, 0.258),
		0.048, 0.046, paper, 12)
	IndustrialGraphics.rod(body, at + Vector3(0.0, 0.0, 0.258), at + Vector3(0.0, 0.0, 0.260),
		0.032, 0.032, empty, 12)
	IndustrialGraphics.box(body, at + Vector3(0.068, 0.041, 0.086), Vector3(0.07, 0.021, 0.28), cloth).rotation.z = -0.48
