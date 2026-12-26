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
const BODY_SIZE: float = 1.13
const HIP_HEIGHT: float = 1.10
## Second pair of arms, relative to the first.
const EXTRA_DROP: float = 0.27
## Where the four hands hold the door frame: half the opening and a height per pair.
const FRAME_GRIP: float = 0.46
const GRIP_HEIGHTS: Array[float] = [2.04, 0.68]
const STRIDE: float = 0.75
const STRIDE_LIFT: float = 0.22

var doors: Array[Door] = []
var anchors: Array[Vector3] = []
var _guard: int = 0
var _closes_in: Array[float] = [0.0, 0.0]
var _target_id: int = 0
var _next_path: float = 0.0
var _agent: NavigationAgent3D
var _body: FleshFigure
## Same body, arms only: the second pair.
var _extra: FleshFigure
var _seam: Node3D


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


## A sewn-up body with four arms, far too tall for the door it hangs in.
func build_rig() -> void:
	_body = _new_figure()
	_extra = _new_figure()
	_extra.only_arms = true
	_rig.add_child(_body)
	_rig.add_child(_extra)
	_build_seam()


func _new_figure() -> FleshFigure:
	var figure := FleshFigure.new()
	figure.skin = "stitched_hide"
	figure.face = "face_sewn"
	figure.tint = Color(0.50, 0.47, 0.43)
	figure.roughness = 0.85
	figure.size = BODY_SIZE
	figure.thinness = 1.3
	figure.arm_stretch = 1.4
	figure.leg_stretch = 1.12
	figure.finger_stretch = 1.9
	figure.neck_stretch = 1.4
	figure.jaw_drop = 0.02
	return figure


## The clue: dark stitches on the frame beside it that jerk while it holds the door.
func _build_seam() -> void:
	var thread := IndustrialGraphics.material(Color(0.10, 0.018, 0.014))
	_seam = Node3D.new()
	_seam.name = "MovingSeam"
	_rig.add_child(_seam)
	for side: float in [-1.0, 1.0]:
		for index in 18:
			var at := Vector3(side * (0.53 + sin(index * 0.84) * 0.02), 0.2 + index * 0.112, -0.15)
			var slant := Vector3(0.04, 0.03 if index % 2 == 0 else -0.03, 0.0)
			IndustrialGraphics.rod(_seam, at - slant, at + slant, 0.008, 0.008, thread, 5)


func update_pose() -> void:
	var active := phase in [State.CHASING, State.RETURNING]
	_seam.visible = not active
	# Still, then one hard twitch: easier to miss than a steady wave, worse once noticed.
	var beat := fposmod(elapsed, 1.6 if phase != State.WARNING else 0.22)
	_seam.position.y = sin(beat * 70.0) * 0.018 * exp(-beat * 9.0)
	if active:
		_pose_run()
	else:
		_pose_latched()


func _pose_latched() -> void:
	var warning := phase == State.WARNING
	var shiver := sin(elapsed * 47.0) * 0.02 if warning else 0.0
	var hips := Vector3(shiver, HIP_HEIGHT - 0.14, 0.10)
	_body.stand(hips, Basis(Vector3.RIGHT, 0.06))
	_extra.stand(hips + Vector3.DOWN * EXTRA_DROP, Basis(Vector3.RIGHT, 0.06))
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var leg := FleshFigure.leg(side)
		_body.plant(leg, Vector3(side * 0.16, 0.10, 0.06), Vector3(side * 0.3, 0.0, -1.0))
		_body.aim(leg[2], leg[3], Vector3(side * 0.3, -0.35, -1.0))
		_grip(_body, side, GRIP_HEIGHTS[0], Vector3(side, 0.0, 0.4))
		_grip(_extra, side, GRIP_HEIGHTS[1], Vector3(side, 0.3, 0.6))
	# Asleep it hangs its head; woken, the head snaps up at whoever touched the door.
	_body.turn("neck_01", Vector3.RIGHT, 0.1 if warning else -0.45)
	_body.turn("Head", Vector3.BACK, 0.95 if warning else 0.35)
	_body.turn("Head", Vector3.RIGHT, shiver * 4.0 - (0.0 if warning else 0.25))


## Long fingers folded around the edge of the door frame.
func _grip(figure: FleshFigure, side: float, height: float, bend: Vector3) -> void:
	var limb := FleshFigure.arm(side)
	figure.plant(limb, Vector3(side * (FRAME_GRIP - 0.05), height, -0.10), bend)
	# The hand goes on past the edge, along the arm.
	var upwards := signf(height - 1.4)
	figure.aim(limb[2], limb[3], Vector3(side * 0.75, upwards * 0.65, -0.25))
	figure.curl(side, Vector3.BACK, -side * upwards * 0.3)


func _pose_run() -> void:
	var pace := elapsed * (1.75 if phase == State.CHASING else 1.0)
	var hips := Vector3(0.0, HIP_HEIGHT - 0.16 + absf(sin(pace * TAU)) * 0.05, 0.22)
	var lean := Basis(Vector3.RIGHT, -0.75)
	_body.stand(hips, lean)
	_extra.stand(hips - lean.y * EXTRA_DROP, lean)
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var offset := 0.0 if side < 0.0 else 0.5
		var step := FleshFigure.step(pace + offset, STRIDE, STRIDE_LIFT)
		var leg := FleshFigure.leg(side)
		_body.plant(leg, Vector3(side * 0.13, 0.10 + step.y, 0.12 - step.x), Vector3(side * 0.2, 0.2, -1.0))
		_body.aim(leg[2], leg[3], Vector3(0.0, -0.25 - step.y, -1.0))
		var claw := sin(elapsed * 11.0 + side * 1.3) * 0.12
		_reach(_body, side, Vector3(side * 0.34, 1.45 + claw, -1.05), Vector3(side, 0.7, 0.0))
		_reach(_extra, side, Vector3(side * 0.50, 0.78 - claw, -0.72), Vector3(side, 0.2, 0.6))
	_body.turn("neck_01", Vector3.RIGHT, 0.55)
	_body.turn("Head", Vector3.BACK, 0.6 + sin(elapsed * 19.0) * 0.08)


func _reach(figure: FleshFigure, side: float, target: Vector3, bend: Vector3) -> void:
	var limb := FleshFigure.arm(side)
	figure.plant(limb, target, bend)
	figure.aim(limb[2], limb[3], Vector3(-side * 0.15, 0.25, -1.0))
	figure.curl(side, Vector3.RIGHT, -0.25)


func phase_changed() -> void:
	if phase == State.WARNING:
		Sfx.play_at(self, Sfx.seam_tear(), global_position)
