class_name MothBody
extends Node3D
## The lamp moth's visible body: The Watt Institution's scan of a death's-head
## hawk moth (CC BY), scaled up. The scan rests with its wings folded, so it is
## cut once into a body and two wings that hinge along the body to beat.
## Model space: it faces -Z, its right wing is on +X. It carries a burnt body
## by the neck, which wakes when the moth has seen a light.

const MODEL: PackedScene = preload("res://assets/models/deaths_head_moth/deaths_head_moth.glb")
## Head to wing tips, in metres.
const LENGTH: float = 1.7
## The scan lies head towards -X; this turns the head to -Z.
const FACING_TURN: float = -PI * 0.5
## Share of the length on each side of the midline that stays with the body.
const BODY_HALF_WIDTH: float = 0.06
## The head and thorax at the front never move with the wings.
const FRONT_SHARE: float = 0.22
const GLOW_COLOR: Color = Color("#c8401c")
const GLOW_ENERGY: float = 0.09
const WING_TINT: Color = Color(0.30, 0.26, 0.24)
## Where the neck of the carried body hangs, and from there to its hips.
const GRIP: Vector3 = Vector3(0.0, -0.31, -0.36)
const NECK_TO_HIPS: float = 0.60
## How far the folded wings sweep forward and out when it spreads them.
const SWEEP: float = 1.25

## Pose inputs set by the owner before `pose()`: wing opening (0 folded over
## the back, 1 spread), wingbeats per second, beat size, glow and how far it
## has rolled over to cling to the ceiling (1 upside down).
var spread: float = 0.0
var flap_rate: float = 0.0
var flap_size: float = 0.0
var glow: float = 0.0
var cling: float = 0.0
## The carried body: how far it trails behind in radians, and how awake it is (0 limp).
var trail: float = 0.0
var wake: float = 0.0

## Body, left wing and right wing meshes, cut once and shared by every moth.
static var _parts: Array[ArrayMesh] = []
static var _hinge: Vector3

var _roll: Node3D
## Per side: the flap joint along the body and the sweep joint at the shoulder.
var _flaps: Dictionary[float, Node3D] = {}
var _sweeps: Dictionary[float, Node3D] = {}
var _skin: StandardMaterial3D
var _carried: FleshFigure


