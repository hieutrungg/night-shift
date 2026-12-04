class_name FloorListener
extends IndustrialThreat
## Blind scrap-yard creature. It hunts the spot where someone ran or landed on
## metal floor, turning its head towards the noise before it charges there.

enum State { DORMANT, LISTENING, TURNING, CHARGING, SEARCHING, RETURNING }

const TURN_SEC: float = 1.1
const SOLO_TURN_SEC: float = 1.6
const CHARGE_SPEED: float = 6.4
const SOLO_CHARGE_SPEED: float = 5.0
const CRAWL_SPEED: float = 1.5
const TURN_RATE: float = 5.0
const SEARCH_SEC: float = 3.5
const CATCH_RANGE: float = 1.0
## A worker who brushes against it while it rests is noise too.
const TOUCH_RANGE: float = 1.4
## Movement is averaged over this window: remote positions arrive in steps.
const SAMPLE_SEC: float = 0.25
## Average fall speed (m/s) over one window that counts as a hard landing.
const LANDING_SPEED: float = 1.8
## Faster than any worker moves: a respawn or leaving a seat, not a footstep.
const TELEPORT_SPEED: float = 12.0
const DOOR_REACH: float = 1.3
const EYES_CALM: Color = Color("#7fb6a3")
const EYES_ALERT: Color = Color("#ff5a3c")

class Trace:
	var start: Vector3
	var elapsed: float
	var falling: bool

var den: Vector3
var metal_zones: Array[Rect2] = []
## The early-shift variant wakes it sooner.
var wake_scale: float = 1.0

var _target: Vector3
var _path: PackedVector3Array = []
var _path_index: int = 0
var _traces: Dictionary[int, Trace] = {}
var _head: Node3D
var _ears: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _eyes: StandardMaterial3D


func is_noisy_floor(at: Vector3) -> bool:
	var flat := Vector2(at.x, at.z)
	for zone in metal_zones:
		if zone.has_point(flat):
			return true
	return false


func begin_hunt() -> void:
	_traces.clear()
	publish(State.DORMANT)


func hunt(delta: float) -> void:
	var noise := _listen(delta)
	match phase:
		State.DORMANT:
			var wake := GameConfig.SOLO_LISTENER_WAKE_DELAY_SEC if Net.is_solo else GameConfig.LISTENER_WAKE_DELAY_SEC
			if elapsed >= wake * wake_scale:
				publish(State.LISTENING)
		State.LISTENING, State.RETURNING:
			if noise != Vector3.INF:
				_alert(noise)
			elif phase == State.RETURNING and _follow(CRAWL_SPEED, delta):
				publish(State.LISTENING, true)
		State.TURNING:
			_turn_towards(_target, delta)
			if elapsed >= (SOLO_TURN_SEC if Net.is_solo else TURN_SEC):
				_route_to(_target)
				publish(State.CHARGING)
		State.CHARGING:
			if noise != Vector3.INF:
				_target = noise
				_route_to(noise)
			_catch_nearby()
			if _follow(SOLO_CHARGE_SPEED if Net.is_solo else CHARGE_SPEED, delta):
				publish(State.SEARCHING)
		State.SEARCHING:
			_catch_nearby()
			rotation.y += delta * 1.6
			if noise != Vector3.INF:
				_alert(noise)
			elif elapsed >= SEARCH_SEC:
				_route_to(den)
				publish(State.RETURNING)


func end_hunt() -> void:
	global_position = den
	velocity = Vector3.ZERO
	_path.clear()
	super.end_hunt()


func melee_hit_count() -> int:
	return GameConfig.LISTENER_HITS


func can_be_struck() -> bool:
	return phase != State.DORMANT and super.can_be_struck()


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 0.42, 0), Vector3(0, 0.55, -0.62)]


func _alert(noise: Vector3) -> void:
	_target = noise
	velocity = Vector3.ZERO
	publish(State.TURNING)


## Returns where a noise came from this frame, or Vector3.INF.
func _listen(delta: float) -> Vector3:
	var heard := Vector3.INF
	for player in level.get_players():
		var peer := player.get_peer_id()
		if player.is_dead or player.seat_index >= 0:
			_traces.erase(peer)
			continue
		var at := player.global_position
		if phase in [State.LISTENING, State.RETURNING] and at.distance_to(global_position) < TOUCH_RANGE:
			heard = at
		var trace: Trace = _traces.get(peer)
		if trace == null:
			trace = Trace.new()
			trace.start = at
			_traces[peer] = trace
		trace.elapsed += delta
		if trace.elapsed < SAMPLE_SEC:
			continue
		var travel := (at - trace.start) / trace.elapsed
		var landed := trace.falling and travel.y > -0.2 and at.y < 0.3
		var flat_speed := Vector2(travel.x, travel.z).length()
		var running := flat_speed > GameConfig.LISTENER_RUN_SPEED and flat_speed < TELEPORT_SPEED
		if (running or landed) and is_noisy_floor(at):
			heard = at
		trace.falling = travel.y < -LANDING_SPEED
		trace.start = at
		trace.elapsed = 0.0
	return heard


