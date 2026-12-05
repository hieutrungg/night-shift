class_name IndustrialLootArt
extends RefCounted
## Silhouettes and markings let players identify industrial loot in a flashlight beam.

enum Kind { IMPORTED, READER, SCALE, PARTS, FREIGHT, GUIDE, MOTOR, BOBBIN, FABRIC, VALVE, MALLET, FLASHLIGHT, REFLECTOR,
	BOARD, COIL, BALE, FUSE, METER, INSULATOR, CAPACITOR,
	TUNA, AMMONIA_VALVE, LOGGER, COMPRESSOR }


static func create(kind: Kind) -> Node3D:
	var anchor := Node3D.new()
	var dark := IndustrialGraphics.material(Color(0.12, 0.17, 0.17))
	var metal := IndustrialGraphics.textured_material(Color(0.41, 0.45, 0.43), IndustrialGraphics.Finish.METAL)
	metal.metallic = 0.3
	match kind:
		Kind.READER: _reader(anchor, dark)
		Kind.SCALE: _scale(anchor, dark, metal)
		Kind.PARTS: _parcel(anchor, Vector3(0.36, 0.24, 0.29), Color(0.25, 0.43, 0.37), false)
		Kind.FREIGHT: _parcel(anchor, Vector3(0.74, 0.52, 0.59), Color(0.55, 0.34, 0.17), true)
		Kind.GUIDE: _guide(anchor, dark, metal)
		Kind.MOTOR: _motor(anchor, dark, metal)
		Kind.BOBBIN: _bobbin(anchor, dark, metal)
		Kind.FABRIC: _fabric(anchor, dark)
		Kind.VALVE: _valve(anchor, dark, metal)
		Kind.MALLET: _mallet(anchor, dark, metal)
		Kind.FLASHLIGHT: _flashlight(anchor, dark, metal)
		Kind.REFLECTOR: _reflector(anchor, dark)
		Kind.BOARD: _board(anchor, dark, metal)
		Kind.COIL: _coil(anchor, dark)
		Kind.BALE: _bale(anchor, metal)
		Kind.FUSE: _fuse(anchor, metal)
		Kind.METER: _meter(anchor, dark)
		Kind.INSULATOR: _insulator(anchor, dark)
		Kind.CAPACITOR: _capacitor(anchor, dark, metal)
		Kind.TUNA: _tuna(anchor)
		Kind.AMMONIA_VALVE: _ammonia_valve(anchor, metal)
		Kind.LOGGER: _logger(anchor, dark)
		Kind.COMPRESSOR: _compressor(anchor, dark, metal)
	return anchor


## A ceramic cartridge fuse with brass end caps and a red rating band.
static func _fuse(anchor: Node3D, metal: StandardMaterial3D) -> void:
	var ceramic := IndustrialGraphics.material(Color("#e6dfcf"))
	ceramic.roughness = 0.3
	var brass := IndustrialGraphics.material(Color("#b08d3c"))
	brass.metallic = 0.7
	brass.roughness = 0.35
	var band := IndustrialGraphics.material(Color("#b8352a"))
	var axis := Vector3(0, 0.07, 0)
	IndustrialGraphics.rod(anchor, axis + Vector3.LEFT * 0.15, axis + Vector3.RIGHT * 0.15, 0.06, 0.06, ceramic, 16)
	IndustrialGraphics.rod(anchor, axis + Vector3.LEFT * 0.03, axis + Vector3.RIGHT * 0.03, 0.062, 0.062, band, 16)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, axis + Vector3.RIGHT * side * 0.15, axis + Vector3.RIGHT * side * 0.2,
			0.066, 0.066, brass, 16)
		IndustrialGraphics.box(anchor, axis + Vector3.RIGHT * side * 0.235, Vector3(0.05, 0.09, 0.02), metal)