func _ready() -> void:
	if _parts.is_empty():
		_cut_scan()
	_roll = Node3D.new()
	add_child(_roll)
	_skin = (_parts[0].surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_skin.albedo_color = WING_TINT
	_skin.emission_enabled = true
	_skin.emission = GLOW_COLOR
	_skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_skin.emission_texture = _skin.albedo_texture
	_add_part(_roll, _parts[0], Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var flap := Node3D.new()
		flap.position = Vector3(side * _hinge.x, _hinge.y, _hinge.z)
		_roll.add_child(flap)
		var sweep := Node3D.new()
		flap.add_child(sweep)
		_add_part(sweep, _parts[1 if side < 0.0 else 2], -flap.position)
		_flaps[side] = flap
		_sweeps[side] = sweep
	_carried = _new_carried()
	add_child(_carried)
	pose(0.0)


func pose(elapsed: float) -> void:
	var beat := sin(elapsed * TAU * flap_rate) * flap_size * 0.7
	# Folded wings lie swept back along the body; spreading swings them
	# forward and out from the shoulder, and the beat flaps them up and down.
	var open := clampf(spread + glow * 0.3, 0.0, 1.0)
	for side: float in _flaps:
		_sweeps[side].rotation.y = side * open * SWEEP
		_flaps[side].rotation.z = side * (beat + glow * 0.2)
	_roll.rotation.z = cling * PI
	_skin.emission_energy_multiplier = glow * GLOW_ENERGY
	_pose_carried(elapsed)


func _new_carried() -> FleshFigure:
	var figure := FleshFigure.new()
	figure.skin = "scarred_skin"
	figure.face = "face_drowned"
	figure.tint = Color(0.34, 0.29, 0.27)
	figure.size = 0.92
	figure.thinness = 1.25
	figure.arm_stretch = 1.35
	figure.finger_stretch = 1.6
	figure.neck_stretch = 1.6
	figure.jaw_drop = 0.05
	return figure


## Limp limbs swing with the wings; awake, the head snaps up and the arms reach.
func _pose_carried(elapsed: float) -> void:
	var swing := sin(elapsed * 2.1) * 0.08
	var lie := Basis(Vector3.RIGHT, -trail) * Basis(Vector3.BACK, swing)
	_carried.stand(GRIP - lie.y * NECK_TO_HIPS, lie)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var drift := sin(elapsed * 1.7 + side) * 0.12
		var hang := lie * Vector3(side * 0.10, -1.0, drift)
		var leg := FleshFigure.leg(side)
		_carried.aim(leg[0], leg[1], hang)
		_carried.aim(leg[1], leg[2], lie * Vector3(0.0, -1.0, 0.35 + drift))
		_carried.aim(leg[2], leg[3], lie * Vector3(0.0, -1.0, -0.4))
		var reach := Vector3(side * 0.35, -0.35, -1.0) + Vector3.UP * sin(elapsed * 13.0 + side) * 0.06
		var stretch := hang.lerp(reach, wake)
		var arm := FleshFigure.arm(side)
		_carried.aim(arm[0], arm[1], stretch)
		_carried.aim(arm[1], arm[2], stretch + Vector3(-side * 0.15, 0.1, -0.1) * wake)
	_carried.turn("Head", Vector3.RIGHT, lerpf(-0.9, trail + 0.15, wake))
	_carried.turn("Head", Vector3.BACK, lerpf(0.7, 0.35, wake))


func _add_part(parent: Node3D, mesh: ArrayMesh, offset: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = offset
	part.material_override = _skin
	parent.add_child(part)


## Turns, scales and centres the scan, then sorts its triangles into body and
## wings by which side of the midline they lie on.
static func _cut_scan() -> void:
	var scan := MODEL.instantiate() as Node3D
	var turn := Basis(Vector3.UP, FACING_TURN)
	var box := Transform3D(turn, Vector3.ZERO) * ModelBounds.local_aabb(scan)
	var size := LENGTH / box.size.z
	var frame := Transform3D(turn.scaled(Vector3.ONE * size), -box.get_center() * size)
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var material: Material = null
	for node in scan.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var place := frame * ModelBounds.relative_transform(scan, mesh_node)
		for surface in mesh_node.mesh.get_surface_count():
			if material == null:
				material = mesh_node.mesh.surface_get_material(surface)
			_unroll(mesh_node.mesh.surface_get_arrays(surface), place, corners, normals, uvs)
	scan.free()
	var half := BODY_HALF_WIDTH * LENGTH
	var front := -LENGTH * 0.5 + FRONT_SHARE * LENGTH
	var sides := PackedByteArray()
	sides.resize(corners.size() / 3)
	for triangle in sides.size():
		var mid := (corners[triangle * 3] + corners[triangle * 3 + 1] + corners[triangle * 3 + 2]) / 3.0
		if mid.z > front and absf(mid.x) > half:
			sides[triangle] = 1 if mid.x < 0.0 else 2
	_parts.clear()
	for part in 3:
		_parts.append(_part_mesh(part, sides, corners, normals, uvs, material))
	var body := _parts[0].get_aabb()
	_hinge = Vector3(half, body.get_center().y, front)


## Appends one surface's triangles, placed in moth space, corner by corner.
static func _unroll(arrays: Array, place: Transform3D, corners: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var surface_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var surface_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		indices.resize(vertices.size())
		for index in vertices.size():
			indices[index] = index
	var turn := place.basis.orthonormalized()
	for index in indices:
		corners.append(place * vertices[index])
		normals.append((turn * surface_normals[index]).normalized() if index < surface_normals.size() else Vector3.UP)
		uvs.append(surface_uvs[index] if index < surface_uvs.size() else Vector2.ZERO)


static func _part_mesh(part: int, sides: PackedByteArray, corners: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, material: Material) -> ArrayMesh:
	var part_corners := PackedVector3Array()
	var part_normals := PackedVector3Array()
	var part_uvs := PackedVector2Array()
	for triangle in sides.size():
		if sides[triangle] != part:
			continue
		for corner in range(triangle * 3, triangle * 3 + 3):
			part_corners.append(corners[corner])
			part_normals.append(normals[corner])
			part_uvs.append(uvs[corner])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = part_corners
	arrays[Mesh.ARRAY_NORMAL] = part_normals
	arrays[Mesh.ARRAY_TEX_UV] = part_uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh
