class_name SeamStalker
extends IndustrialThreat
## The warning is tied to the actual door being used, on every peer.

enum State { DORMANT, LATCHED, WARNING, CHASING, RETURNING }

const WARNING_SEC: float = 1.35
const SOLO_WARNING_SEC: float = 1.9
const CHASE_SEC: float = 5.0
const CHASE_SPEED: float = 3.35
const SHIFT_SPEED: float = 2.0
const LATCH_SEC: float = 14.0
const DOOR_HOLD_SEC: float = 10.0
const CATCH_REACH: float = 0.88
const MAX_CHASE_DISTANCE: float = 11.0
const PATH_REFRESH_SEC: float = 0.2
const CLOSE_CLEARANCE: Vector2 = Vector2(0.88, 1.02)
const TRANSFER_HALF_WIDTH: float = 0.42
const TRANSFER_HALF_DEPTH: float = 0.44

var doors: Array[Door] = []
var anchors: Array[Vector3] = []
var _guard: int = 0
var _closes_in: Array[float] = [0.0, 0.0]
var _target_id: int = 0
var _next_path: float = 0.0
var _agent: NavigationAgent3D
var _arms: Array[Node3D] = []
var _seam: Node3D
var _thread: StandardMaterial3D
var _false_sign: Node3D


func _ready() -> void:
	super._ready()
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.25
	_agent.target_desired_distance = 0.5
	add_child(_agent)
	for index in doors.size():
		doors[index].host_request_filter = _try_gate.bind(index)
		doors[index].toggled.connect(_on_gate_toggled.bind(index))


func begin_hunt() -> void:
	_guard = posmod(Net.layout_seed, doors.size())
	position = anchors[_guard]
	rotation.y = PI
	publish(State.LATCHED, true)


func hunt(delta: float) -> void:
	match phase:
		State.LATCHED:
			if elapsed >= LATCH_SEC and not doors[1 - _guard].is_open:
				_start_return()
		State.WARNING:
			if elapsed >= (SOLO_WARNING_SEC if Net.is_solo else WARNING_SEC):
				_next_path = 0.0
				publish(State.CHASING)
		State.CHASING: _chase(delta)
		State.RETURNING: _return_to_door(delta)


func transfer_passage(index: int) -> Rect2:
	var center := doors[index].to_global(Vector3(0.45, 0.0, 0.0))
	return Rect2(center.x - TRANSFER_HALF_WIDTH, center.z - TRANSFER_HALF_DEPTH,
		TRANSFER_HALF_WIDTH * 2.0, TRANSFER_HALF_DEPTH * 2.0)


func is_clear_transfer(index: int) -> bool:
	return (index != _guard or health.is_defeated()) and doors[index].is_open


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 1.11, 0), Vector3(0, 0.67, -0.16), Vector3(0, 1.57, 0)]


func update_environment(delta: float) -> void:
	_tick_gates(delta)


func _try_gate(player: Player, opening: bool, index: int) -> bool:
	if not multiplayer.is_server() or not round_manager.is_playing() or player.seat_index >= 0:
		return false
	if not opening:
		return _clear_gate(index)
	if not health.is_defeated() and index == _guard and phase in [State.LATCHED, State.WARNING]:
		if phase == State.LATCHED:
			_target_id = player.get_peer_id()
			face(player.global_position)
			publish(State.WARNING, true)
		return false
	return true


func _chase(delta: float) -> void:
	var target := Player.find_by_peer(get_tree(), _target_id)
	if target == null or target.is_dead or target.seat_index >= 0 or elapsed >= CHASE_SEC \
			or target.global_position.distance_to(anchors[_guard]) > MAX_CHASE_DISTANCE:
		_start_return()
		return
	if can_catch(target, CATCH_REACH):
		level.kill_player(target.get_peer_id())
		_start_return()
		return
	var speed := CHASE_SPEED * (0.84 if Net.is_solo else 1.0)
	_advance_path(target.global_position, speed, delta)


func _start_return() -> void:
	_target_id = 0
	_guard = 1 - _guard
	_next_path = 0.0
	publish(State.RETURNING)


func _return_to_door(delta: float) -> void:
	if _advance_path(anchors[_guard], SHIFT_SPEED, delta) and not doors[_guard].is_open:
		rotation.y = PI
		publish(State.LATCHED, true)


func _advance_path(goal: Vector3, speed: float, delta: float) -> bool:
	var flat_goal := Vector3(goal.x, global_position.y, goal.z)
	if global_position.distance_squared_to(flat_goal) <= ARRIVE_DISTANCE * ARRIVE_DISTANCE:
		return true
	if clear_to(flat_goal + Vector3.UP * EYE_HEIGHT):
		return move_towards(flat_goal, speed, delta)
	_next_path -= delta
	if _next_path <= 0.0:
		_next_path = PATH_REFRESH_SEC
		_agent.target_position = flat_goal
	var point := _agent.get_next_path_position()
	move_towards(point, speed, delta)
	return false


func _on_gate_toggled(opening: bool, index: int) -> void:
	if not multiplayer.is_server():
		return
	_closes_in[index] = DOOR_HOLD_SEC if opening else 0.0


func _tick_gates(delta: float) -> void:
	for index in doors.size():
		if not doors[index].is_open:
			continue
		_closes_in[index] = maxf(_closes_in[index] - delta, 0.0)
		if _closes_in[index] <= 0.0 and _clear_gate(index):
			doors[index].close_by_host()


func _clear_gate(index: int) -> bool:
	var center := anchors[index] - Vector3(0.0, 0.0, 0.37)
	for player in level.get_players():
		if not player.is_dead and _near_gate(player.global_position, center):
			return false
	for item in level.get_items():
		if not item.is_queued_for_deletion() and _near_gate(item.global_position, center):
			return false
	return true


func _near_gate(point: Vector3, center: Vector3) -> bool:
	return absf(point.x - center.x) <= CLOSE_CLEARANCE.x and absf(point.z - center.z) <= CLOSE_CLEARANCE.y


func build_rig() -> void:
	var cloth := IndustrialGraphics.textured_material(Color(0.39, 0.42, 0.39), IndustrialGraphics.Finish.TEXTILE)
	var lining := IndustrialGraphics.textured_material(Color(0.27, 0.29, 0.27), IndustrialGraphics.Finish.TEXTILE)
	var bone := IndustrialGraphics.material(Color(0.62, 0.55, 0.43))
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	lining.cull_mode = BaseMaterial3D.CULL_DISABLED
	_thread = IndustrialGraphics.material(Color(1.0, 0.35, 0.21), 0.44)
	_build_coat(cloth, lining)
	_build_seam()
	for side: float in [-1.0, 1.0]:
		for height: float in [0.78, 1.61]:
			_arms.append(_build_arm(side, height, lining, bone))
	_build_sign(bone)


func _build_coat(cloth: StandardMaterial3D, lining: StandardMaterial3D) -> void:
	IndustrialGraphics.ellipsoid(_rig, Vector3(0.0, 1.25, 0.015), Vector3(0.45, 1.34, 0.32), lining)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0.0, 1.92, 0.02), Vector3(0.36, 0.40, 0.31), cloth)
	var void_surface := IndustrialGraphics.material(Color(0.035, 0.042, 0.035))
	IndustrialGraphics.ellipsoid(_rig, Vector3(0.0, 1.9, -0.116), Vector3(0.21, 0.23, 0.07), void_surface)
	for index in 7:
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		var fold := (index - 3) * 0.079
		var edge := absf(float(index - 3)) * 0.019
		for row in 6:
			var fraction := float(row) / 5.0
			var hem := 0.14 + sin(index * 2.9) * 0.13
			var y := lerpf(1.86 - edge, hem, fraction)
			var x := fold * lerpf(0.73, 1.48, fraction)
			var z := -0.14 + edge + sin(fraction * 9.0 + index * 1.3) * 0.052
			left.append(Vector3(x - 0.057, y, z + 0.048))
			right.append(Vector3(x + 0.057, y - fraction * 0.076, z - 0.021))
		IndustrialGraphics.cloth_panel(_rig, left, right, lining if index % 3 == 0 else cloth)


