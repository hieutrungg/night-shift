class_name WorkerBody
extends Node3D
## What the others see of a crew member: a person in a dirty hooded coverall and a
## gas mask. The player's hitbox and network state live on Player.

const CREW_COLORS: Array[Color] = [
	Color("#73bdd5"), Color("#ffb16a"), Color("#d3a4e4"), Color("#b4d48a"),
]
## Share of the crew colour left in the cloth and paint that carry it; the board uses it pure.
const CREW_PAINT: float = 0.62
const COVERALL: Color = Color(0.47, 0.52, 0.80)
## Loose cloth stands off the body by this share of what a starved body sinks.
const PADDING: float = -0.6
## Pelvis heights, in metres above the feet or, sitting, above the seat's floor.
const STANDING: float = 0.925
const CROUCHED: float = 0.50
const SEATED: float = 0.60
const FOOT_HEIGHT: float = 0.088
const STANCE: float = 0.105
## Metres one step covers at walking and at running speed.
const WALK_STRIDE: float = 0.62
const RUN_STRIDE: float = 1.25
const RUN_SPEED: float = 5.0
## Eyes above the pelvis, and where carried things float in front of them (see Player's hold points).
const EYES: float = 0.67
const HOLD: Vector3 = Vector3(0.36, -0.44, -0.62)
const BULKY_HOLD: Vector3 = Vector3(0.24, -0.62, -0.55)

var _figure: FleshFigure
var _crew: StandardMaterial3D
var _crew_numbers: Array[Label3D] = []
var _mark: StandardMaterial3D
var _mark_bands: Array[MeshInstance3D] = []
var _cycle: float = 0.0
var _hips: float = STANDING
var _pace: float = 0.0
var _low: float = 0.0
var _sitting: float = 0.0
var _pitch: float = 0.0
## How far each hand (left, right) is raised to carry something.
var _raised: PackedFloat32Array = [0.0, 0.0]


func _ready() -> void:
	_crew = IndustrialGraphics.surface("worn_metal", 0.5, CREW_COLORS[0])
	_mark = IndustrialGraphics.material(Color.WHITE, 0.12)
	_figure = FleshFigure.new()
	_figure.skin = "coverall"
	_figure.face = "face_gasmask"
	_figure.tint = COVERALL
	_figure.roughness = 0.92
	_figure.thinness = PADDING
	_figure.workwear = true
	add_child(_figure)
	var rubber := IndustrialGraphics.material(Color("#1d2221"))
	rubber.roughness = 0.6
	var steel := IndustrialGraphics.surface("worn_metal", 0.4, Color(0.5, 0.52, 0.5))
	steel.metallic = 0.5
	_build_helmet(_mount("Head"), rubber, steel)
	_build_pack(_mount("spine_03"), rubber, steel)
	_build_belt(_mount("pelvis"), rubber, steel)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		_build_boot(_mount(FleshFigure.leg(side)[2]), rubber)
		_build_sleeve(_mount(FleshFigure.arm(side)[0]), side)
	set_crew(0)
	set_mark(Profile.Mark.NONE)
	pose(1.0, 0.0, false, false, false, false, 0.0)


## A holder at the joint of `bone_name`, upright and facing -Z while the body is at rest.
func _mount(bone_name: String) -> Node3D:
	var holder := Node3D.new()
	holder.basis = _figure.rest_basis(bone_name).inverse() * Basis(Vector3.UP, PI)
	_figure.attach(bone_name).add_child(holder)
	return holder


func _build_helmet(head: Node3D, rubber: StandardMaterial3D, steel: StandardMaterial3D) -> void:
	var shell := IndustrialGraphics.surface("chipped_paint", 0.35, Color(0.62, 0.46, 0.16))
	var parts := Node3D.new()
	parts.position.y = 0.012
	head.add_child(parts)
	IndustrialGraphics.ellipsoid(parts, Vector3(0, 0.178, 0.018), Vector3(0.232, 0.168, 0.276), shell)
	IndustrialGraphics.ellipsoid(parts, Vector3(0, 0.160, -0.006), Vector3(0.252, 0.024, 0.338), shell)
	IndustrialGraphics.ellipsoid(parts, Vector3(0, 0.180, 0.018), Vector3(0.238, 0.040, 0.282), _crew)
	IndustrialGraphics.rod(parts, Vector3(0, 0.208, -0.095), Vector3(0, 0.204, -0.136), 0.022, 0.026, rubber, 14)
	IndustrialGraphics.rod(parts, Vector3(0, 0.204, -0.136), Vector3(0, 0.204, -0.139), 0.021, 0.021, steel, 14)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var filter := Vector3(side * 0.045, 0.018, -0.088)
		var outward := Vector3(side * 0.030, -0.014, -0.030)
		IndustrialGraphics.rod(parts, filter, filter + outward, 0.022, 0.030, rubber, 14)
		IndustrialGraphics.rod(parts, filter + outward, filter + outward * 1.35, 0.030, 0.028, steel, 14)
	IndustrialGraphics.merge(parts)


