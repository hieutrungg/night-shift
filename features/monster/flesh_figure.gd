class_name FleshFigure
extends Node3D
## A human body for the threats and the crew: the Quaternius base character (CC0),
## thinned or padded, stretched and re-skinned once, then posed by code each frame.
## Figure space: it faces -Z and its left hand is on -X. Set the public
## variables before adding it to the tree.

const MODEL: PackedScene = preload("res://assets/models/quaternius_ubc/Superhero_Male_FullBody.gltf")
const SHADER: Shader = preload("res://features/monster/flesh.gdshader")
const BODY_MESH: String = "SuperHero_Male"
const LEFT: float = -1.0
const RIGHT: float = 1.0
const FINGERS: PackedStringArray = ["index", "middle", "ring", "pinky", "thumb"]
## How far the skin sinks towards the bones, in metres; hands and head keep theirs.
const SUNKEN: Dictionary[String, float] = {
	"spine_01": 0.045, "spine_02": 0.032, "spine_03": 0.024, "pelvis": 0.03,
	"clavicle": 0.02, "neck": 0.014, "upperarm": 0.021, "lowerarm": 0.013,
	"thigh": 0.034, "calf": 0.019, "foot": 0.006,
}
## Rounds of evening out that hide the muscles under cloth.
const DRAPE_ROUNDS: int = 14
## Evening out also shrinks; the cloth is let out again by this many metres.
const DRAPE_SLACK: float = 0.016
## Parts a coverall leaves in their own shape.
const UNDRAPED: PackedStringArray = ["hand", "index", "middle", "ring", "pinky", "thumb", "Head", "foot", "ball"]
const SWOLLEN: PackedStringArray = ["spine_03", "clavicle", "upperarm", "lowerarm"]
## Rest-pose height of the middle of a hump and how far up and down it reaches.
const HUMP_HEIGHT: float = 1.42
const HUMP_REACH: float = 0.24
## Rest-pose heights of the eyes and the chin, where a stretched jaw starts and ends.
const EYE_LINE: float = 1.70
const CHIN_LINE: float = 1.57
## The face pictures laid over the head: centre height, width and height, in metres.
const FACE_CENTRE: float = 1.678
const FACE_SIZE: Vector2 = Vector2(0.21, 0.20)
## Share of a step in which the limb is off the floor.
const SWING_SHARE: float = 0.4
## How much closer together the shoulders of a second pair of arms sit.
const EXTRA_SHOULDER: float = 0.55
## Where the torn edge of a second pair of arms is drawn in to, deep inside the body
## that wears it, in the rest pose; and the arm weight from which skin stays outside.
const EXTRA_ROOT: Vector3 = Vector3(0.03, 1.38, -0.03)
const EXTRA_ROOT_SHARE: float = 0.95

## Finished meshes by shape, because sinking the flesh of one takes a tenth of a second.
static var _meshes: Dictionary[String, ArrayMesh] = {}

## Ids in IndustrialGraphics.SURFACE_DIR; `face` may stay empty.
var skin: String = ""
var face: String = ""
var tint: Color = Color.WHITE
var roughness: float = 0.6
## Fresh blood running over the skin, 0 to 1.
var blood: float = 0.0
var size: float = 1.0
## Below zero the skin is padded out instead, like loose clothing.
var thinness: float = 1.0
## Paints boots, gloves and reflective bands over the skin, which is then cloth.
var workwear: bool = false
## Metres the chest, shoulders and arms bulge out instead of sinking in; the rest stays thin.
var swelling: float = 0.0
## Metres the upper back is pushed out into a hump.
var hump: float = 0.0
var arm_stretch: float = 1.0
var leg_stretch: float = 1.0
var finger_stretch: float = 1.0
var neck_stretch: float = 1.0
## Metres the chin is pulled down, taking the open mouth with it.
var jaw_drop: float = 0.0
## Keeps only the arms, for bodies that need a second pair.
var only_arms: bool = false
var headless: bool = false

var _model: Node3D
var _skeleton: Skeleton3D
var _pelvis_rest: Vector3


func _init() -> void:
	name = "Figure"


