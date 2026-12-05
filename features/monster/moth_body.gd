class_name MothBody
extends Node3D
## The lamp moth's visible body, built from primitives: a furred thorax, a long
## ringed abdomen, two pairs of dusty wings with eye spots, and six thin legs
## that hang under it. Model space: it faces -Z, its right wing is on +X.

const WING_DUST: Color = Color("#6e6352")
const WING_BAND: Color = Color("#3a332b")
const WING_VEIN: Color = Color("#2f2a24")
const FUR: Color = Color("#7a6f5f")
const COLLAR: Color = Color("#a89c86")
const FUR_DARK: Color = Color("#4d4439")
const CHITIN: Color = Color("#1e1b18")
const RING_DARK: Color = Color("#171412")
const RING_PALE: Color = Color("#c9bea6")
const SPOT_CALM: Color = Color("#3b2a1e")
const SPOT_ALERT: Color = Color("#ff7a1f")
## Everything is built at moth proportions, then scaled up to a 2.6 m wingspan.
const BODY_SCALE: float = 1.2
## Fore- and hind-wing outlines of the right side, root first (x out, z back).
const FORE_WING: PackedVector2Array = [
	Vector2(0.0, 0.0), Vector2(0.2, -0.2), Vector2(0.6, -0.33), Vector2(0.98, -0.32),
	Vector2(1.12, -0.16), Vector2(1.06, 0.06), Vector2(0.76, 0.2), Vector2(0.34, 0.2),
]
const HIND_WING: PackedVector2Array = [
	Vector2(0.0, 0.08), Vector2(0.36, 0.14), Vector2(0.74, 0.3), Vector2(0.84, 0.54),
	Vector2(0.62, 0.74), Vector2(0.28, 0.66), Vector2(0.06, 0.36),
]
const FORE_SPOT: Vector2 = Vector2(0.66, -0.06)
const HIND_SPOT: Vector2 = Vector2(0.48, 0.42)
const LEG_ROOTS: Array[Vector3] = [
	Vector3(0.09, -0.11, -0.12), Vector3(0.1, -0.12, 0.0), Vector3(0.09, -0.11, 0.12),
]

## Pose inputs set by the owner before `pose()`: wing opening (0 folded over
## the back, 1 spread flat), wingbeats per second, beat size, eye-spot glow
## and how far the legs reach up (1 when it clings to the ceiling).
var spread: float = 0.0
var flap_rate: float = 0.0
var flap_size: float = 0.0
var glow: float = 0.0
var cling: float = 0.0

var _wings: Dictionary[float, Node3D] = {}
var _legs: Array[Node3D] = []
var _spots: StandardMaterial3D


func _ready() -> void:
	scale = Vector3.ONE * BODY_SCALE
	var fur := IndustrialGraphics.textured_material(FUR, IndustrialGraphics.Finish.TEXTILE)
	var chitin := IndustrialGraphics.material(CHITIN)
	chitin.roughness = 0.35
	_spots = IndustrialGraphics.material(SPOT_CALM)
	_spots.emission_enabled = true
	_build_trunk(fur, chitin)
	var dust := IndustrialGraphics.textured_material(WING_DUST, IndustrialGraphics.Finish.TEXTILE)
	dust.cull_mode = BaseMaterial3D.CULL_DISABLED
	dust.roughness = 1.0
	var vein := IndustrialGraphics.material(WING_VEIN)
	vein.cull_mode = BaseMaterial3D.CULL_DISABLED
	var band := IndustrialGraphics.textured_material(WING_BAND, IndustrialGraphics.Finish.TEXTILE)
	band.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		_wings[side] = _build_wing(side, dust, vein, band)
		for root in LEG_ROOTS:
			_legs.append(_build_leg(Vector3(root.x * side, root.y, root.z), side, chitin))
	pose(0.0)


func pose(elapsed: float) -> void:
	var beat := sin(elapsed * TAU * flap_rate) * flap_size
	# Folded wings slope down over the back like a roof; spread wings lie flat.
	# When it locks on, the wings rise into a V that shows the eye spots.
	var lift := lerpf(-1.15, 0.05, spread) + glow * 0.5 + beat
	for side: float in _wings:
		var wing := _wings[side]
		wing.rotation = Vector3(0.0, side * lerpf(0.55, 0.0, spread), side * lift)
	for index in _legs.size():
		var twitch := sin(elapsed * 7.0 + index * 1.7) * 0.08 * (1.0 - cling)
		_legs[index].rotation.x = lerpf(0.25, -2.6, cling) + twitch
	_spots.albedo_color = SPOT_CALM.lerp(SPOT_ALERT, glow)
	_spots.emission = _spots.albedo_color
	_spots.emission_energy_multiplier = lerpf(0.05, 2.4, glow)