## A square panel meter: dark case, pale dial, needle and two terminals.
static func _meter(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var dial := IndustrialGraphics.material(Color("#ece6d2"), 0.08)
	var needle := IndustrialGraphics.material(Color("#c23b2b"))
	var glass := IndustrialGraphics.material(Color("#9fb8bd"))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.25
	IndustrialGraphics.bezel(anchor, Vector3(0, 0.13, 0), Vector3(0.26, 0.26, 0.12), 0.02, dark)
	IndustrialGraphics.box(anchor, Vector3(0, 0.14, -0.061), Vector3(0.21, 0.19, 0.004), dial)
	for tick in 7:
		var angle := lerpf(-0.9, 0.9, tick / 6.0)
		var mark := IndustrialGraphics.box(anchor, Vector3(sin(angle) * 0.075, 0.1 + cos(angle) * 0.075, -0.064),
			Vector3(0.004, 0.018, 0.002), dark)
		mark.rotation.z = -angle
	var pointer := IndustrialGraphics.box(anchor, Vector3(0.025, 0.14, -0.066), Vector3(0.005, 0.085, 0.002), needle)
	pointer.rotation.z = -0.55
	IndustrialGraphics.box(anchor, Vector3(0, 0.14, -0.068), Vector3(0.21, 0.19, 0.002), glass)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, Vector3(side * 0.07, 0.06, 0.06), Vector3(side * 0.07, 0.06, 0.1),
			0.014, 0.014, dark, 8)