func _ready() -> void:
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	_skeleton = _model.find_child("Skeleton3D") as Skeleton3D
	_stretch_bones()
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if String(part.name) == BODY_MESH:
			var shape := str([thinness, swelling, hump, jaw_drop, only_arms, workwear])
			if not _meshes.has(shape):
				_meshes[shape] = _starved_mesh(part)
			part.mesh = _meshes[shape]
			part.material_override = _skin_material()
		else:
			part.hide()
	_pelvis_rest = _skeleton_in_model() * _skeleton.get_bone_global_rest(_bone("pelvis")).origin
	stand(Vector3(0.0, _pelvis_rest.y * size, 0.0))


## Joints from the shoulder to the knuckles.
static func arm(side: float) -> PackedStringArray:
	var end := "_l" if side < 0.0 else "_r"
	return PackedStringArray(["upperarm" + end, "lowerarm" + end, "hand" + end, "middle_01" + end])


## Joints from the hip to the ball of the foot.
static func leg(side: float) -> PackedStringArray:
	var end := "_l" if side < 0.0 else "_r"
	return PackedStringArray(["thigh" + end, "calf" + end, "foot" + end, "ball" + end])


## Clears the last pose and puts the pelvis at `at`, turned by `turn`.
func stand(at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	_skeleton.reset_bone_poses()
	_model.basis = turn * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * size)
	_model.position = at - _model.basis * _pelvis_rest


## Puts a hand or foot at `target` by bending the joint halfway towards `bend`.
func plant(limb: PackedStringArray, target: Vector3, bend: Vector3) -> void:
	var upper := limb[0]
	var lower := limb[1]
	var tip := limb[2]
	var from := joint(upper)
	var first := from.distance_to(joint(lower))
	var second := joint(lower).distance_to(joint(tip))
	var reach := target - from
	var length := clampf(reach.length(), absf(first - second) + 0.01, first + second - 0.005)
	var along := reach.normalized()
	var out := (bend - along * bend.dot(along)).normalized()
	var share := clampf((first * first + length * length - second * second) / (2.0 * first * length), -1.0, 1.0)
	var middle := from + along * first * share + out * first * sqrt(1.0 - share * share)
	aim(upper, lower, middle - from)
	aim(lower, tip, from + along * length - middle)


## Rotates `bone` so the line from it to `child` points along `direction`.
func aim(bone_name: String, child_name: String, direction: Vector3) -> void:
	var bone := _bone(bone_name)
	var current := (joint(child_name) - joint(bone_name)).normalized()
	var target := direction.normalized()
	if current.is_equal_approx(-target):
		return
	_rotate_bone(bone, Quaternion(current, target))


## Turns `bone` around an axis of figure space.
func turn(bone_name: String, axis: Vector3, angle: float) -> void:
	if not is_zero_approx(angle):
		_rotate_bone(_bone(bone_name), Quaternion(axis.normalized(), angle))


## Bends every finger of one hand towards `axis`; negative angles open it.
func curl(side: float, axis: Vector3, angle: float) -> void:
	var suffix := "_l" if side < 0.0 else "_r"
	for finger in FINGERS:
		for part: String in ["_01", "_02"]:
			turn(finger + part + suffix, axis, angle)


func joint(bone_name: String) -> Vector3:
	return _skeleton_in_figure() * _skeleton.get_bone_global_pose(_bone(bone_name)).origin


## A node that follows `bone_name`, in metres of the unscaled body.
func attach(bone_name: String) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	_skeleton.add_child(attachment)
	return attachment


## How `bone_name` is turned in the rest pose, for things built upright and then attached.
func rest_basis(bone_name: String) -> Basis:
	return _skeleton.get_bone_global_rest(_bone(bone_name)).basis.orthonormalized()


## Where a walking limb is in its step: x is metres ahead of its place, y the lift.
static func step(cycle: float, stride: float, lift: float) -> Vector2:
	var moment := fposmod(cycle, 1.0)
	if moment < SWING_SHARE:
		var swing := moment / SWING_SHARE
		return Vector2(lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, swing)) * stride, sin(swing * PI) * lift)
	return Vector2(lerpf(0.5, -0.5, (moment - SWING_SHARE) / (1.0 - SWING_SHARE)) * stride, 0.0)


func _bone(bone_name: String) -> int:
	return _skeleton.find_bone(bone_name)