func _build_trunk(fur: StandardMaterial3D, chitin: StandardMaterial3D) -> void:
	var collar := IndustrialGraphics.textured_material(COLLAR, IndustrialGraphics.Finish.TEXTILE)
	var dark_fur := IndustrialGraphics.textured_material(FUR_DARK, IndustrialGraphics.Finish.TEXTILE)
	IndustrialGraphics.ellipsoid(self, Vector3(0, 0, -0.05), Vector3(0.34, 0.31, 0.42), fur)
	# A shaggy pale collar behind the head hides where the wings join.
	IndustrialGraphics.ellipsoid(self, Vector3(0, 0.03, -0.2), Vector3(0.36, 0.3, 0.16), collar)
	# The fat, ringed abdomen hangs back and down, segment by segment.
	for ring in 7:
		var t := float(ring) / 6.0
		var width := lerpf(0.3, 0.1, t * t)
		IndustrialGraphics.ellipsoid(self, Vector3(0, -0.05 - t * 0.2, 0.2 + ring * 0.09),
			Vector3(width, width * 0.9, 0.15), fur if ring % 2 == 0 else dark_fur)
	var head := Vector3(0, -0.02, -0.33)
	IndustrialGraphics.ellipsoid(self, head, Vector3(0.18, 0.16, 0.13), fur)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.ellipsoid(self, head + Vector3(side * 0.085, 0.0, -0.03), Vector3(0.11, 0.12, 0.1), chitin)
		# Broad feathered antennae fan up and out over the head.
		var base := head + Vector3(side * 0.05, 0.06, -0.05)
		var tip := base + Vector3(side * 0.2, 0.3, -0.06)
		IndustrialGraphics.rod(self, base, tip, 0.012, 0.006, chitin, 5)
		for barb in 9:
			var along := base.lerp(tip, 0.12 + barb * 0.1)
			var reach := 0.07 * sin(PI * (0.12 + barb * 0.1))
			for fan: float in [-1.0, 1.0]:
				IndustrialGraphics.rod(self, along, along + Vector3(side * reach * 0.4, -0.01, fan * reach), 0.005, 0.002, collar, 3)
	# A coiled proboscis under the head: small, but it reads at close range.
	IndustrialGraphics.rod(self, head + Vector3(0, -0.07, -0.04), head + Vector3(0, -0.16, -0.02), 0.012, 0.006, chitin, 5)


func _build_wing(side: float, dust: StandardMaterial3D, vein: StandardMaterial3D,
		band: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.12, 0.07, -0.08)
	add_child(pivot)
	_wing_sheet(pivot, FORE_WING, side, dust, 0.0)
	_wing_sheet(pivot, HIND_WING, side, dust, -0.004)
	# A dark band near the outer edge, shrunk from the same outline.
	var edge := PackedVector2Array()
	for point in FORE_WING:
		edge.append(point * 0.84 + Vector2(0.17, -0.01))
	_wing_sheet(pivot, edge, side, band, 0.002)
	var inner := PackedVector2Array()
	for point in FORE_WING:
		inner.append(point * 0.8)
	_wing_sheet(pivot, inner, side, dust, 0.003)
	# Dark veins fan out from the root so the wing reads in a flashlight beam.
	for index in range(2, FORE_WING.size() - 1):
		var end := FORE_WING[index] * 0.9
		IndustrialGraphics.rod(pivot, Vector3.ZERO, Vector3(end.x * side, 0.005, end.y), 0.007, 0.003, vein, 4)
	for spot: Vector2 in [FORE_SPOT, HIND_SPOT]:
		_eye_spot(pivot, Vector3(spot.x * side, 0.0, spot.y))
	return pivot


## Concentric rings: only the centre glows when it locks on to a light.
func _eye_spot(parent: Node3D, at: Vector3) -> void:
	var dark := IndustrialGraphics.material(RING_DARK)
	var pale := IndustrialGraphics.material(RING_PALE)
	for ring: Array in [[0.13, dark, 0.004], [0.095, pale, 0.006], [0.06, _spots, 0.008]]:
		var radius: float = ring[0]
		var surface: StandardMaterial3D = ring[1]
		var height: float = ring[2]
		var disc := IndustrialGraphics.rod(parent, at + Vector3.DOWN * height, at + Vector3.UP * height, radius, radius,
			surface, 18)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _wing_sheet(parent: Node3D, outline: PackedVector2Array, side: float, surface: StandardMaterial3D,
		height: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_normal(Vector3.UP)
	var root := outline[0]
	for index in range(1, outline.size() - 1):
		for point: Vector2 in [root, outline[index], outline[index + 1]]:
			mesh.set_uv(point)
			mesh.add_vertex(Vector3(point.x * side, height, point.y))
	mesh.set_material(surface)
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh.commit()
	parent.add_child(sheet)


## Two thin segments that hang below the thorax; the hip turns the whole leg.
func _build_leg(root: Vector3, side: float, chitin: StandardMaterial3D) -> Node3D:
	var hip := Node3D.new()
	hip.position = root
	add_child(hip)
	var knee := Vector3(side * 0.17, -0.12, -0.04)
	var foot := knee + Vector3(side * 0.03, -0.26, 0.07)
	IndustrialGraphics.rod(hip, Vector3.ZERO, knee, 0.024, 0.018, chitin, 6)
	IndustrialGraphics.rod(hip, knee, foot, 0.017, 0.006, chitin, 6)
	return hip