func _catch_nearby() -> void:
	for player in level.get_players():
		if can_catch(player, CATCH_RANGE):
			level.kill_player(player.get_peer_id())


func _route_to(point: Vector3) -> void:
	_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, point, true)
	if _path.is_empty():
		_path = PackedVector3Array([point])
	_path_index = 0


## True once the last waypoint is reached.
func _follow(speed: float, delta: float) -> bool:
	_open_doors_ahead()
	while _path_index < _path.size():
		var waypoint := _path[_path_index]
		waypoint.y = global_position.y
		if not move_towards(waypoint, speed, delta):
			return false
		_path_index += 1
	return true


func _open_doors_ahead() -> void:
	for door in level.get_doors():
		if not door.is_open and door.global_position.distance_to(global_position) < DOOR_REACH:
			door.open_by_host()


func _turn_towards(at: Vector3, delta: float) -> void:
	var offset := at - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.005:
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), minf(delta * TURN_RATE, 1.0))


func build_rig() -> void:
	var shell := IndustrialGraphics.textured_material(Color("#3d3a36"), IndustrialGraphics.Finish.METAL)
	var skin := IndustrialGraphics.textured_material(Color("#6b5b4d"), IndustrialGraphics.Finish.WORKWEAR)
	var membrane := IndustrialGraphics.material(Color("#5a3b35"))
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED
	var claw := IndustrialGraphics.material(Color("#2a2522"))
	_eyes = IndustrialGraphics.material(EYES_CALM, 0.4)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.36, 0.12), Vector3(0.92, 0.34, 1.25), shell)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0, 0.30, 0.10), Vector3(0.80, 0.26, 1.10), skin)
	for plate in 4:
		IndustrialGraphics.box(_rig, Vector3(0, 0.53, 0.42 - plate * 0.24), Vector3(0.5 - plate * 0.04, 0.03, 0.12), shell)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.42, -0.55)
	_rig.add_child(_head)
	IndustrialGraphics.ellipsoid(_head, Vector3(0, 0, -0.15), Vector3(0.42, 0.22, 0.48), skin)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.ellipsoid(_head, Vector3(side * 0.09, 0.05, -0.36), Vector3(0.06, 0.035, 0.05), _eyes)
		var ear := Node3D.new()
		ear.position = Vector3(side * 0.16, 0.08, 0.02)
		# Swept back and out, like a bat's ear turned towards the floor.
		ear.rotation = Vector3(0.35, side * 0.5, -side * 0.55)
		_head.add_child(ear)
		_ears.append(ear)
		# Ribbed listening fans: they flare open when it hears something.
		IndustrialGraphics.ellipsoid(ear, Vector3(0, 0.22, 0), Vector3(0.24, 0.46, 0.02), membrane)
		for spread: float in [-0.32, 0.0, 0.32]:
			IndustrialGraphics.rod(ear, Vector3.ZERO, Vector3(sin(spread) * 0.42, cos(spread) * 0.42, 0.0),
				0.018, 0.006, claw, 6)
		for pair in 3:
			_build_leg(side, 0.38 - pair * 0.34, skin, claw)


func _build_leg(side: float, z: float, skin: StandardMaterial3D, claw: StandardMaterial3D) -> void:
	var leg := Node3D.new()
	leg.position = Vector3(side * 0.36, 0.32, z)
	_rig.add_child(leg)
	_legs.append(leg)
	var knee := Vector3(side * 0.30, 0.18, 0)
	IndustrialGraphics.rod(leg, Vector3.ZERO, knee, 0.05, 0.04, skin, 7)
	IndustrialGraphics.rod(leg, knee, Vector3(side * 0.42, -0.31, 0), 0.035, 0.012, claw, 7)


func update_pose() -> void:
	var alert := phase == State.TURNING or phase == State.CHARGING
	var pace := 13.0 if phase == State.CHARGING else 4.0
	var moving := phase in [State.CHARGING, State.RETURNING, State.SEARCHING]
	for index in _legs.size():
		_legs[index].rotation.x = sin(elapsed * pace + index * 1.7) * (0.35 if moving else 0.04)
	var flare := 1.0
	if alert:
		flare = 1.45
	elif phase == State.DORMANT:
		flare = 0.55
	for ear in _ears:
		ear.scale = ear.scale.lerp(Vector3.ONE * flare, 0.2)
	if phase == State.TURNING:
		_head.rotation.x = -0.25 + sin(elapsed * 22.0) * 0.06
	else:
		_head.rotation.x = lerpf(_head.rotation.x, 0.25 if phase == State.DORMANT else 0.0, 0.1)


func phase_changed() -> void:
	var alert := phase == State.TURNING or phase == State.CHARGING
	_eyes.albedo_color = EYES_ALERT if alert else EYES_CALM
	_eyes.emission = _eyes.albedo_color
	_eyes.emission_energy_multiplier = 1.6 if alert else (0.1 if phase == State.DORMANT else 0.5)
	if phase == State.TURNING:
		Sfx.play_at(self, Sfx.listener_hiss(), global_position + Vector3.UP * 0.5, 2.0)