## `rotation` is in figure space.
func _rotate_bone(bone: int, rotation_by: Quaternion) -> void:
	var to_figure := _skeleton_in_figure().basis.orthonormalized()
	var pose := _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var world := Quaternion(to_figure.inverse() * Basis(rotation_by) * to_figure) * pose
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, (parent.inverse() * world).normalized())


## Moves the joints apart in the rest pose; the skin between them follows.
func _stretch_bones() -> void:
	for side: float in [LEFT, RIGHT]:
		_stretch(arm(side), arm_stretch)
		_stretch(leg(side), leg_stretch)
		for finger in FINGERS:
			for part: String in ["_02", "_03", "_04_leaf"]:
				_stretch_bone(finger + part + ("_l" if side < 0.0 else "_r"), finger_stretch)
		if only_arms:
			_stretch_bone(arm(side)[0], EXTRA_SHOULDER)
	_stretch_bone("Head", neck_stretch)
	if headless:
		var head := _bone("Head")
		var rest := _skeleton.get_bone_rest(head)
		_skeleton.set_bone_rest(head, Transform3D(rest.basis.scaled(Vector3.ONE * 0.01), rest.origin))
	_skeleton.reset_bone_poses()


func _stretch(limb: PackedStringArray, amount: float) -> void:
	_stretch_bone(limb[1], amount)
	_stretch_bone(limb[2], amount)


func _stretch_bone(bone_name: String, amount: float) -> void:
	var bone := _bone(bone_name)
	var rest := _skeleton.get_bone_rest(bone)
	_skeleton.set_bone_rest(bone, Transform3D(rest.basis, rest.origin * amount))


## A copy of the body with its flesh sunk in, carrying its own rest pose for the shader.
func _starved_mesh(part: MeshInstance3D) -> ArrayMesh:
	var arrays := part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex := bones.size() / vertices.size()
	var names := _bind_names(part.skin)
	var rest := PackedFloat32Array()
	var rest_normals := PackedFloat32Array()
	var kept := PackedByteArray()
	var draped := PackedFloat32Array()
	for index in vertices.size():
		var at := vertices[index]
		var normal := normals[index]
		rest.append_array([at.x, at.y, at.z])
		rest_normals.append_array([normal.x, normal.y, normal.z])
		var sink := 0.0
		var arm := 0.0
		var skull := 0.0
		var bare := 0.0
		for slot in range(index * per_vertex, (index + 1) * per_vertex):
			var bone_name := names[bones[slot]]
			var swells := swelling > 0.0 and _is_part_of(bone_name, SWOLLEN)
			sink += weights[slot] * (-swelling if swells else _sink_of(bone_name) * thinness)
			arm += weights[slot] * float(_is_arm(bone_name))
			skull += weights[slot] * float(bone_name == "Head")
			bare += weights[slot] * float(_is_part_of(bone_name, UNDRAPED))
		at -= normal * sink
		var on_back := smoothstep(0.1, 0.9, -normal.z) * (1.0 - smoothstep(0.0, 0.26, absf(at.x)))
		at.z -= hump * on_back * (1.0 - smoothstep(0.0, HUMP_REACH, absf(at.y - HUMP_HEIGHT)))
		at.y -= jaw_drop * skull * (1.0 - smoothstep(CHIN_LINE, EYE_LINE, at.y))
		if only_arms:
			var root := EXTRA_ROOT * Vector3(signf(at.x), 1.0, 1.0)
			at = root.lerp(at, smoothstep(0.0, EXTRA_ROOT_SHARE, arm))
		vertices[index] = at
		kept.append(int(arm > 0.0))
		draped.append(1.0 - bare)
	if workwear:
		var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		_drape(vertices, normals, triangles, draped)
		arrays[Mesh.ARRAY_NORMAL] = normals
		# Seams and bands belong to the cloth, not to the muscles below it.
		rest = vertices.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	arrays[Mesh.ARRAY_CUSTOM1] = rest_normals
	if only_arms:
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		arrays[Mesh.ARRAY_INDEX] = _kept_triangles(corners, kept)
	var flags := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	if per_vertex == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods(part.mesh, kept), flags)
	return mesh


