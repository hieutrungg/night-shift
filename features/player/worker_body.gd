class_name WorkerBody
extends Node3D
## Visual rig for the cleanup crew. The player's hitbox and network state live on Player.

const CREW_COLORS: Array[Color] = [
	Color("#73bdd5"), Color("#ffb16a"), Color("#d3a4e4"), Color("#b4d48a"),
]

var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _crew: StandardMaterial3D
var _crew_numbers: Array[Label3D] = []
var _mark: StandardMaterial3D
var _mark_bands: Array[MeshInstance3D] = []
var _stride: float = 0.0


func _ready() -> void:
	var suit := IndustrialGraphics.textured_material(Color("#785339"), IndustrialGraphics.Finish.WORKWEAR)
	var jacket := IndustrialGraphics.textured_material(Color("#c38036"), IndustrialGraphics.Finish.WORKWEAR)
	var rubber := IndustrialGraphics.material(Color("#252e2e"))
	var tape := IndustrialGraphics.material(Color("#c5cbb6"), 0.14)
	_crew = IndustrialGraphics.material(CREW_COLORS[0], 0.19)
	_mark = IndustrialGraphics.material(Color.WHITE, 0.25)
	_torso = _joint(self, Vector3(0.0, 0.87, 0.0))
	IndustrialGraphics.ellipsoid(_torso, Vector3(0, 0.017, 0.029), Vector3(0.473, 0.166, 0.283), suit)
	IndustrialGraphics.ellipsoid(_torso, Vector3(0, 0.29, 0), Vector3(0.56, 0.68, 0.34), jacket)
	IndustrialGraphics.rod(_torso, Vector3(0, 0.53, 0), Vector3(0, 0.627, 0),
		0.118, 0.106, rubber, 16)
	_build_harness(rubber, tape)
	_build_pack(rubber, tape)
	_head = _joint(_torso, Vector3(0, 0.65, 0))
	_build_respirator(suit, rubber)
	for side: float in [-1.0, 1.0]:
		_make_arm(side, jacket, rubber, tape)
		_make_leg(side, suit, rubber, tape)
	set_crew(0)
	set_mark(Profile.Mark.NONE)


func _build_harness(rubber: StandardMaterial3D, tape: StandardMaterial3D) -> void:
	var cloth := IndustrialGraphics.textured_material(Color("#444b40"), IndustrialGraphics.Finish.TEXTILE)
	var hardware := IndustrialGraphics.material(Color("#6c7771"))
	hardware.metallic = 0.32
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.105, 0), Vector3(0.45, 0.072, 0.34), 0.026, rubber)
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.105, -0.176), Vector3(0.095, 0.056, 0.030), 0.013, hardware)
	IndustrialGraphics.box(_torso, Vector3(0, 0.31, -0.172), Vector3(0.018, 0.33, 0.018), rubber)
	IndustrialGraphics.box(_torso, Vector3(0, 0.425, -0.187), Vector3(0.022, 0.052, 0.014), hardware)
	for side: float in [-1.0, 1.0]:
		var strap := IndustrialGraphics.box(_torso, Vector3(side * 0.147, 0.415, -0.155),
			Vector3(0.059, 0.292, 0.027), rubber)
		strap.rotation.x = -0.14
		IndustrialGraphics.box(strap, Vector3(0.0, 0.013, -0.016), Vector3(0.044, 0.202, 0.008), tape)
		IndustrialGraphics.bezel(_torso, Vector3(side * 0.148, 0.307, -0.186),
			Vector3(0.067, 0.038, 0.025), 0.009, hardware)
		IndustrialGraphics.bezel(_torso, Vector3(side * 0.199, 0.065, -0.079),
			Vector3(0.105, 0.139, 0.139), 0.022, cloth)
	_build_radio(rubber, hardware)
	_make_crew_badge(_torso, Vector3(-0.090, 0.382, -0.182), PI, 0.090)


