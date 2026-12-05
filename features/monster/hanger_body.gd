class_name HangerBody
extends Node3D
## The rail hanger's visible body: Purple.Point's rigged "Creeping Shadow"
## creature (CC BY), hung head-down by its ankles from a trolley hook and
## posed by code each frame. Model space: it faces -Z, origin on the floor
## under the rail.

const MODEL: PackedScene = preload("res://assets/models/creeping_shadow/creeping_shadow.glb")
const RAIL_HEIGHT: float = 2.8
## Where the hook holds the ankles; everything below swings from here.
const HOOK_HEIGHT: float = 2.52
## Ankle to the top of the skull, so the head dangles about 0.7 m off the floor.
const HANGING_LENGTH: float = 1.78
const STEEL: Color = Color("#5d6466")
const SKIN_TINT: Color = Color(0.78, 0.8, 0.84)
const EYE_CALM: Color = Color("#20282b")
const EYE_ALERT: Color = Color("#d8f4ff")
const EYE_RADIUS: float = 0.016
## The model stands facing +X; this turns it to face -Z.
const FACING_TURN: float = PI * 0.5
const BONES: Dictionary[String, String] = {
	"spine": "Spine2", "neck": "Neck", "head": "Head", "head_top": "HeadTop_End",
	"left_foot": "LeftFoot", "right_foot": "RightFoot",
}
const ARM_PARTS: PackedStringArray = ["Arm", "ForeArm", "Hand"]
const LEG_PARTS: PackedStringArray = ["UpLeg", "Leg", "Foot"]

## Pose inputs set by the owner before `pose()`: how far the arms reach
## forward (0 hanging, 1 grasping), how far the head lifts towards its prey,
## eye glow, idle sway and how far speed swings it back on the hook.
var reach: float = 0.0
var lift: float = 0.0
var glow: float = 0.0
var sway: float = 0.02
var trail: float = 0.0

var _swing: Node3D
var _model: Node3D
var _skeleton: Skeleton3D
var _bones: Dictionary[String, int] = {}
var _arms: Array[PackedInt32Array] = []
var _legs: Array[PackedInt32Array] = []
## +1 for the arm on the +X side of the hanging body.
var _arm_sides: Array[float] = []
var _eyes: StandardMaterial3D


func _ready() -> void:
	var steel := IndustrialGraphics.textured_material(STEEL, IndustrialGraphics.Finish.METAL)
	_build_trolley(steel)
	_swing = Node3D.new()
	_swing.position.y = HOOK_HEIGHT
	add_child(_swing)
	_model = MODEL.instantiate() as Node3D
	_swing.add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_find_bones()
	_hang_model()
	_tint_skin()
	_add_eyes()
	var rope := IndustrialGraphics.material(Color("#4b4237"))
	IndustrialGraphics.rod(_swing, Vector3(0, 0.04, 0), Vector3(0, -0.1, 0), 0.08, 0.08, rope, 10)
	pose(0.0)
	_meet_hook()


func pose(elapsed: float) -> void:
	_swing.rotation.z = sin(elapsed * 1.3) * sway
	_swing.rotation.x = -trail * 0.45 + sin(elapsed * 0.9) * sway * 0.5
	_skeleton.reset_bone_poses()
	# Bound ankles: both legs run straight up to the hook.
	for index in _legs.size():
		var leg := _legs[index]
		var side := _arm_sides[index]
		_aim_bone(leg[0], leg[1], Vector3(side * 0.07, 1.0, 0.0))
		_aim_bone(leg[1], leg[2], Vector3(side * 0.02, 1.0, 0.0))
	_turn_bone(_bones["spine"], Vector3.RIGHT, lift * 0.3)
	for index in _arms.size():
		var chain := _arms[index]
		var side := _arm_sides[index]
		var twitch := sin(elapsed * 9.0 + index * 2.1) * 0.08 * glow
		# Arms dangle towards the floor, then swing forward to grasp.
		var upper := Vector3(side * 0.18, -1.0, 0.05).lerp(Vector3(side * 0.32, -0.5, -1.0), reach)
		_aim_bone(chain[0], chain[1], upper + Vector3(0, twitch, 0))
		_aim_bone(chain[1], chain[2], upper + Vector3(-side * 0.08 * reach, -0.15, -0.25 * reach))
	_turn_bone(_bones["neck"], Vector3.RIGHT, lift * 0.45)
	_turn_bone(_bones["head"], Vector3.RIGHT, lift * 0.5)
	_eyes.albedo_color = EYE_CALM.lerp(EYE_ALERT, glow)
	_eyes.emission = _eyes.albedo_color
	_eyes.emission_energy_multiplier = lerpf(0.0, 4.0, glow)


func _find_bones() -> void:
	for key: String in BONES:
		_bones[key] = _bone(BONES[key])
	for side: String in ["Left", "Right"]:
		var arm := PackedInt32Array()
		for part in ARM_PARTS:
			arm.append(_bone(side + part))
		_arms.append(arm)
		var leg := PackedInt32Array()
		for part in LEG_PARTS:
			leg.append(_bone(side + part))
		_legs.append(leg)


## Bones come in as "mixamorig_LeftArm_10" or similar; match the part name.
func _bone(part: String) -> int:
	for index in _skeleton.get_bone_count():
		var bone_name := _skeleton.get_bone_name(index)
		var trimmed := bone_name.get_slice(":", bone_name.get_slice_count(":") - 1)
		trimmed = trimmed.trim_prefix("mixamorig_")
		if trimmed.rsplit("_", true, 1)[0] == part:
			return index
	push_error("HangerBody: no bone named %s in %s" % [part, _skeleton.get_bone_name(1)])
	return 0