func _build_seam() -> void:
	_seam = Node3D.new()
	_seam.name = "MovingSeam"
	_rig.add_child(_seam)
	for index in 16:
		var position_on_coat := Vector3(sin(index * 0.84) * 0.034, 0.24 + index * 0.103, -0.204)
		var diagonal := Vector3(0.028, 0.028 if index % 2 == 0 else -0.028, -0.005)
		IndustrialGraphics.rod(_seam, position_on_coat - diagonal, position_on_coat + diagonal, 0.007, 0.006, _thread, 6)


func _build_arm(side: float, height: float, cloth: StandardMaterial3D, bone: StandardMaterial3D) -> Node3D:
	var joint := Node3D.new()
	joint.name = "Arm%d" % _arms.size()
	joint.position = Vector3(side * 0.18, height, 0.01)
	_rig.add_child(joint)
	var elbow := Vector3(side * 0.21, -0.27, 0.035)
	var wrist := Vector3(side * 0.15, -0.53, -0.11)
	IndustrialGraphics.ellipsoid(joint, Vector3.ZERO, Vector3(0.16, 0.19, 0.14), cloth)
	IndustrialGraphics.rod(joint, Vector3.ZERO, elbow, 0.098, 0.058, cloth, 9)
	IndustrialGraphics.rod(joint, elbow, wrist, 0.055, 0.036, cloth, 9)
	IndustrialGraphics.ellipsoid(joint, wrist, Vector3(0.115, 0.11, 0.075), bone)
	for index in 3:
		var start := wrist + Vector3((index - 1.0) * 0.037, -0.025, -0.003)
		var end := start + Vector3(side * 0.042, -0.105 - index * 0.01, -0.042)
		IndustrialGraphics.rod(joint, start, end, 0.019, 0.01, bone, 6)
	return joint


func _build_sign(bone: StandardMaterial3D) -> void:
	_false_sign = Node3D.new()
	_false_sign.name = "FalseSign"
	_false_sign.position = Vector3(0.12, 1.60, -0.195)
	_false_sign.rotation.z = -0.08
	_rig.add_child(_false_sign)
	var bezel := IndustrialGraphics.material(Color(0.16, 0.19, 0.16))
	var green := IndustrialGraphics.material(Color(0.095, 0.36, 0.25), 0.49)
	IndustrialGraphics.box(_false_sign, Vector3.ZERO, Vector3(0.84, 0.30, 0.072), bezel)
	IndustrialGraphics.box(_false_sign, Vector3(0.0, 0.0, -0.037), Vector3(0.78, 0.24, 0.017), green)
	var label := IndustrialGraphics.sign(_false_sign, Vector3(0.0, 0.0, -0.051), "WORLD_FALSE_EXIT", PI)
	label.modulate = Color(0.9, 1.0, 0.82)
	for index in 3:
		var grip := Vector3(0.31 + 0.03 * index, 0.11, -0.06)
		IndustrialGraphics.rod(_false_sign, grip, grip - Vector3(0.0, 0.1, 0.0), 0.018, 0.021, bone, 6)


func update_pose() -> void:
	var latched := phase in [State.LATCHED, State.DORMANT]
	var active := phase in [State.CHASING, State.RETURNING]
	_false_sign.visible = phase in [State.LATCHED, State.WARNING]
	_rig.scale = Vector3(0.58, 1.0, 0.74) if latched else Vector3.ONE
	_rig.rotation.x = 0.62 if active else 0.0
	_seam.position.x = sin(elapsed * (15.0 if phase == State.WARNING else 3.0)) * 0.027
	_thread.emission_energy_multiplier = 0.42 + absf(sin(elapsed * 13.0)) * 1.4 if phase == State.WARNING else 0.44
	for index in _arms.size():
		var side := -1.0 if index < 2 else 1.0
		_arms[index].rotation.z = side * (0.95 + sin(elapsed * 15.0 + index) * 0.27) if active else side * 0.08


func phase_changed() -> void:
	if phase == State.WARNING:
		Sfx.play_at(self, Sfx.seam_tear(), global_position)