func _build_radio(rubber: StandardMaterial3D, hardware: StandardMaterial3D) -> void:
	var radio := _joint(_torso, Vector3(0.151, 0.442, -0.189))
	radio.rotation.z = -0.12
	IndustrialGraphics.bezel(radio, Vector3.ZERO, Vector3(0.080, 0.130, 0.052), 0.014, rubber)
	IndustrialGraphics.box(radio, Vector3(0, 0.038, -0.026), Vector3(0.049, 0.022, 0.006), _crew)
	IndustrialGraphics.rod(radio, Vector3(0.023, 0.057, 0), Vector3(0.034, 0.179, 0.012),
		0.009, 0.005, rubber, 8)
	for index: int in 3:
		IndustrialGraphics.box(radio, Vector3(0, 0.012 - index * 0.012, -0.027),
			Vector3(0.049, 0.004, 0.005), hardware)


func _build_pack(rubber: StandardMaterial3D, tape: StandardMaterial3D) -> void:
	var cloth := IndustrialGraphics.textured_material(Color("#4f5a55"), IndustrialGraphics.Finish.TEXTILE)
	var trim := IndustrialGraphics.material(Color("#78817e"))
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.345, 0.209), Vector3(0.409, 0.450, 0.195), 0.057, rubber)
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.346, 0.303), Vector3(0.362, 0.372, 0.067), 0.047, cloth)
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.276, 0.340), Vector3(0.276, 0.143, 0.054), 0.026, cloth)
	IndustrialGraphics.box(_torso, Vector3(0, 0.329, 0.371), Vector3(0.221, 0.017, 0.009), rubber)
	IndustrialGraphics.box(_torso, Vector3(0.091, 0.315, 0.377), Vector3(0.017, 0.034, 0.009), trim)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(_torso, Vector3(side * 0.112, 0.455, 0.34), Vector3(0.039, 0.102, 0.008), tape)
		IndustrialGraphics.box(_torso, Vector3(side * 0.120, 0.539, 0.186), Vector3(0.045, 0.080, 0.194), rubber)
	IndustrialGraphics.bezel(_torso, Vector3(0, 0.207, 0.349), Vector3(0.252, 0.038, 0.023), 0.011, tape)
	_make_crew_badge(_torso, Vector3(0, 0.443, 0.346), 0.0, 0.128)


func _make_crew_badge(parent: Node3D, at: Vector3, yaw: float, width: float) -> void:
	var mount := _joint(parent, at)
	mount.rotation.y = yaw
	IndustrialGraphics.bezel(mount, Vector3.ZERO, Vector3(width, width * 0.67, 0.012), 0.010, _crew)
	var label := IndustrialGraphics.sign(mount, Vector3(0, 0, 0.009), "")
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.font_size = 48
	label.pixel_size = width / 83.0
	label.outline_size = 0
	label.modulate = Color("#112523")
	_crew_numbers.append(label)


func _build_respirator(suit: StandardMaterial3D, rubber: StandardMaterial3D) -> void:
	var shell := IndustrialGraphics.material(Color("#d49b4d"))
	shell.roughness = 0.57
	var glass := IndustrialGraphics.material(Color("#23454b"), 0.045)
	glass.roughness = 0.22
	glass.metallic = 0.18
	var cartridge := IndustrialGraphics.material(Color("#898b6b"))
	var mask := IndustrialGraphics.material(Color("#414e44"))
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0.1, 0.006), Vector3(0.385, 0.435, 0.366), suit)
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0.248, -0.01), Vector3(0.409, 0.199, 0.415), shell)
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0.198, -0.036), Vector3(0.431, 0.047, 0.463), rubber)
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0.208, -0.092), Vector3(0.410, 0.032, 0.394), shell)
	IndustrialGraphics.bezel(_head, Vector3(0, 0.337, -0.020), Vector3(0.063, 0.175, 0.025), 0.011, shell).rotation.x = PI * 0.5
	IndustrialGraphics.bezel(_head, Vector3(0, 0.131, -0.16), Vector3(0.328, 0.151, 0.112), 0.052, rubber)
	IndustrialGraphics.bezel(_head, Vector3(0, 0.133, -0.217), Vector3(0.292, 0.116, 0.044), 0.04, glass)
	IndustrialGraphics.bezel(_head, Vector3(0, 0.176, -0.239), Vector3(0.216, 0.011, 0.004), 0.004, mask)
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0.031, -0.185), Vector3(0.22, 0.145, 0.117), mask)
	IndustrialGraphics.box(_head, Vector3(0, 0.155, 0.181), Vector3(0.18, 0.049, 0.009), rubber)
	for side: float in [-1.0, 1.0]:
		_fit_mask_strap(side, rubber)
		_make_cartridge(side, rubber, cartridge)
		var clip := IndustrialGraphics.bezel(_head, Vector3(side * 0.182, 0.154, -0.107),
			Vector3(0.059, 0.053, 0.017), 0.01, cartridge)
		clip.rotation.y = side * PI * 0.5