## A short string of porcelain insulator discs on a steel pin.
static func _insulator(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var porcelain := IndustrialGraphics.material(Color("#7d4a2d"))
	porcelain.roughness = 0.18
	var steel := IndustrialGraphics.material(Color("#7a7f80"))
	steel.metallic = 0.6
	IndustrialGraphics.rod(anchor, Vector3(0, 0.0, 0), Vector3(0, 0.44, 0), 0.018, 0.018, steel, 8)
	for disc in 4:
		var y := 0.07 + disc * 0.1
		IndustrialGraphics.rod(anchor, Vector3(0, y, 0), Vector3(0, y + 0.035, 0), 0.12, 0.06, porcelain, 20)
		IndustrialGraphics.rod(anchor, Vector3(0, y - 0.012, 0), Vector3(0, y, 0), 0.05, 0.11, porcelain, 20)
	IndustrialGraphics.rod(anchor, Vector3(0, 0.44, 0), Vector3(0, 0.5, 0), 0.03, 0.022, dark, 8)


## Bulky: a steel frame holding a row of oil-filled capacitor cans with bushings.
static func _capacitor(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var can := IndustrialGraphics.textured_material(Color("#7b8a86"), IndustrialGraphics.Finish.METAL)
	var bushing := IndustrialGraphics.material(Color("#8a5232"))
	bushing.roughness = 0.2
	var warning := IndustrialGraphics.material(Color("#d9b23a"), 0.15)
	IndustrialGraphics.box(anchor, Vector3(0, 0.035, 0), Vector3(0.84, 0.07, 0.5), dark)
	for index in 3:
		var x := -0.27 + index * 0.27
		IndustrialGraphics.bezel(anchor, Vector3(x, 0.32, 0), Vector3(0.22, 0.5, 0.36), 0.025, can)
		for z: float in [-0.08, 0.08]:
			IndustrialGraphics.rod(anchor, Vector3(x, 0.57, z), Vector3(x, 0.7, z), 0.035, 0.02, bushing, 10)
	for z: float in [-0.23, 0.23]:
		IndustrialGraphics.box(anchor, Vector3(0, 0.6, z), Vector3(0.84, 0.04, 0.04), metal)
	IndustrialGraphics.box(anchor, Vector3(0, 0.36, 0.182), Vector3(0.2, 0.12, 0.004), warning)



## A whole frozen tuna, frosted grey-blue, with a paper tag on the tail.
static func _tuna(anchor: Node3D) -> void:
	var frost := IndustrialGraphics.material(Color("#8da2ad"))
	frost.roughness = 0.85
	var back := IndustrialGraphics.material(Color("#33414c"))
	var fin := IndustrialGraphics.material(Color("#5f6f78"))
	fin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tag := IndustrialGraphics.material(Color("#e9e1c8"), 0.05)
	IndustrialGraphics.ellipsoid(anchor, Vector3(0, 0.1, 0), Vector3(0.62, 0.2, 0.2), frost)
	IndustrialGraphics.ellipsoid(anchor, Vector3(0, 0.15, 0), Vector3(0.56, 0.1, 0.16), back)
	IndustrialGraphics.ellipsoid(anchor, Vector3(-0.3, 0.1, 0), Vector3(0.14, 0.14, 0.15), frost)
	IndustrialGraphics.ellipsoid(anchor, Vector3(-0.33, 0.12, -0.06), Vector3(0.035, 0.035, 0.02), back)
	IndustrialGraphics.rod(anchor, Vector3(0.28, 0.1, 0), Vector3(0.36, 0.1, 0), 0.05, 0.025, frost, 8)
	for side: float in [-1.0, 1.0]:
		var tail := IndustrialGraphics.box(anchor, Vector3(0.42, 0.1 + side * 0.07, 0), Vector3(0.1, 0.13, 0.008), fin)
		tail.rotation.z = side * 0.55
	var dorsal := IndustrialGraphics.box(anchor, Vector3(-0.04, 0.24, 0), Vector3(0.12, 0.08, 0.006), fin)
	dorsal.rotation.z = -0.4
	IndustrialGraphics.box(anchor, Vector3(0.33, 0.1, 0.035), Vector3(0.06, 0.05, 0.004), tag)


## A brass stop valve with a red handwheel and a yellow NH3 tag.
static func _ammonia_valve(anchor: Node3D, metal: StandardMaterial3D) -> void:
	var brass := IndustrialGraphics.material(Color("#a98a45"))
	brass.metallic = 0.6
	brass.roughness = 0.35
	var wheel := IndustrialGraphics.material(Color("#b3302a"))
	var tag := IndustrialGraphics.material(Color("#e2c23a"), 0.1)
	IndustrialGraphics.rod(anchor, Vector3(-0.17, 0.08, 0), Vector3(0.17, 0.08, 0), 0.04, 0.04, metal, 12)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, Vector3(side * 0.17, 0.08, 0), Vector3(side * 0.2, 0.08, 0), 0.07, 0.07, brass, 12)
	IndustrialGraphics.ellipsoid(anchor, Vector3(0, 0.09, 0), Vector3(0.14, 0.14, 0.12), brass)
	IndustrialGraphics.rod(anchor, Vector3(0, 0.14, 0), Vector3(0, 0.27, 0), 0.025, 0.025, metal, 8)
	IndustrialGraphics.rod(anchor, Vector3(0, 0.26, 0), Vector3(0, 0.29, 0), 0.1, 0.1, wheel, 18)
	IndustrialGraphics.rod(anchor, Vector3(0, 0.255, 0), Vector3(0, 0.295, 0), 0.06, 0.06, metal, 12)
	var label := IndustrialGraphics.box(anchor, Vector3(0.05, 0.2, 0.05), Vector3(0.08, 0.05, 0.004), tag)
	label.rotation.y = -0.6


## A handheld temperature logger: white case, green readout, coiled probe lead.
static func _logger(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var shell := IndustrialGraphics.material(Color("#d9dcd6"))
	var screen := IndustrialGraphics.material(Color("#5fd48a"), 0.9)
	var probe := IndustrialGraphics.material(Color("#a8adb0"))
	probe.metallic = 0.7
	IndustrialGraphics.bezel(anchor, Vector3(0, 0.03, 0), Vector3(0.12, 0.05, 0.2), 0.015, shell)
	IndustrialGraphics.box(anchor, Vector3(0, 0.056, -0.03), Vector3(0.08, 0.004, 0.06), screen)
	for key in 3:
		IndustrialGraphics.box(anchor, Vector3(-0.03 + key * 0.03, 0.056, 0.04), Vector3(0.018, 0.006, 0.018), dark)
	for loop in 5:
		var at := Vector3(0.09, 0.02, -0.06 + loop * 0.03)
		IndustrialGraphics.rod(anchor, at, at + Vector3(0.03, 0.0, 0.015), 0.008, 0.008, dark, 6)
	IndustrialGraphics.rod(anchor, Vector3(0.12, 0.02, 0.1), Vector3(0.12, 0.02, 0.24), 0.006, 0.004, probe, 6)


## Bulky: a refrigeration compressor on a skid, with a receiver tank and gauges.
static func _compressor(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var body := IndustrialGraphics.textured_material(Color("#3d6f8c"), IndustrialGraphics.Finish.METAL)
	var tank := IndustrialGraphics.textured_material(Color("#9aa3a6"), IndustrialGraphics.Finish.METAL)
	var dial := IndustrialGraphics.material(Color("#ece6d2"), 0.08)
	var warning := IndustrialGraphics.material(Color("#d9b23a"), 0.15)
	IndustrialGraphics.box(anchor, Vector3(0, 0.04, 0), Vector3(0.9, 0.08, 0.52), dark)
	IndustrialGraphics.bezel(anchor, Vector3(-0.15, 0.3, 0), Vector3(0.46, 0.42, 0.4), 0.04, body)
	IndustrialGraphics.rod(anchor, Vector3(0.12, 0.26, 0), Vector3(0.4, 0.26, 0), 0.15, 0.15, tank, 18)
	IndustrialGraphics.rod(anchor, Vector3(-0.15, 0.51, 0), Vector3(-0.15, 0.6, 0), 0.07, 0.07, metal, 12)
	for index in 2:
		var at := Vector3(0.18 + index * 0.14, 0.45, -0.06)
		IndustrialGraphics.rod(anchor, Vector3(at.x, 0.41, at.z), at, 0.012, 0.012, metal, 6)
		IndustrialGraphics.rod(anchor, at + Vector3(0, 0, 0.0), at + Vector3(0, 0.0, -0.03), 0.045, 0.045, dial, 14)
	IndustrialGraphics.rod(anchor, Vector3(-0.15, 0.6, 0), Vector3(0.26, 0.6, 0), 0.025, 0.025, metal, 8)
	IndustrialGraphics.rod(anchor, Vector3(0.26, 0.6, 0), Vector3(0.26, 0.41, 0), 0.025, 0.025, metal, 8)
	IndustrialGraphics.box(anchor, Vector3(-0.15, 0.3, -0.202), Vector3(0.2, 0.12, 0.004), warning)


static func _board(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var pcb := IndustrialGraphics.material(Color("#2f6b45"))
	var trace := IndustrialGraphics.material(Color("#b99a4e"), 0.12)
	var led := IndustrialGraphics.material(Color("#e2553d"), 0.7)
	IndustrialGraphics.box(anchor, Vector3(0, 0.012, 0), Vector3(0.44, 0.016, 0.32), pcb)
	for row in 4:
		IndustrialGraphics.box(anchor, Vector3(0.02, 0.0215, -0.11 + row * 0.07), Vector3(0.34, 0.003, 0.008), trace)
	IndustrialGraphics.box(anchor, Vector3(-0.09, 0.034, 0.02), Vector3(0.12, 0.028, 0.12), dark)
	IndustrialGraphics.box(anchor, Vector3(0.12, 0.05, -0.06), Vector3(0.10, 0.06, 0.08), metal)
	for index in 3:
		IndustrialGraphics.rod(anchor, Vector3(0.06 + index * 0.05, 0.02, 0.10), Vector3(0.06 + index * 0.05, 0.07, 0.10),
			0.018, 0.018, dark, 8)
	IndustrialGraphics.box(anchor, Vector3(-0.19, 0.03, -0.12), Vector3(0.02, 0.02, 0.02), led)


static func _coil(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var copper := IndustrialGraphics.material(Color("#b86a35"))
	copper.metallic = 0.6
	copper.roughness = 0.45
	var spool := Vector3(0, 0.15, 0)
	IndustrialGraphics.rod(anchor, spool - Vector3.FORWARD * 0.16, spool + Vector3.FORWARD * 0.16, 0.13, 0.13, copper, 18)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, spool + Vector3.FORWARD * side * 0.16, spool + Vector3.FORWARD * side * 0.18,
			0.15, 0.15, dark, 18)
	IndustrialGraphics.rod(anchor, spool - Vector3.FORWARD * 0.2, spool + Vector3.FORWARD * 0.2, 0.04, 0.04, dark, 10)


static func _bale(anchor: Node3D, metal: StandardMaterial3D) -> void:
	var crushed := IndustrialGraphics.textured_material(Color("#6e6f68"), IndustrialGraphics.Finish.METAL)
	var rust := IndustrialGraphics.textured_material(Color("#7a4a2e"), IndustrialGraphics.Finish.METAL)
	var tag := IndustrialGraphics.material(Color("#d0a63f"), 0.2)
	var size := Vector3(0.82, 0.62, 0.62)
	IndustrialGraphics.box(anchor, Vector3(0, size.y * 0.5, 0), size, crushed)
	for layer in 4:
		var y := 0.08 + layer * 0.15
		var dent := IndustrialGraphics.box(anchor, Vector3(0.03 * (layer % 2), y, 0), Vector3(size.x + 0.02, 0.05, size.z + 0.02),
			rust if layer % 2 == 0 else crushed)
		dent.rotation.y = 0.03 * (1 - 2 * (layer % 2))
	for x: float in [-0.25, 0.25]:
		IndustrialGraphics.box(anchor, Vector3(x, size.y * 0.5, 0), Vector3(0.035, size.y + 0.02, size.z + 0.03), metal)
	IndustrialGraphics.box(anchor, Vector3(0, 0.42, size.z * 0.5 + 0.02), Vector3(0.16, 0.10, 0.006), tag)


static func _flashlight(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var anodized := IndustrialGraphics.material(Color("#996b30"))
	var lens := IndustrialGraphics.material(Color("#bbdded"), 0.5)
	IndustrialGraphics.rod(anchor, Vector3.ZERO, Vector3.FORWARD * 0.28, 0.045, 0.045, anodized, 12)
	for notch: int in 5:
		var at := Vector3.FORWARD * (0.022 + notch * 0.034)
		IndustrialGraphics.rod(anchor, at, at + Vector3.FORWARD * 0.014, 0.049, 0.049, dark, 12)
	IndustrialGraphics.rod(anchor, Vector3.FORWARD * 0.22, Vector3.FORWARD * 0.37, 0.051, 0.080, metal, 16)
	IndustrialGraphics.rod(anchor, Vector3.FORWARD * 0.368, Vector3.FORWARD * 0.375, 0.065, 0.065, lens, 16)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.045, -0.20), Vector3(0.044, 0.018, 0.030), dark)


static func _reflector(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var post := IndustrialGraphics.material(Color("#da781c"))
	var strip := IndustrialGraphics.material(Color("#e1edb0"), 0.65)
	IndustrialGraphics.bezel(anchor, Vector3(0.0, 0.031, 0.0), Vector3(0.22, 0.062, 0.22), 0.024, dark)
	IndustrialGraphics.rod(anchor, Vector3.UP * 0.06, Vector3.UP * 0.46, 0.042, 0.032, post, 8)
	for height: float in [0.27, 0.37]:
		IndustrialGraphics.rod(anchor, Vector3.UP * height, Vector3.UP * (height + 0.055), 0.041, 0.037, strip, 8)


static func _mallet(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var enamel := IndustrialGraphics.textured_material(Color("#b18a44"), IndustrialGraphics.Finish.METAL)
	var signal_lens := IndustrialGraphics.material(Color("#76bcac"), 0.52)
	IndustrialGraphics.rod(anchor, Vector3.ZERO, Vector3(0, 0.61, 0), 0.024, 0.039, metal, 10)
	IndustrialGraphics.rod(anchor, Vector3(0, 0.018, 0), Vector3(0, 0.255, 0), 0.040, 0.038, dark, 10)
	for index in 6:
		var height := 0.048 + index * 0.034
		IndustrialGraphics.rod(anchor, Vector3(0, height, 0), Vector3(0, height + 0.012, 0),
			0.042, 0.042, metal, 10)
	IndustrialGraphics.bezel(anchor, Vector3(0, 0.595, 0), Vector3(0.262, 0.163, 0.189), 0.032, enamel)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, Vector3(side * 0.105, 0.597, 0), Vector3(side * 0.181, 0.597, 0),
			0.071, 0.090, dark, 10)
		IndustrialGraphics.rod(anchor, Vector3(side * 0.181, 0.597, 0), Vector3(side * 0.215, 0.597, 0),
			0.091, 0.082, metal, 10)
		IndustrialGraphics.bezel(anchor, Vector3(0, 0.598, side * 0.097),
			Vector3(0.114, 0.040, 0.010), 0.011, signal_lens)


static func _valve(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var paint := IndustrialGraphics.textured_material(Color("#754d40"), IndustrialGraphics.Finish.METAL)
	var joint := Vector3(0.0, 0.184, 0.0)
	IndustrialGraphics.rod(anchor, joint - Vector3.RIGHT * 0.29, joint + Vector3.RIGHT * 0.29, 0.135, 0.135, paint, 14)
	IndustrialGraphics.ellipsoid(anchor, joint, Vector3(0.43, 0.37, 0.36), paint)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(anchor, joint + Vector3.RIGHT * side * 0.27,
			joint + Vector3.RIGHT * side * 0.325, 0.178, 0.178, metal, 14)
		IndustrialGraphics.rod(anchor, joint + Vector3.RIGHT * side * 0.325,
			joint + Vector3.RIGHT * side * 0.33, 0.122, 0.122, dark, 14)
	IndustrialGraphics.rod(anchor, joint, Vector3(0, 0.437, 0), 0.066, 0.036, metal)
	for index in 10:
		var angle := TAU * index / 10.0
		var next := TAU * (index + 1) / 10.0
		var a := Vector3(cos(angle) * 0.16, 0.445, sin(angle) * 0.16)
		var b := Vector3(cos(next) * 0.16, 0.445, sin(next) * 0.16)
		IndustrialGraphics.rod(anchor, a, b, 0.018, 0.018, paint, 8)
		if index % 2 == 0:
			IndustrialGraphics.rod(anchor, Vector3(0, 0.445, 0), a, 0.010, 0.010, metal, 6)


static func _reader(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var amber := IndustrialGraphics.material(Color(0.76, 0.46, 0.17))
	var lens := IndustrialGraphics.material(Color(0.35, 0.77, 0.61), 0.18)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.207, 0.02), Vector3(0.154, 0.086, 0.248), amber)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.208, 0.155), Vector3(0.141, 0.075, 0.036), dark)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.212, 0.175), Vector3(0.105, 0.021, 0.004), lens)
	IndustrialGraphics.rod(anchor, Vector3(0.0, 0.031, -0.036), Vector3(0.0, 0.178, 0.005),
		0.041, 0.038, dark, 8)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.079, 0.017), Vector3(0.063, 0.04, 0.034), amber)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.029, -0.035), Vector3(0.105, 0.057, 0.112), dark)


