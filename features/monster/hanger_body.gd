class_name HangerBody
extends Node3D
## The rail hanger's visible body, built from primitives: a gaunt figure hung
## by its bound ankles from a trolley hook, head down, wrapped in torn plastic
## like the frozen stock around it. Model space: it faces -Z, origin on the
## floor under the rail.

const RAIL_HEIGHT: float = 2.8
## Where the hook holds the ankles; everything below swings from here.
const HOOK_HEIGHT: float = 2.52
const SKIN: Color = Color("#857f72")
const SKIN_DARK: Color = Color("#4e4a42")
const WRAP: Color = Color("#c8d0d2")
const STEEL: Color = Color("#5d6466")
const MOUTH: Color = Color("#1b1414")
const EYE_CALM: Color = Color("#3a4448")
const EYE_ALERT: Color = Color("#d8f4ff")
const WRAP_ALPHA: float = 0.5
## Lengths down from the hook: knees, hips, shoulders, head centre.
const KNEE_DROP: float = 0.45
const HIP_DROP: float = 0.92
const SHOULDER_DROP: float = 1.45
const HEAD_DROP: float = 1.72

## Pose inputs set by the owner before `pose()`: how far the arms reach
## forward (0 hanging, 1 grasping), how far the head lifts towards its prey,
## eye glow, how much plastic still covers it, idle sway and how far speed
## swings it back on the hook.
var reach: float = 0.0
var lift: float = 0.0
var glow: float = 0.0
var wrap: float = 1.0
var sway: float = 0.02
var trail: float = 0.0

var _swing: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _eyes: StandardMaterial3D
var _wrap: StandardMaterial3D


func _ready() -> void:
	var skin := IndustrialGraphics.textured_material(SKIN, IndustrialGraphics.Finish.TEXTILE)
	skin.roughness = 0.55
	var dark := IndustrialGraphics.textured_material(SKIN_DARK, IndustrialGraphics.Finish.TEXTILE)
	var steel := IndustrialGraphics.textured_material(STEEL, IndustrialGraphics.Finish.METAL)
	_eyes = IndustrialGraphics.material(EYE_CALM)
	_eyes.emission_enabled = true
	_wrap = IndustrialGraphics.material(WRAP)
	_wrap.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wrap.roughness = 0.15
	_wrap.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_trolley(steel)
	_swing = Node3D.new()
	_swing.position.y = HOOK_HEIGHT
	add_child(_swing)
	_build_legs(skin, dark)
	_build_torso(skin, dark)
	_build_head(skin, dark)
	for side: float in [-1.0, 1.0]:
		_arms.append(_build_arm(side, skin, dark))
	_build_wrap()
	pose(0.0)


func pose(elapsed: float) -> void:
	_swing.rotation.z = sin(elapsed * 1.3) * sway
	_swing.rotation.x = -trail * 0.45 + sin(elapsed * 0.9) * sway * 0.5
	for index in _arms.size():
		var side := -1.0 if index == 0 else 1.0
		var twitch := sin(elapsed * 9.0 + index * 2.1) * 0.06 * glow
		_arms[index].rotation.x = reach * 1.3 + twitch
		_arms[index].rotation.z = side * (0.06 + reach * 0.3)
	_head.rotation.x = lift * 0.95
	_eyes.albedo_color = EYE_CALM.lerp(EYE_ALERT, glow)
	_eyes.emission = _eyes.albedo_color
	_eyes.emission_energy_multiplier = lerpf(0.0, 3.0, glow)
	_wrap.albedo_color.a = WRAP_ALPHA * wrap


## A round trolley hub reads the same from any side as the body turns.
func _build_trolley(steel: StandardMaterial3D) -> void:
	var hub := Vector3(0, RAIL_HEIGHT, 0)
	IndustrialGraphics.rod(self, hub + Vector3.DOWN * 0.05, hub + Vector3.UP * 0.05, 0.11, 0.11, steel, 16)
	IndustrialGraphics.rod(self, hub, Vector3(0, HOOK_HEIGHT + 0.08, 0), 0.025, 0.025, steel, 8)
	# The hook bends forward, then back up under the ankles.
	var bend := Vector3(0, HOOK_HEIGHT - 0.02, -0.07)
	IndustrialGraphics.rod(self, Vector3(0, HOOK_HEIGHT + 0.08, 0), bend, 0.022, 0.02, steel, 8)
	IndustrialGraphics.rod(self, bend, Vector3(0, HOOK_HEIGHT + 0.02, 0.05), 0.02, 0.012, steel, 8)


func _build_legs(skin: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	var rope := IndustrialGraphics.material(Color("#4b4237"))
	IndustrialGraphics.rod(_swing, Vector3(0, 0.02, 0), Vector3(0, -0.12, 0), 0.11, 0.11, rope, 10)
	for side: float in [-1.0, 1.0]:
		var ankle := Vector3(side * 0.05, -0.06, 0)
		var knee := Vector3(side * 0.1, -KNEE_DROP, 0.03)
		var hip := Vector3(side * 0.12, -HIP_DROP, 0)
		IndustrialGraphics.ellipsoid(_swing, ankle + Vector3(0, 0.05, -0.05), Vector3(0.09, 0.07, 0.2), dark)
		IndustrialGraphics.rod(_swing, ankle, knee, 0.032, 0.045, skin, 8)
		IndustrialGraphics.ellipsoid(_swing, knee, Vector3(0.08, 0.08, 0.08), dark)
		IndustrialGraphics.rod(_swing, knee, hip, 0.045, 0.065, skin, 8)


func _build_torso(skin: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	IndustrialGraphics.ellipsoid(_swing, Vector3(0, -HIP_DROP - 0.03, 0), Vector3(0.3, 0.18, 0.2), skin)
	IndustrialGraphics.ellipsoid(_swing, Vector3(0, -1.17, 0.01), Vector3(0.22, 0.44, 0.15), dark)
	IndustrialGraphics.ellipsoid(_swing, Vector3(0, -1.37, 0), Vector3(0.42, 0.2, 0.22), skin)
	# Ribs show through the stretched skin of a body hung too long.
	for rib in 4:
		var y := -1.12 - rib * 0.07
		IndustrialGraphics.box(_swing, Vector3(0, y, -0.1), Vector3(0.24 - rib * 0.02, 0.018, 0.02), dark)


func _build_head(skin: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	_head = Node3D.new()
	_head.position = Vector3(0, -SHOULDER_DROP - 0.06, 0)
	_swing.add_child(_head)
	var drop := HEAD_DROP - SHOULDER_DROP - 0.06
	IndustrialGraphics.rod(_head, Vector3.ZERO, Vector3(0, -drop + 0.1, 0), 0.055, 0.05, skin, 8)
	var centre := Vector3(0, -drop, 0)
	IndustrialGraphics.ellipsoid(_head, centre, Vector3(0.26, 0.33, 0.27), skin)
	# Upside down: the gaping mouth is above the eyes.
	var mouth := IndustrialGraphics.material(MOUTH)
	IndustrialGraphics.ellipsoid(_head, centre + Vector3(0, 0.06, -0.11), Vector3(0.1, 0.17, 0.06), mouth)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.ellipsoid(_head, centre + Vector3(side * 0.06, -0.06, -0.1), Vector3(0.07, 0.05, 0.04), dark)
		IndustrialGraphics.ellipsoid(_head, centre + Vector3(side * 0.06, -0.06, -0.118), Vector3(0.032, 0.028, 0.02), _eyes)
	# Lank hair hangs from the crown towards the floor.
	for strand in 7:
		var angle := strand * TAU / 7.0
		var root := centre + Vector3(cos(angle) * 0.07, -0.12, sin(angle) * 0.07)
		IndustrialGraphics.rod(_head, root, root + Vector3(cos(angle) * 0.04, -0.22, sin(angle) * 0.04), 0.012, 0.004,
			IndustrialGraphics.material(Color("#1d1a17")), 4)


## Long arms that hang past the head; the shoulder turns the whole arm.
func _build_arm(side: float, skin: StandardMaterial3D, dark: StandardMaterial3D) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.position = Vector3(side * 0.22, -SHOULDER_DROP + 0.04, 0)
	_swing.add_child(shoulder)
	var elbow := Vector3(side * 0.04, -0.46, 0.02)
	var wrist := elbow + Vector3(side * 0.01, -0.46, -0.03)
	IndustrialGraphics.rod(shoulder, Vector3.ZERO, elbow, 0.05, 0.04, skin, 8)
	IndustrialGraphics.ellipsoid(shoulder, elbow, Vector3(0.07, 0.07, 0.07), dark)
	IndustrialGraphics.rod(shoulder, elbow, wrist, 0.04, 0.03, skin, 8)
	IndustrialGraphics.ellipsoid(shoulder, wrist + Vector3(0, -0.05, 0), Vector3(0.08, 0.11, 0.04), skin)
	for finger in 4:
		var base := wrist + Vector3(side * (-0.03 + finger * 0.02), -0.1, 0)
		IndustrialGraphics.rod(shoulder, base, base + Vector3(side * (finger - 1.5) * 0.015, -0.2, -0.04), 0.011, 0.004,
			dark, 4)
	return shoulder


## Shreds of the plastic it was wrapped in; it sheds them once it starts to hunt.
func _build_wrap() -> void:
	IndustrialGraphics.ellipsoid(_swing, Vector3(0, -0.5, 0), Vector3(0.32, 0.95, 0.26), _wrap)
	IndustrialGraphics.ellipsoid(_swing, Vector3(0, -1.2, 0), Vector3(0.5, 0.6, 0.3), _wrap)