func _fit_mask_strap(side: float, rubber: StandardMaterial3D) -> void:
	var points := PackedVector3Array([
		Vector3(side * 0.148, 0.139, -0.168), Vector3(side * 0.183, 0.143, -0.067),
		Vector3(side * 0.183, 0.147, 0.051), Vector3(side * 0.151, 0.151, 0.132),
		Vector3(side * 0.085, 0.155, 0.179),
	])
	for index in points.size() - 1:
		var a := points[index]
		var b := points[index + 1]
		var span := b - a
		var belt := IndustrialGraphics.box(_head, (a + b) * 0.5,
			Vector3(0.014, 0.036, span.length() + 0.008), rubber)
		belt.rotation.y = atan2(span.x, span.z)


func _make_cartridge(side: float, rubber: StandardMaterial3D, cartridge: StandardMaterial3D) -> void:
	var filter := _joint(_head, Vector3(side * 0.085, 0.025, -0.196))
	filter.rotation = Vector3(-0.235, side * -0.37, 0.0)
	IndustrialGraphics.rod(filter, Vector3.ZERO, Vector3(0, 0, -0.081), 0.053, 0.062, rubber, 12)
	IndustrialGraphics.rod(filter, Vector3(0, 0, -0.081), Vector3(0, 0, -0.102), 0.062, 0.057, cartridge, 12)
	for offset: float in [-0.025, 0.0, 0.025]:
		IndustrialGraphics.bezel(filter, Vector3(0, offset, -0.102),
			Vector3(0.069 - absf(offset) * 0.66, 0.008, 0.005), 0.003, rubber)


func set_crew(slot: int) -> void:
	var index := clampi(slot, 0, CREW_COLORS.size() - 1)
	_crew.albedo_color = CREW_COLORS[index]
	_crew.emission = _crew.albedo_color
	var number := "%02d" % (index + 1)
	for label in _crew_numbers:
		label.text = number


## Logbook mark: a coloured band on both sleeves, hidden for none.
func set_mark(mark: int) -> void:
	_mark.albedo_color = Profile.mark_color(mark)
	_mark.emission = _mark.albedo_color
	for band in _mark_bands:
		band.visible = mark != Profile.Mark.NONE


func pose(delta: float, speed: float, crouched: bool, seated: bool, carrying: bool,
		bulky: bool, look_pitch: float) -> void:
	var pace := clampf(speed / 3.6, 0.0, 1.0)
	_stride = fmod(_stride + speed * delta * 3.5, TAU)
	var swing := sin(_stride) * pace
	var blend := 1.0 - exp(-14.0 * delta)
	var lowered := crouched and not seated
	var hip_height := 0.87
	if seated:
		hip_height = 0.64
	elif lowered:
		hip_height = 0.54
	_torso.position.y = lerpf(_torso.position.y, hip_height, blend)
	_torso.rotation.x = lerpf(_torso.rotation.x, -0.25 if lowered else 0.0, blend)
	_head.rotation.x = lerpf(_head.rotation.x, clampf(look_pitch, -0.55, 0.55), blend)
	for index in 2:
		var direction := -1.0 if index == 0 else 1.0
		var leg_pitch := swing * direction * 0.57
		var arm_pitch := -leg_pitch * 0.78
		if seated:
			leg_pitch = 1.33
			arm_pitch = 0.58
		elif lowered:
			leg_pitch = 0.28 + leg_pitch * 0.58
		if bulky or (carrying and index == 1):
			arm_pitch = 1.25 if bulky else 1.0
		_legs[index].position.y = lerpf(_legs[index].position.y, hip_height + 0.04, blend)
		_legs[index].scale.y = lerpf(_legs[index].scale.y, 0.66 if lowered else 1.0, blend)
		_legs[index].rotation.x = lerpf(_legs[index].rotation.x, leg_pitch, blend)
		_arms[index].rotation.x = lerpf(_arms[index].rotation.x, arm_pitch, blend)
		_arms[index].rotation.z = lerpf(_arms[index].rotation.z, direction * (0.14 if bulky else 0.04), blend)
		var bend := 0.55 if bulky or (carrying and index == 1) else 0.17 + absf(swing) * 0.28
		_elbows[index].rotation.x = lerpf(_elbows[index].rotation.x, bend, blend)