static func _scale(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var cyan := IndustrialGraphics.material(Color(0.34, 0.78, 0.71), 0.24)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.039, 0.0), Vector3(0.37, 0.066, 0.345), dark)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.091, -0.027), Vector3(0.325, 0.04, 0.235), metal)
	var console := IndustrialGraphics.box(anchor, Vector3(0.0, 0.079, 0.145),
		Vector3(0.235, 0.067, 0.099), dark)
	console.rotation.x = -0.22
	IndustrialGraphics.box(anchor, Vector3(-0.037, 0.111, 0.152), Vector3(0.11, 0.019, 0.043), cyan).rotation.x = -0.22
	IndustrialGraphics.box(anchor, Vector3(0.065, 0.109, 0.152), Vector3(0.036, 0.016, 0.035), metal)


static func _parcel(anchor: Node3D, size: Vector3, colour: Color, pallet: bool) -> void:
	var grain := IndustrialGraphics.textured_material(colour, IndustrialGraphics.Finish.WOOD)
	var strap := IndustrialGraphics.material(Color(0.14, 0.21, 0.20))
	var paper := IndustrialGraphics.material(Color(0.78, 0.67, 0.47))
	var base := 0.052 if pallet else 0.0
	IndustrialGraphics.box(anchor, Vector3(0.0, size.y * 0.5 + base, 0.0), size, grain)
	IndustrialGraphics.box(anchor, Vector3(0.0, size.y + base - 0.004, 0.0),
		Vector3(size.x + 0.014, 0.03, size.z + 0.012), grain)
	for side: float in [-1.0, 1.0]:
		var x := side * size.x * 0.327
		IndustrialGraphics.box(anchor, Vector3(x, size.y + base + 0.014, 0.0), Vector3(0.033, 0.009, size.z + 0.013), strap)
		IndustrialGraphics.box(anchor, Vector3(x, size.y * 0.5 + base, size.z * 0.5 + 0.003),
			Vector3(0.033, size.y, 0.008), strap)
		if pallet:
			IndustrialGraphics.box(anchor, Vector3(side * size.x * 0.36, 0.026, 0.0),
				Vector3(0.093, 0.052, size.z + 0.01), grain)
	IndustrialGraphics.box(anchor, Vector3(-0.015, size.y * 0.66 + base, size.z * 0.5 + 0.005),
		Vector3(size.x * 0.36, size.y * 0.23, 0.006), paper)
	for index in 5:
		IndustrialGraphics.box(anchor, Vector3((index - 2.6) * size.x * 0.043, size.y * 0.66 + base, size.z * 0.5 + 0.01),
			Vector3(0.008, size.y * 0.135, 0.005), strap)
	if pallet:
		_finish_freight(anchor, size, base, strap)


static func _finish_freight(anchor: Node3D, size: Vector3, base: float, strap: StandardMaterial3D) -> void:
	var bracket := IndustrialGraphics.textured_material(Color("#5b5b49"), IndustrialGraphics.Finish.METAL)
	var seams := IndustrialGraphics.material(Color("#68513a"))
	for side: float in [-1.0, 1.0]:
		for offset: float in [-0.33, 0.33]:
			IndustrialGraphics.box(anchor, Vector3(side * size.x * 0.465, base + size.y * (0.5 + offset), size.z * 0.5 + 0.004),
				Vector3(0.035, 0.092, 0.007), bracket)
		IndustrialGraphics.box(anchor, Vector3(0.0, base + size.y + 0.013, side * size.z * 0.165),
			Vector3(size.x - 0.022, 0.004, 0.008), seams)
	IndustrialGraphics.bezel(anchor, Vector3(0.0, base + size.y * 0.32, size.z * 0.5 + 0.003),
		Vector3(0.14, 0.046, 0.01), 0.014, bracket)
	IndustrialGraphics.box(anchor, Vector3(0.0, base + size.y * 0.32, size.z * 0.5 + 0.009),
		Vector3(0.112, 0.019, 0.003), strap)


static func _guide(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var red := IndustrialGraphics.material(Color(0.52, 0.26, 0.23))
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.028, 0.0), Vector3(0.295, 0.056, 0.36), red)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.053, 0.0), Vector3(0.259, 0.023, 0.318), dark)
	for index in 3:
		var x := (index - 1.0) * 0.078
		var z := 0.091 - index * 0.046
		IndustrialGraphics.box(anchor, Vector3(x, 0.075, -0.04), Vector3(0.048, 0.025, 0.211), metal)
		IndustrialGraphics.box(anchor, Vector3(x + 0.019, 0.088, z), Vector3(0.028, 0.034, 0.116), metal)
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.073, 0.182), Vector3(0.09, 0.023, 0.012), metal)


