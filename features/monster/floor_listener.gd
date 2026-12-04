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
## Stooped height of the body model; doors are 2.2 m.
const BODY_HEIGHT: float = 1.8
const EYES_CALM: Color = Color("#7fb6a3")
const EYES_ALERT: Color = Color("#ff5a3c")

## Body pose per state: thigh swing, stride rate, forward lean, arm reach, head nod.
const GAITS: Dictionary[int, Dictionary] = {
	State.DORMANT: {"stride": 0.0, "rate": 1.0, "lean": 0.75, "reach": 0.0, "nod": 0.55},
	State.LISTENING: {"stride": 0.0, "rate": 1.0, "lean": 0.3, "reach": 0.0, "nod": 0.1},
	State.TURNING: {"stride": 0.0, "rate": 1.0, "lean": 0.15, "reach": 0.2, "nod": -0.1},
	State.CHARGING: {"stride": 0.75, "rate": 12.5, "lean": 0.45, "reach": 1.0, "nod": -0.25},
	State.SEARCHING: {"stride": 0.2, "rate": 5.0, "lean": 0.35, "reach": 0.4, "nod": 0.2},
	State.RETURNING: {"stride": 0.35, "rate": 5.5, "lean": 0.4, "reach": 0.0, "nod": 0.3},
}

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
var _body: ListenerBody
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


func hitbox_height() -> float:
	return BODY_HEIGHT


func can_be_struck() -> bool:
	return phase != State.DORMANT and super.can_be_struck()


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 1.05, 0), Vector3(0, 1.55, -0.15)]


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
	_body = ListenerBody.new()
	_rig.add_child(_body)
	_eyes = _body.eyes


func update_pose() -> void:
	var gait: Dictionary = GAITS[phase]
	var lean: float = gait["lean"]
	var reach: float = gait["reach"]
	var nod: float = gait["nod"]
	_body.stride = gait["stride"]
	_body.stride_rate = gait["rate"]
	_body.lean = lerpf(_body.lean, lean, 0.12)
	_body.reach = lerpf(_body.reach, reach, 0.12)
	_body.head_nod = lerpf(_body.head_nod, nod, 0.12)
	if phase == State.TURNING:
		# Cocks its head at the noise in small jerks before it charges.
		_body.head_tilt = 0.45 + sin(elapsed * 22.0) * 0.08
	else:
		_body.head_tilt = lerpf(_body.head_tilt, 0.0, 0.1)
	_body.pose(elapsed)


func phase_changed() -> void:
	var alert := phase == State.TURNING or phase == State.CHARGING
	_eyes.albedo_color = EYES_ALERT if alert else EYES_CALM
	_eyes.emission = _eyes.albedo_color
	_eyes.emission_energy_multiplier = 1.6 if alert else (0.1 if phase == State.DORMANT else 0.5)
	if phase == State.TURNING:
		Sfx.play_at(self, Sfx.listener_hiss(), global_position + Vector3.UP * 0.5, 2.0)