func _make_arm(side: float, jacket: StandardMaterial3D, rubber: StandardMaterial3D,
		tape: StandardMaterial3D) -> void:
	var arm := _joint(_torso, Vector3(side * 0.285, 0.51, -0.014))
	_arms.append(arm)
	IndustrialGraphics.ellipsoid(arm, Vector3(-side * 0.049, -0.006, 0.015), Vector3(0.143, 0.154, 0.161), jacket)
	IndustrialGraphics.ellipsoid(arm, Vector3(0, -0.098, 0), Vector3(0.193, 0.342, 0.20), jacket)
	var patch := IndustrialGraphics.bezel(arm, Vector3(side * 0.095, -0.071, -0.014),
		Vector3(0.090, 0.073, 0.010), 0.015, _crew)
	patch.rotation.y = side * PI * 0.5
	_mark_bands.append(IndustrialGraphics.rod(arm, Vector3(0, -0.175, 0), Vector3(0, -0.13, 0), 0.104, 0.108, _mark, 16))
	var elbow := _joint(arm, Vector3(0, -0.236, 0))
	_elbows.append(elbow)
	IndustrialGraphics.ellipsoid(elbow, Vector3(0, -0.102, 0), Vector3(0.161, 0.275, 0.17), jacket)
	IndustrialGraphics.ellipsoid(elbow, Vector3(0, -0.060, 0.066), Vector3(0.125, 0.145, 0.063), rubber)
	IndustrialGraphics.rod(elbow, Vector3(0, -0.187, 0), Vector3(0, -0.155, 0), 0.079, 0.086, tape)
	IndustrialGraphics.rod(elbow, Vector3(0, -0.240, 0), Vector3(0, -0.197, 0), 0.073, 0.069, rubber)
	IndustrialGraphics.ellipsoid(elbow, Vector3(0, -0.267, -0.014), Vector3(0.126, 0.143, 0.151), rubber)
	IndustrialGraphics.ellipsoid(elbow, Vector3(side * -0.051, -0.246, -0.052), Vector3(0.045, 0.071, 0.066), rubber)


func _make_leg(side: float, suit: StandardMaterial3D, rubber: StandardMaterial3D,
		tape: StandardMaterial3D) -> void:
	var leg := _joint(self, Vector3(side * 0.13, 0.91, 0.016))
	_legs.append(leg)
	IndustrialGraphics.rod(leg, Vector3(0, -0.77, 0), Vector3(0, -0.05, 0), 0.092, 0.133, suit)
	IndustrialGraphics.rod(leg, Vector3(0, -0.655, 0), Vector3(0, -0.598, 0), 0.103, 0.106, tape)
	var pocket := IndustrialGraphics.bezel(leg, Vector3(side * 0.105, -0.233, 0.018),
		Vector3(0.131, 0.182, 0.049), 0.023, suit)
	pocket.rotation.y = side * PI * 0.5
	IndustrialGraphics.box(pocket, Vector3(0, 0.060, 0.026), Vector3(0.114, 0.013, 0.007), rubber)
	IndustrialGraphics.bezel(leg, Vector3(0, -0.48, -0.09), Vector3(0.158, 0.188, 0.068), 0.043, rubber)
	IndustrialGraphics.ellipsoid(leg, Vector3(0, -0.804, -0.041), Vector3(0.202, 0.196, 0.334), rubber)
	IndustrialGraphics.bezel(leg, Vector3(0, -0.88, -0.049), Vector3(0.208, 0.346, 0.056), 0.039, rubber).rotation.x = PI * 0.5
	for offset: float in [-0.093, 0.008, 0.093]:
		IndustrialGraphics.box(leg, Vector3(0, -0.902, offset - 0.049), Vector3(0.208, 0.012, 0.033), rubber)


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint
