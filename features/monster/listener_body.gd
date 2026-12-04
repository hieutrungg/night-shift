class_name ListenerBody
extends Node3D
## The Floor Listener's visible body: LaudoStudio's rigged alien (CC BY), posed
## by code each frame because the file only ships an idle clip.
## Directions are in model space: it faces -Z, its right hand is on +X.

const MODEL: PackedScene = preload("res://assets/models/alien_creature/alien_creature.glb")
## Uniform scale that makes it about 2 m tall: it still fits under 2.2 m doors.
const MODEL_SCALE: float = 5.8
const SKIN_TINT: Color = Color(0.9, 0.5, 0.55)
const LEGS: Dictionary[float, Array] = {
	-1.0: ["LeftUpLeg_4", "LeftLeg_5", "LeftFoot_6"],
	1.0: ["RightUpLeg_10", "RightLeg_11", "RightFoot_12"],
}
const ARMS: Dictionary[float, Array] = {
	-1.0: ["LeftArm_20", "LeftForeArm_21", "LeftHand_22"],
	1.0: ["RightArm_53", "RightForeArm_54", "RightHand_55"],
}
const SPINE: String = "Spine_16"
const HEAD: String = "Head_49"
## Eye sockets relative to the head joint, in metres of the scaled model.
const EYE_OFFSET: Vector3 = Vector3(0.085, 0.215, -0.25)
const EYE_RADIUS: float = 0.022

## Gait parameters set by the owner before `pose()`: radians of thigh swing,
## stride rate, forward lean and head tilt.
var stride: float = 0.0
var stride_rate: float = 4.0
var lean: float = 0.0
var head_tilt: float = 0.0
var head_nod: float = 0.0
var reach: float = 0.0
var eyes: StandardMaterial3D

var _model: Node3D
var _skeleton: Skeleton3D
var _thigh_length: float = 0.0
var _shin_length: float = 0.0
var _ankle_height: float = 0.0
var _hip_height: float = 0.0


func _ready() -> void:
	_model = MODEL.instantiate() as Node3D
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_tint_skin()
	_measure_legs()
	_add_eyes()


## Poses every bone for this moment of the gait cycle; `time` drives the stride.
func pose(time: float) -> void:
	_skeleton.reset_bone_poses()
	_turn_bone(SPINE, Vector3.RIGHT, -lean)
	var lowest := 0.0
	for side: float in LEGS:
		var swing := sin(time * stride_rate + (PI if side > 0.0 else 0.0)) * stride
		# The knee folds on the forward swing, like a foot lifted to step.
		var knee := 0.25 + maxf(0.0, cos(time * stride_rate + (PI if side > 0.0 else 0.0))) * stride * 1.4
		var chain: Array = LEGS[side]
		var hip: String = chain[0]
		var knee_bone: String = chain[1]
		var ankle: String = chain[2]
		_aim_bone(hip, knee_bone, Vector3(side * 0.06, -cos(swing), -sin(swing)))
		_aim_bone(knee_bone, ankle, Vector3(0.0, -cos(swing - knee), -sin(swing - knee)))
		lowest = maxf(lowest, _thigh_length * cos(swing) + _shin_length * cos(swing - knee))
	for side: float in ARMS:
		var swing := sin(time * stride_rate + (0.0 if side > 0.0 else PI)) * stride * 0.8
		var chain: Array = ARMS[side]
		var shoulder: String = chain[0]
		var elbow: String = chain[1]
		var wrist: String = chain[2]
		var upper := Vector3(side * 0.28, -1.0, 0.0).lerp(Vector3(side * 0.18, -0.25, -1.0), reach)
		_aim_bone(shoulder, elbow, upper + Vector3(0.0, 0.0, -sin(swing)))
		_aim_bone(elbow, wrist, upper + Vector3(0.0, 0.25 * reach, -0.35 - 0.6 * reach))
	_turn_bone(HEAD, Vector3.BACK, head_tilt)
	_turn_bone(HEAD, Vector3.RIGHT, -head_nod)
	# Keep the lowest foot on the ground as the knees bend.
	_model.position.y = _ankle_height - (_hip_height - lowest)


func _tint_skin() -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.get_surface_override_material_count():
			var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var skin := source.duplicate() as BaseMaterial3D
			skin.albedo_color = SKIN_TINT
			skin.roughness = 0.7
			mesh.set_surface_override_material(surface, skin)


func _measure_legs() -> void:
	var chain: Array = LEGS[-1.0]
	var hip := _rest_in_model(str(chain[0]))
	var knee := _rest_in_model(str(chain[1]))
	var ankle := _rest_in_model(str(chain[2]))
	_thigh_length = hip.distance_to(knee)
	_shin_length = knee.distance_to(ankle)
	_hip_height = hip.y
	_ankle_height = ankle.y


func _add_eyes() -> void:
	eyes = StandardMaterial3D.new()
	eyes.emission_enabled = true
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = HEAD
	_skeleton.add_child(attachment)
	var head := _skeleton.get_bone_global_rest(_skeleton.find_bone(HEAD))
	var unit := _skeleton_unit()
	for side: float in [-1.0, 1.0]:
		var sphere := SphereMesh.new()
		sphere.radius = EYE_RADIUS / unit
		sphere.height = sphere.radius * 1.4
		sphere.material = eyes
		var eye := MeshInstance3D.new()
		eye.mesh = sphere
		var offset := _model_to_skeleton() * Vector3(side * EYE_OFFSET.x, EYE_OFFSET.y, EYE_OFFSET.z) / unit
		eye.position = head.basis.inverse() * offset
		attachment.add_child(eye)


func _rest_in_model(bone_name: String) -> Vector3:
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(bone_name))
	return _skeleton_in_model() * rest.origin


## Rotates `bone` so the line from it to `child` points along `direction`
## (model space). Parents must be posed first.
func _aim_bone(bone_name: String, child_name: String, direction: Vector3) -> void:
	var bone := _skeleton.find_bone(bone_name)
	var child := _skeleton.find_bone(child_name)
	_skeleton.force_update_all_bone_transforms()
	var bone_global := _skeleton.get_bone_global_pose(bone)
	var current := (_skeleton.get_bone_global_pose(child).origin - bone_global.origin).normalized()
	var target := (_model_to_skeleton() * direction).normalized()
	_set_global_rotation(bone, Quaternion(current, target) * bone_global.basis.get_rotation_quaternion())


## Turns `bone` around a model-space axis.
func _turn_bone(bone_name: String, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle):
		return
	var bone := _skeleton.find_bone(bone_name)
	_skeleton.force_update_all_bone_transforms()
	var bone_global := _skeleton.get_bone_global_pose(bone)
	var turn := Quaternion((_model_to_skeleton() * axis).normalized(), angle)
	_set_global_rotation(bone, turn * bone_global.basis.get_rotation_quaternion())


func _set_global_rotation(bone: int, global_rotation: Quaternion) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var parent_rotation := Quaternion.IDENTITY
	if parent >= 0:
		parent_rotation = _skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, (parent_rotation.inverse() * global_rotation).normalized())


## Skeleton space as seen from this node, without the model's own offset.
func _skeleton_in_model() -> Transform3D:
	return global_transform.affine_inverse() * _skeleton.global_transform


func _model_to_skeleton() -> Basis:
	return _skeleton_in_model().basis.orthonormalized().inverse()


## Metres of this node per skeleton unit.
func _skeleton_unit() -> float:
	return _skeleton_in_model().basis.get_scale().x