func _build_pack(back: Node3D, rubber: StandardMaterial3D, steel: StandardMaterial3D) -> void:
	var canvas := IndustrialGraphics.surface("coverall", 0.45, Color(0.26, 0.30, 0.25))
	var parts := Node3D.new()
	back.add_child(parts)
	IndustrialGraphics.bezel(parts, Vector3(0, -0.035, 0.225), Vector3(0.300, 0.360, 0.130), 0.045, canvas)
	IndustrialGraphics.bezel(parts, Vector3(0, -0.105, 0.300), Vector3(0.225, 0.150, 0.050), 0.025, canvas)
	var roll := IndustrialGraphics.rod(parts, Vector3(-0.185, 0.178, 0.215), Vector3(0.185, 0.178, 0.215), 0.052, 0.052, canvas, 12)
	roll.name = "Roll"
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		IndustrialGraphics.box(parts, Vector3(side * 0.095, 0.0, 0.292), Vector3(0.026, 0.350, 0.012), rubber)
		IndustrialGraphics.box(parts, Vector3(side * 0.095, 0.045, 0.300), Vector3(0.036, 0.026, 0.012), steel)
	IndustrialGraphics.merge(parts)
	_make_crew_badge(back, Vector3(0, 0.075, 0.298), 0.130)


func _build_belt(waist: Node3D, rubber: StandardMaterial3D, steel: StandardMaterial3D) -> void:
	var canvas := IndustrialGraphics.surface("coverall", 0.45, Color(0.26, 0.30, 0.25))
	var parts := Node3D.new()
	waist.add_child(parts)
	IndustrialGraphics.rod(parts, Vector3(0, 0.075, 0), Vector3(0, 0.118, 0), 0.170, 0.166, rubber, 20).scale.z = 0.80
	IndustrialGraphics.bezel(parts, Vector3(0, 0.096, -0.138), Vector3(0.058, 0.046, 0.016), 0.008, steel)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		IndustrialGraphics.bezel(parts, Vector3(side * 0.165, 0.045, -0.02), Vector3(0.050, 0.120, 0.110), 0.018, canvas)
	IndustrialGraphics.merge(parts)


func _build_boot(ankle: Node3D, rubber: StandardMaterial3D) -> void:
	var parts := Node3D.new()
	ankle.add_child(parts)
	IndustrialGraphics.ellipsoid(parts, Vector3(0, -0.036, -0.078), Vector3(0.108, 0.104, 0.270), rubber)
	IndustrialGraphics.ellipsoid(parts, Vector3(0, -0.022, 0.020), Vector3(0.104, 0.130, 0.130), rubber)
	IndustrialGraphics.bezel(parts, Vector3(0, -0.075, -0.066), Vector3(0.102, 0.276, 0.024), 0.040,
		rubber).rotation.x = PI * 0.5
	IndustrialGraphics.rod(parts, Vector3(0, -0.02, 0.005), Vector3(0, 0.055, -0.006), 0.054, 0.060, rubber, 14)
	IndustrialGraphics.merge(parts)


## The crew colour and the logbook mark, both round the upper arm. The arms point sideways at rest.
func _build_sleeve(shoulder: Node3D, side: float) -> void:
	var along := Vector3.RIGHT * side
	var middle := Vector3(0.0, -0.014, -0.004)
	IndustrialGraphics.rod(shoulder, middle + along * 0.120, middle + along * 0.168, 0.074, 0.071, _crew, 16)
	_mark_bands.append(IndustrialGraphics.rod(shoulder, middle + along * 0.180, middle + along * 0.212, 0.070, 0.068, _mark, 16))


func _make_crew_badge(parent: Node3D, at: Vector3, width: float) -> void:
	IndustrialGraphics.bezel(parent, at, Vector3(width, width * 0.62, 0.012), 0.008, _crew)
	var label := IndustrialGraphics.sign(parent, at + Vector3(0, 0, 0.008), "")
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.shaded = true
	label.pixel_size = width / 85.0
	label.outline_size = 0
	label.modulate = Color("#101817")
	_crew_numbers.append(label)


