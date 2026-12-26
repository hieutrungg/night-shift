class_name PipeCrawler
extends IndustrialThreat
## It can pursue crew in the basin only, and returns to its pipe when the water falls.

enum State { HIDDEN, EMERGING, HUNTING, RETREATING }

const HUNT_SPEED: float = 2.9
const SOLO_SPEED: float = 2.25
const RETURN_SPEED: float = 3.15
const CATCH_RANGE: float = 0.92
const SHORE_MARGIN: float = 0.38
## Places of the hands and feet beside the body, and the size of one crawling step.
const HAND_PLACE: Vector3 = Vector3(0.40, 0.06, -0.62)
const FOOT_PLACE: Vector3 = Vector3(0.36, 0.08, 0.62)
const STEP_LENGTH: float = 0.34
const STEP_LIFT: float = 0.14
const HAIR_STRANDS: int = 16
## Half the angle left open in front of the face, in radians.
const HAIR_PARTING: float = 0.42

var water: PumpWaterCycle
var pipe_mouth: Vector3

var _body: FleshFigure
var _hair: Node3D


func begin_hunt() -> void:
	_return_to_pipe()


func hunt(delta: float) -> void:
	match water.phase:
		PumpWaterCycle.Phase.LOW:
			if phase != State.HIDDEN:
				_return_to_pipe()
		PumpWaterCycle.Phase.RISING:
			if phase != State.EMERGING:
				publish(State.EMERGING, true)
			move_towards(pipe_mouth + Vector3(-0.95, 0.0, 0.0), 0.76, delta)
		PumpWaterCycle.Phase.HIGH:
			if phase != State.HUNTING:
				publish(State.HUNTING)
			_hunt_basin(delta)
		PumpWaterCycle.Phase.FALLING:
			if phase != State.RETREATING:
				publish(State.RETREATING)
			move_towards(pipe_mouth, RETURN_SPEED, delta)


func end_hunt() -> void:
	_return_to_pipe()


func can_be_struck() -> bool:
	return phase != State.HIDDEN and super.can_be_struck()


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 0.43, 0), Vector3(0, 0.34, -0.37)]


func _return_to_pipe() -> void:
	global_position = pipe_mouth
	rotation.y = PI * 0.5
	velocity = Vector3.ZERO
	publish(State.HIDDEN, true)


func _hunt_basin(delta: float) -> void:
	var target: Player
	var nearest := INF
	for player in level.get_players():
		var spot := player.global_position
		if player.is_dead or player.seat_index >= 0 or not water.contains(spot) or spot.y > PumpWaterCycle.HIGH_HEIGHT:
			continue
		var distance := global_position.distance_squared_to(spot)
		if distance < nearest and clear_to(spot + Vector3.UP * EYE_HEIGHT):
			nearest = distance
			target = player
	var aim := Vector3(water.basin.get_center().x + 1.7, 0.0, pipe_mouth.z)
	if target != null:
		if can_catch(target, CATCH_RANGE):
			level.kill_player(target.get_peer_id())
			return
		aim = target.global_position
	var route := water.basin.grow(-SHORE_MARGIN)
	aim.x = clampf(aim.x, route.position.x, route.end.x)
	aim.z = clampf(aim.z, route.position.y, route.end.y)
	move_towards(aim, SOLO_SPEED if Net.is_solo else HUNT_SPEED, delta)


## A drowned worker on all fours, face hidden behind wet hair.
func build_rig() -> void:
	_body = FleshFigure.new()
	_body.skin = "drowned_skin"
	_body.face = "face_drowned"
	_body.tint = Color(0.46, 0.50, 0.50)
	_body.roughness = 0.28
	_body.arm_stretch = 1.32
	_body.leg_stretch = 1.08
	_body.finger_stretch = 1.5
	_body.neck_stretch = 1.5
	_body.jaw_drop = 0.06
	_rig.add_child(_body)
	_build_hair()
	_rig.hide()


## Strands hang straight down from the scalp whichever way the head turns.
func _build_hair() -> void:
	_hair = Node3D.new()
	_body.add_child(_hair)
	var wet := IndustrialGraphics.material(Color(0.012, 0.014, 0.013))
	wet.roughness = 0.55
	wet.metallic_specular = 0.2
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	for index in HAIR_STRANDS:
		var side := -1.0 if index % 2 == 0 else 1.0
		var angle := side * lerpf(HAIR_PARTING, 2.7, float(index) / (HAIR_STRANDS - 1))
		var root := Vector3(sin(angle) * 0.085, 0.05, -cos(angle) * 0.10 - 0.01)
		var across := Vector3(cos(angle), 0.0, sin(angle)) * 0.021
		var length := 0.24 + 0.09 * sin(index * 2.3)
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for row in 6:
			var down := float(row) / 5.0
			var at := root * (1.0 + 0.25 * sin(down * PI)) + Vector3(sin(index * 1.7 + down * 3.0) * 0.012, 0.0, 0.0)
			at.y = root.y - length * down
			left.append(at - across * (1.0 - down * 0.8))
			right.append(at + across * (1.0 - down * 0.8))
		IndustrialGraphics.cloth_panel(_hair, left, right, wet)


func update_pose() -> void:
	if phase == State.HIDDEN:
		return
	var hunting := phase == State.HUNTING
	var pace := elapsed * (1.9 if hunting else 0.8)
	var rise := clampf(elapsed / 2.5, 0.0, 1.0) if phase == State.EMERGING else 1.0
	_rig.position.y = -0.2 * (1.0 - rise)
	var sway := sin(pace * TAU) * 0.10
	_body.stand(Vector3(sway * 0.25, 0.40, 0.36), Basis(Vector3.UP, sway) * Basis(Vector3.RIGHT, -1.36))
	_body.turn("spine_02", Vector3.UP, -sway * 1.6)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var phase_offset := 0.0 if side < 0.0 else 0.5
		_place_limb(FleshFigure.arm(side), side, HAND_PLACE, pace + phase_offset, Vector3(side, 1.2, 0.35))
		_place_limb(FleshFigure.leg(side), side, FOOT_PLACE, pace + phase_offset + 0.5, Vector3(side, 0.9, -0.5))
	# The neck folds back so the face stays on its prey; the head ticks from side to side.
	_body.turn("neck_01", Vector3.RIGHT, 0.95)
	_body.turn("Head", Vector3.RIGHT, 0.75)
	_body.turn("Head", Vector3.BACK, 0.35 + sin(elapsed * 1.7) * 0.2 + (sin(elapsed * 23.0) * 0.05 if hunting else 0.0))
	_hair.position = _body.joint("Head") + Vector3(0.0, 0.12, -0.05)


func _place_limb(limb: PackedStringArray, side: float, place: Vector3, cycle: float, bend: Vector3) -> void:
	var step := FleshFigure.step(cycle, STEP_LENGTH, STEP_LIFT)
	_body.plant(limb, Vector3(place.x * side, place.y + step.y, place.z - step.x), bend)
	_body.aim(limb[2], limb[3], Vector3(side * 0.35, -0.12 - step.y, -1.0))


func phase_changed() -> void:
	_rig.visible = phase != State.HIDDEN
	if phase == State.EMERGING:
		Sfx.play_at(self, Sfx.thud(), global_position, -4.0)