static func _motor(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var green := IndustrialGraphics.material(Color(0.25, 0.38, 0.35))
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.022, 0.0), Vector3(0.262, 0.044, 0.249), dark)
	IndustrialGraphics.rod(anchor, Vector3(-0.144, 0.113, 0.0), Vector3(0.123, 0.113, 0.0), 0.088, 0.098, green, 14)
	for index in 4:
		var x := -0.083 + index * 0.05
		IndustrialGraphics.rod(anchor, Vector3(x, 0.113, 0.0), Vector3(x + 0.015, 0.113, 0.0), 0.101, 0.101, green, 14)
	IndustrialGraphics.rod(anchor, Vector3(0.12, 0.113, 0.0), Vector3(0.21, 0.113, 0.0), 0.024, 0.025, metal)
	IndustrialGraphics.rod(anchor, Vector3(0.16, 0.113, 0.0), Vector3(0.181, 0.113, 0.0), 0.062, 0.057, metal)
	IndustrialGraphics.box(anchor, Vector3(-0.049, 0.207, 0.005), Vector3(0.103, 0.043, 0.108), dark)


static func _bobbin(anchor: Node3D, dark: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	var thread := IndustrialGraphics.textured_material(Color(0.73, 0.51, 0.27), IndustrialGraphics.Finish.TEXTILE)
	IndustrialGraphics.rod(anchor, Vector3.ZERO, Vector3(0.0, 0.035, 0.0), 0.133, 0.133, dark, 16)
	IndustrialGraphics.rod(anchor, Vector3.ZERO + Vector3.UP * 0.034, Vector3.UP * 0.060, 0.117, 0.117, metal, 16)
	IndustrialGraphics.rod(anchor, Vector3.UP * 0.060, Vector3.UP * 0.123, 0.080, 0.08, thread, 16)
	IndustrialGraphics.rod(anchor, Vector3.UP * 0.12, Vector3.UP * 0.13, 0.119, 0.117, metal, 16)
	IndustrialGraphics.rod(anchor, Vector3.UP * 0.129, Vector3.UP * 0.134, 0.036, 0.036, dark)
	IndustrialGraphics.box(anchor, Vector3(0.137, 0.067, 0.023), Vector3(0.058, 0.05, 0.045), metal)


static func _fabric(anchor: Node3D, dark: StandardMaterial3D) -> void:
	var wood := IndustrialGraphics.textured_material(Color(0.56, 0.42, 0.31), IndustrialGraphics.Finish.WOOD)
	var lining := IndustrialGraphics.material(Color(0.21, 0.31, 0.34))
	var cloth := IndustrialGraphics.textured_material(Color(0.45, 0.57, 0.58), IndustrialGraphics.Finish.TEXTILE)
	var tape := IndustrialGraphics.material(Color("#9a815d"))
	IndustrialGraphics.box(anchor, Vector3(0.0, 0.036, 0.0), Vector3(0.73, 0.072, 0.37), wood)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(anchor, Vector3(side * 0.352, 0.142, 0.0), Vector3(0.026, 0.243, 0.37), wood)
		IndustrialGraphics.box(anchor, Vector3(0.0, 0.133, side * 0.173), Vector3(0.73, 0.213, 0.027), wood)
		IndustrialGraphics.box(anchor, Vector3(side * 0.22, 0.127, 0.19), Vector3(0.047, 0.214, 0.017), lining)
		IndustrialGraphics.box(anchor, Vector3(0, 0.089, side * 0.186), Vector3(0.69, 0.02, 0.008), tape)
		for offset: float in [-0.313, 0.313]:
			IndustrialGraphics.box(anchor, Vector3(offset, 0.197, side * 0.186),
				Vector3(0.037, 0.056, 0.006), tape)
	for index in 3:
		var x := (index - 1.0) * 0.193
		var y := 0.238 + (index % 2) * 0.018
		IndustrialGraphics.rod(anchor, Vector3(x, y, -0.124), Vector3(x, y, 0.146),
			0.081, 0.081, cloth if index != 1 else lining, 16)
		IndustrialGraphics.rod(anchor, Vector3(x, y, 0.145), Vector3(x, y, 0.157), 0.027, 0.027, dark)
		IndustrialGraphics.box(anchor, Vector3(x + 0.034, y + 0.059, 0.02), Vector3(0.069, 0.029, 0.13), cloth).rotation.z = -0.49