## Scales the creature to length, turns it to face -Z, flips it head-down and
## hangs it so its ankles meet the hook.
func _hang_model() -> void:
	var feet := (_rest(_bones["left_foot"]) + _rest(_bones["right_foot"])) * 0.5
	var length := feet.distance_to(_rest(_bones["head_top"]))
	var size := HANGING_LENGTH / maxf(length, 0.001)
	_model.basis = Basis(Vector3.BACK, PI) * Basis(Vector3.UP, FACING_TURN) * Basis.from_scale(Vector3.ONE * size)
	_model.position = Vector3.ZERO
	var ankles := (_rest(_bones["left_foot"]) + _rest(_bones["right_foot"])) * 0.5
	_model.position = Vector3(-ankles.x, -0.06 - ankles.y, -ankles.z)
	for index in _arms.size():
		_arm_sides.append(signf(_rest(_arms[index][0]).x))


## Once the legs are straightened, shifts the body so the ankles sit in the hook.
func _meet_hook() -> void:
	_skeleton.force_update_all_bone_transforms()
	var to_swing := _skeleton_in_swing()
	var ankles := (to_swing * _skeleton.get_bone_global_pose(_bones["left_foot"]).origin
		+ to_swing * _skeleton.get_bone_global_pose(_bones["right_foot"]).origin) * 0.5
	_model.position -= Vector3(ankles.x, ankles.y + 0.06, ankles.z)


func _tint_skin() -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var skin := source.duplicate() as BaseMaterial3D
			skin.albedo_color = SKIN_TINT
			mesh.set_surface_override_material(surface, skin)


func _add_eyes() -> void:
	_eyes = IndustrialGraphics.material(EYE_CALM)
	_eyes.emission_enabled = true
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = _skeleton.get_bone_name(_bones["head"])
	_skeleton.add_child(attachment)
	var head := _rest(_bones["head"])
	var top := _rest(_bones["head_top"])
	var to_skeleton := _swing_to_skeleton()
	var head_rest := _skeleton.get_bone_global_rest(_bones["head"])
	var unit := _skeleton_unit()
	for side: float in [-1.0, 1.0]:
		var sphere := SphereMesh.new()
		sphere.radius = EYE_RADIUS / unit
		sphere.height = sphere.radius * 1.6
		sphere.material = _eyes
		var eye := MeshInstance3D.new()
		eye.mesh = sphere
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Halfway down the skull, out at the face, which looks along -Z.
		var at := head.lerp(top, 0.45) + Vector3(side * 0.032, 0.0, -0.075)
		var offset := to_skeleton * (at - head) / unit
		eye.position = head_rest.basis.inverse() * offset
		attachment.add_child(eye)


## A round trolley hub reads the same from any side as the body turns.
func _build_trolley(steel: StandardMaterial3D) -> void:
	var hub := Vector3(0, RAIL_HEIGHT, 0)
	IndustrialGraphics.rod(self, hub + Vector3.DOWN * 0.05, hub + Vector3.UP * 0.05, 0.11, 0.11, steel, 16)
	IndustrialGraphics.rod(self, hub, Vector3(0, HOOK_HEIGHT + 0.08, 0), 0.025, 0.025, steel, 8)
	# The hook bends forward, then back up under the ankles.
	var bend := Vector3(0, HOOK_HEIGHT - 0.02, -0.07)
	IndustrialGraphics.rod(self, Vector3(0, HOOK_HEIGHT + 0.08, 0), bend, 0.022, 0.02, steel, 8)
	IndustrialGraphics.rod(self, bend, Vector3(0, HOOK_HEIGHT + 0.02, 0.05), 0.02, 0.012, steel, 8)


## Rest position of a bone in swing space (the hook's frame).
func _rest(bone: int) -> Vector3:
	return _skeleton_in_swing() * _skeleton.get_bone_global_rest(bone).origin


## Rotates `bone` so the line from it to `child` points along `direction`
## (swing space). Parents must be posed first.
func _aim_bone(bone: int, child: int, direction: Vector3) -> void:
	_skeleton.force_update_all_bone_transforms()
	var bone_global := _skeleton.get_bone_global_pose(bone)
	var current := (_skeleton.get_bone_global_pose(child).origin - bone_global.origin).normalized()
	var target := (_swing_to_skeleton() * direction).normalized()
	_set_global_rotation(bone, Quaternion(current, target) * bone_global.basis.get_rotation_quaternion())


## Turns `bone` around a swing-space axis.
func _turn_bone(bone: int, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle):
		return
	_skeleton.force_update_all_bone_transforms()
	var bone_global := _skeleton.get_bone_global_pose(bone)
	var turn := Quaternion((_swing_to_skeleton() * axis).normalized(), angle)
	_set_global_rotation(bone, turn * bone_global.basis.get_rotation_quaternion())


func _set_global_rotation(bone: int, global_rotation: Quaternion) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var parent_rotation := Quaternion.IDENTITY
	if parent >= 0:
		parent_rotation = _skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, (parent_rotation.inverse() * global_rotation).normalized())


## Skeleton space as seen from the swing node. Works before the body enters
## the tree, so it never reads global transforms.
func _skeleton_in_swing() -> Transform3D:
	return ModelBounds.relative_transform(_swing, _skeleton)


func _swing_to_skeleton() -> Basis:
	return _skeleton_in_swing().basis.orthonormalized().inverse()


## Metres of the swing node per skeleton unit.
func _skeleton_unit() -> float:
	return _skeleton_in_swing().basis.get_scale().x