func set_crew(slot: int) -> void:
	var index := clampi(slot, 0, CREW_COLORS.size() - 1)
	_crew.albedo_color = CREW_COLORS[index] * CREW_PAINT
	_crew.albedo_color.a = 1.0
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
	var blend := 1.0 - exp(-12.0 * delta)
	_pace = lerpf(_pace, clampf(speed / RUN_SPEED, 0.0, 1.0), blend)
	_low = lerpf(_low, float(crouched and not seated), blend)
	_sitting = lerpf(_sitting, float(seated), blend)
	_pitch = lerpf(_pitch, clampf(look_pitch, -0.7, 0.7), blend)
	_raised[0] = lerpf(_raised[0], float(bulky), blend)
	_raised[1] = lerpf(_raised[1], float(bulky or carrying), blend)
	var stride := lerpf(WALK_STRIDE, RUN_STRIDE, _pace) * lerpf(1.0, 0.7, _low)
	# A planted foot must travel back exactly as fast as the body moves on.
	_cycle = fposmod(_cycle + speed * delta * (1.0 - FleshFigure.SWING_SHARE) / stride, 1.0)
	_hips = lerpf(lerpf(STANDING, CROUCHED, _low), SEATED, _sitting)
	var bob := cos(_cycle * TAU * 2.0) * 0.022 * _pace
	var lean := Basis(Vector3.RIGHT, -lerpf(0.03 + 0.16 * _pace, 0.62, _low) * (1.0 - _sitting))
	var hips := Vector3(0.0, _hips - 0.02 * _pace + bob, 0.10 * _low)
	_figure.stand(hips, lean)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		_pose_leg(side, stride)
		_pose_arm(side, hips, lean, bulky)
	var level := 0.45 * _low + 0.10 * _pace
	_figure.turn("neck_01", Vector3.RIGHT, level + _pitch * 0.4)
	_figure.turn("Head", Vector3.RIGHT, 0.04 + _pitch * 0.6)


func _pose_leg(side: float, stride: float) -> void:
	var leg := FleshFigure.leg(side)
	var moving := smoothstep(0.02, 0.12, _pace) * (1.0 - _sitting)
	var step := FleshFigure.step(_cycle + (0.5 if side > 0.0 else 0.0), stride, lerpf(0.09, 0.24, _pace)) * moving
	var at := Vector3(side * STANCE, FOOT_HEIGHT + step.y, 0.03 - step.x)
	at = at.lerp(Vector3(side * 0.13, FOOT_HEIGHT, -0.40), _sitting)
	# Crouching, one foot stays in front so the knees do not meet.
	at.z += (0.16 if side > 0.0 else -0.12) * _low * (1.0 - moving)
	_figure.plant(leg, at, Vector3(side * (0.12 + 0.35 * _low), 0.0, -1.0))
	_figure.aim(leg[2], leg[3], Vector3(side * 0.10, -0.50 - step.y * 2.0, -1.0))


func _pose_arm(side: float, hips: Vector3, lean: Basis, bulky: bool) -> void:
	var raised := _raised[0 if side < 0.0 else 1]
	var swing := sin((_cycle + (0.0 if side > 0.0 else 0.5)) * TAU) * (0.06 + 0.30 * _pace) * smoothstep(0.02, 0.12, _pace)
	var hanging := hips + lean * Vector3(side * 0.285, 0.055 + absf(swing) * 0.35 + 0.05 * _pace, -0.06 - swing)
	hanging = hanging.lerp(hips + Vector3(side * 0.13, 0.13, -0.33), maxf(_sitting, _low * 0.85))
	var hold := (BULKY_HOLD if bulky else HOLD) * Vector3(side, 1.0, 1.0)
	var target := hanging.lerp(hips + Vector3.UP * EYES + Basis(Vector3.RIGHT, _pitch) * hold, raised)
	_figure.plant(FleshFigure.arm(side), target, Vector3(side * 0.45, -0.5 * raised, 1.0 - raised * 0.6))
	# Hanging, the palms face the thighs; raised, they face the floor.
	_figure.curl(side, Vector3.BACK, -side * 0.38 * (1.0 - raised))
	_figure.curl(side, Vector3.RIGHT, -0.55 * raised)
