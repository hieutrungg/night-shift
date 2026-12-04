class_name PipeCrawler
extends IndustrialThreat
## It can pursue crew in the basin only, and returns to its pipe when the water falls.

enum State { HIDDEN, EMERGING, HUNTING, RETREATING }

const HUNT_SPEED: float = 2.9
const SOLO_SPEED: float = 2.25
const RETURN_SPEED: float = 3.15
const CATCH_RANGE: float = 0.92
const SHORE_MARGIN: float = 0.38

var water: PumpWaterCycle
var pipe_mouth: Vector3

var _feet: Array[Node3D] = []
var _tail: Node3D
var _eyes: StandardMaterial3D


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


func build_rig() -> void:
	var hide := IndustrialGraphics.textured_material(Color("#354b46"), IndustrialGraphics.Finish.WORKWEAR)
	var membrane := IndustrialGraphics.material(Color("#526f67"))
	var bone := IndustrialGraphics.material(Color("#a28d67"))
	var sockets := IndustrialGraphics.material(Color("#182728"))
	_eyes = IndustrialGraphics.material(Color("#e8b16a"), 0.60)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.34, 0.10), Vector3(0.61, 0.51, 1.16), hide)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.38, -0.42), Vector3(0.47, 0.36, 0.60), hide)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.31, -0.66), Vector3(0.37, 0.17, 0.39), sockets)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.207, -0.65), Vector3(0.31, 0.12, 0.40), membrane)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.ellipsoid(_rig, Vector3(side * 0.155, 0.487, -0.60), Vector3(0.116, 0.078, 0.121), sockets)
		IndustrialGraphics.ellipsoid(_rig, Vector3(side * 0.16, 0.486, -0.653), Vector3(0.067, 0.029, 0.039), _eyes)
		for index in 3:
			var z := -0.65 - index * 0.063
			var x := side * (0.142 - index * 0.012)
			IndustrialGraphics.rod(_rig, Vector3(x, 0.307, z), Vector3(x, 0.247, z - 0.018),
				0.018, 0.007, bone, 6)
		for gill in 3:
			var fin := IndustrialGraphics.box(_rig, Vector3(side * 0.255, 0.40, -0.22 + gill * 0.10),
				Vector3(0.055, 0.14, 0.032), membrane)
			fin.rotation.x = -0.33
		_build_foot(side, -0.34, hide, membrane, bone)
		_build_foot(side, 0.39, hide, membrane, bone)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.29, 0.57)
	_rig.add_child(_tail)
	IndustrialGraphics.rod(_tail, Vector3.ZERO, Vector3(0, -0.085, 0.59), 0.134, 0.031, hide, 9)
	IndustrialGraphics.ellipsoid(_tail, Vector3(0, -0.078, 0.54), Vector3(0.10, 0.14, 0.27), membrane)
	_rig.hide()


func _build_foot(side: float, z: float, hide: StandardMaterial3D,
		membrane: StandardMaterial3D, bone: StandardMaterial3D) -> void:
	var limb := Node3D.new()
	limb.position = Vector3(side * 0.23, 0.30, z)
	_rig.add_child(limb)
	_feet.append(limb)
	var knee := Vector3(side * 0.24, 0.015, 0.14)
	var wrist := Vector3(side * 0.35, -0.24, -0.06)
	IndustrialGraphics.rod(limb, Vector3.ZERO, knee, 0.098, 0.087, hide)
	IndustrialGraphics.rod(limb, knee, wrist, 0.083, 0.051, membrane)
	IndustrialGraphics.ellipsoid(limb, wrist + Vector3(0, -0.013, -0.06), Vector3(0.31, 0.062, 0.26), membrane)
	for toe in 3:
		var spread := float(toe - 1) * 0.115
		var tip := wrist + Vector3(spread, -0.021, -0.228 + absf(spread) * 0.55)
		IndustrialGraphics.rod(limb, wrist + Vector3(spread * 0.47, 0.0, -0.038), tip, 0.027, 0.009, bone, 7)


func update_pose() -> void:
	if phase == State.HIDDEN:
		return
	var pace := 9.2 if phase == State.HUNTING else 4.2
	var bob := sin(elapsed * pace * 2.0) * 0.026
	_rig.position.y = bob + (-0.20 * (1.0 - clampf(elapsed / 2.5, 0, 1)) if phase == State.EMERGING else 0.0)
	for index in _feet.size():
		_feet[index].rotation.x = sin(elapsed * pace + (index % 3) * PI) * 0.34
	_tail.rotation.y = sin(elapsed * 4.2) * 0.32


func phase_changed() -> void:
	_rig.visible = phase != State.HIDDEN
	_eyes.emission_energy_multiplier = 1.12 if phase == State.HUNTING else 0.49
	if phase == State.EMERGING:
		Sfx.play_at(self, Sfx.thud(), global_position, -4.0)