## Evens the surface out where `loose` is 1, so cloth hangs over the muscles instead of
## following them. Works on places, not vertices, to keep texture seams closed.
static func _drape(vertices: PackedVector3Array, normals: PackedVector3Array,
		triangles: PackedInt32Array, loose: PackedFloat32Array) -> void:
	var place_of := PackedInt32Array()
	var places := PackedVector3Array()
	var slack := PackedFloat32Array()
	var known: Dictionary[Vector3i, int] = {}
	for index in vertices.size():
		var key := Vector3i((vertices[index] * 5000.0).round())
		if not known.has(key):
			known[key] = places.size()
			places.append(vertices[index])
			slack.append(loose[index])
		place_of.append(known[key])
	for _round in DRAPE_ROUNDS:
		var sums := PackedVector3Array()
		var counts := PackedInt32Array()
		sums.resize(places.size())
		counts.resize(places.size())
		for corner in triangles.size():
			var from := place_of[triangles[corner]]
			var to := place_of[triangles[corner - 2 if corner % 3 == 2 else corner + 1]]
			sums[from] += places[to]
			counts[from] += 1
		for place in places.size():
			if counts[place] > 0:
				places[place] = places[place].lerp(sums[place] / counts[place], 0.6 * slack[place])
	var facing := PackedVector3Array()
	facing.resize(places.size())
	for corner in range(0, triangles.size(), 3):
		var a := place_of[triangles[corner]]
		var b := place_of[triangles[corner + 1]]
		var c := place_of[triangles[corner + 2]]
		var normal := (places[c] - places[a]).cross(places[b] - places[a])
		facing[a] += normal
		facing[b] += normal
		facing[c] += normal
	for index in vertices.size():
		var place := place_of[index]
		var outward := facing[place].normalized()
		vertices[index] = places[place] + outward * DRAPE_SLACK * slack[place]
		normals[index] = normals[index].lerp(outward, loose[index]).normalized()


## The importer's simpler versions of the body: the vertices keep their order, so they still fit.
func _lods(source: Mesh, kept: PackedByteArray) -> Dictionary:
	var lods: Dictionary = {}
	var surface := RenderingServer.mesh_get_surface(source.get_rid(), 0)
	var levels: Array = surface.get("lods", [])
	for level: Dictionary in levels:
		var bytes: PackedByteArray = level["index_data"]
		var corners := PackedInt32Array()
		for at in range(0, bytes.size(), 2):
			corners.append(bytes.decode_u16(at))
		if only_arms:
			corners = _kept_triangles(corners, kept)
		if not corners.is_empty():
			lods[level["edge_length"]] = corners
	return lods


func _kept_triangles(indices: PackedInt32Array, kept: PackedByteArray) -> PackedInt32Array:
	var result := PackedInt32Array()
	for corner in range(0, indices.size(), 3):
		if kept[indices[corner]] and kept[indices[corner + 1]] and kept[indices[corner + 2]]:
			result.append_array([indices[corner], indices[corner + 1], indices[corner + 2]])
	return result


func _bind_names(binds: Skin) -> PackedStringArray:
	var names := PackedStringArray()
	for index in binds.get_bind_count():
		var bone_name := String(binds.get_bind_name(index))
		names.append(bone_name if not bone_name.is_empty() else _skeleton.get_bone_name(binds.get_bind_bone(index)))
	return names


static func _sink_of(bone_name: String) -> float:
	for part in SUNKEN:
		if bone_name.begins_with(part):
			return SUNKEN[part]
	return 0.0


static func _is_arm(bone_name: String) -> bool:
	return _is_part_of(bone_name, ["upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"])


static func _is_part_of(bone_name: String, parts: PackedStringArray) -> bool:
	for part in parts:
		if bone_name.begins_with(part):
			return true
	return false


func _skin_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("skin", load(IndustrialGraphics.SURFACE_DIR + skin + "_color.jpg"))
	material.set_shader_parameter("skin_normal", load(IndustrialGraphics.SURFACE_DIR + skin + "_normal.jpg"))
	material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("blood", blood)
	material.set_shader_parameter("workwear", workwear)
	if not face.is_empty():
		material.set_shader_parameter("face", load(IndustrialGraphics.SURFACE_DIR + face + ".jpg"))
		material.set_shader_parameter("face_area", Vector4(0.0, FACE_CENTRE, FACE_SIZE.x, FACE_SIZE.y))
	return material


func _skeleton_in_model() -> Transform3D:
	return ModelBounds.relative_transform(_model, _skeleton)


func _skeleton_in_figure() -> Transform3D:
	return _model.transform * _skeleton_in_model()
