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
## Height of its back when it stands up to run; doors are 2.2 m.
const BODY_HEIGHT: float = 1.6

## Body pose per state: hip height, forward lean, steps per second, stride length,
## how far the hands lift off the floor, head roll and how far the face looks up.
const GAITS: Dictionary[int, Dictionary] = {
	State.DORMANT: {"hips": 0.42, "lean": 1.35, "rate": 0.0, "stride": 0.0, "hands": 0.0, "roll": 1.25, "nod": 0.25},
	State.LISTENING: {"hips": 0.50, "lean": 1.25, "rate": 0.0, "stride": 0.0, "hands": 0.0, "roll": 1.3, "nod": 0.45},
	State.TURNING: {"hips": 0.80, "lean": 0.55, "rate": 0.0, "stride": 0.0, "hands": 1.0, "roll": 0.7, "nod": 0.5},
	State.CHARGING: {"hips": 0.82, "lean": 1.12, "rate": 2.7, "stride": 1.15, "hands": 0.0, "roll": 0.2, "nod": 1.05},
	State.SEARCHING: {"hips": 0.68, "lean": 1.15, "rate": 0.9, "stride": 0.35, "hands": 0.0, "roll": 0.9, "nod": 0.8},
	State.RETURNING: {"hips": 0.66, "lean": 1.2, "rate": 1.1, "stride": 0.5, "hands": 0.0, "roll": 0.5, "nod": 0.7},
}
const STEP_LIFT: float = 0.16
const HAND_PLACE: Vector3 = Vector3(0.33, 0.05, -0.66)
const HAND_RAISED: Vector3 = Vector3(0.36, 0.95, -0.62)
const FOOT_PLACE: Vector3 = Vector3(0.23, 0.09, 0.22)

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
var _body: FleshFigure
## The pose being shown; it eases towards the state's gait.
var _shown: Dictionary[String, float] = {}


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
	return [Vector3(0, 0.65, 0), Vector3(0, 1.1, -0.35)]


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


## Starved, blind and long-armed; it rests with one ear against the floor.
func build_rig() -> void:
	_body = FleshFigure.new()
	_body.skin = "scarred_skin"
	_body.face = "face_blind"
	_body.tint = Color(0.50, 0.46, 0.44)
	_body.roughness = 0.62
	_body.size = 1.06
	_body.thinness = 1.2
	_body.arm_stretch = 1.45
	_body.leg_stretch = 1.12
	_body.finger_stretch = 1.7
	_body.neck_stretch = 1.7
	_body.jaw_drop = 0.03
	_rig.add_child(_body)


func update_pose() -> void:
	var gait: Dictionary = GAITS[phase]
	for key: String in gait:
		var goal: float = gait[key]
		var shown: float = _shown.get(key, goal)
		_shown[key] = lerpf(shown, goal, 0.16)
	var rate: float = gait["rate"]
	var pace := elapsed * rate
	var breath := sin(elapsed * 1.4) * 0.012
	var bound := sin(pace * TAU) * 0.07 * _shown["stride"]
	_body.stand(Vector3(0.0, _shown["hips"] + breath + bound, 0.28), Basis(Vector3.RIGHT, -_shown["lean"]))
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		# Hands land almost together, then the feet: a gallop, not a walk.
		var offset := 0.0 if side < 0.0 else (0.16 if phase == State.CHARGING else 0.5)
		_place_limb(FleshFigure.leg(side), side, FOOT_PLACE, pace + offset + 0.5, Vector3(side * 0.7, 0.4, -1.0))
		var hand := HAND_PLACE.lerp(HAND_RAISED, _shown["hands"])
		_place_limb(FleshFigure.arm(side), side, hand, pace + offset, Vector3(side, 0.9, 0.5))
	_turn_head()


func _place_limb(limb: PackedStringArray, side: float, place: Vector3, cycle: float, bend: Vector3) -> void:
	var step := FleshFigure.step(cycle, _shown["stride"], STEP_LIFT)
	if is_zero_approx(_shown["stride"]):
		step = Vector2.ZERO
	_body.plant(limb, Vector3(place.x * side, place.y + step.y, place.z - step.x), bend)
	_body.aim(limb[2], limb[3], Vector3(side * 0.3, -0.1 - step.y + _shown["hands"] * 0.4, -1.0))


func _turn_head() -> void:
	var roll := _shown["roll"]
	if phase == State.TURNING:
		# Cocks its head at the noise in small jerks before it charges.
		roll += snappedf(sin(elapsed * 9.0) * 0.35, 0.17)
	elif phase == State.SEARCHING:
		roll *= sin(elapsed * 2.6)
	_body.turn("neck_01", Vector3.RIGHT, _shown["nod"] * 0.6)
	_body.turn("Head", Vector3.RIGHT, _shown["nod"] * 0.4)
	_body.turn("Head", Vector3.BACK, roll)


func phase_changed() -> void:
	if phase == State.TURNING:
		Sfx.play_at(self, Sfx.listener_hiss(), global_position + Vector3.UP * 0.5, 2.0)
