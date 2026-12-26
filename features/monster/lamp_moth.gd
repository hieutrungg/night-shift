class_name LampMoth
extends IndustrialThreat
## Substation creature drawn to light. It drifts between the hall lamps, then
## dives at a worker whose flashlight it can see. Switching the flashlight off
## during its warning loses it; a placed work light pulls it away entirely.
## Only the host decides; flashlight state already reaches it through each
## player's synchronizer, so it needs no RPC of its own.

enum State { DORMANT, DRIFTING, LURED, NOTICING, DIVING, SEARCHING }

const DRIFT_SPEED: float = 1.6
const LURE_SPEED: float = 2.6
const DIVE_SPEED: float = 6.2
const SOLO_DIVE_SPEED: float = 4.8
const HOVER_SEC: float = 2.5
const SEARCH_SEC: float = 2.5
## A dive that has not reached its spot by then turns into a search.
const DIVE_MAX_SEC: float = 6.0
const REPATH_SEC: float = 0.3
const CATCH_RANGE: float = 1.1
## Mid-dive it keeps chasing a light it already locked on to a bit further out.
const CHASE_RANGE_SCALE: float = 1.4
const DOOR_REACH: float = 1.3
## Where it looks from: the body flies well above the floor it walks on.
const SIGHT_HEIGHT: float = 1.8
const BODY_HEIGHT: float = 1.9
const TURN_RATE: float = 6.0

## Flight height of the body per state, how it holds its wings and what it carries.
const POSES: Dictionary[int, Dictionary] = {
	State.DORMANT: {"height": 2.62, "spread": 0.0, "rate": 0.0, "size": 0.0, "glow": 0.0, "cling": 1.0, "trail": 0.0, "wake": 0.0},
	State.DRIFTING: {"height": 2.15, "spread": 0.75, "rate": 2.2, "size": 0.45, "glow": 0.15, "cling": 0.0, "trail": 0.25, "wake": 0.0},
	State.LURED: {"height": 1.75, "spread": 0.8, "rate": 3.2, "size": 0.5, "glow": 0.35, "cling": 0.0, "trail": 0.5, "wake": 0.0},
	State.NOTICING: {"height": 2.05, "spread": 1.0, "rate": 9.0, "size": 0.18, "glow": 1.0, "cling": 0.0, "trail": 0.1, "wake": 1.0},
	State.DIVING: {"height": 1.35, "spread": 0.55, "rate": 7.0, "size": 0.55, "glow": 1.0, "cling": 0.0, "trail": 1.15, "wake": 1.0},
	State.SEARCHING: {"height": 1.6, "spread": 0.85, "rate": 4.0, "size": 0.5, "glow": 0.6, "cling": 0.0, "trail": 0.6, "wake": 0.5},
}

var den: Vector3
## Floor points under the hall lamps it circles, visited in order.
var perches: Array[Vector3] = []
var supplies: ShiftSupplies
## Peer whose light it is after (0 for none). Host only.
var target_peer: int = 0
var target_point: Vector3

var _path: PackedVector3Array = []
var _path_index: int = 0
var _perch_index: int = 0
var _hover_left: float = 0.0
var _repath_left: float = 0.0
var _body: MothBody


func begin_hunt() -> void:
	target_peer = 0
	publish(State.DORMANT)


func hunt(delta: float) -> void:
	match phase:
		State.DORMANT:
			var wake := GameConfig.SOLO_MOTH_WAKE_DELAY_SEC if Net.is_solo else GameConfig.MOTH_WAKE_DELAY_SEC
			if elapsed >= wake:
				_drift_to_next_perch()
				publish(State.DRIFTING)
		State.DRIFTING:
			if not _react():
				_drift(delta)
		State.LURED:
			_circle_lure(delta)
		State.NOTICING:
			_notice(delta)
		State.DIVING:
			_dive(delta)
		State.SEARCHING:
			_catch_nearby()
			rotation.y += delta * 2.4
			if not _react() and elapsed >= SEARCH_SEC:
				_drift_to_nearest_perch()
				publish(State.DRIFTING)


func end_hunt() -> void:
	global_position = den
	velocity = Vector3.ZERO
	_path.clear()
	target_peer = 0
	super.end_hunt()


func disturbs_lights() -> bool:
	return phase != State.DORMANT and not health.is_defeated()


func melee_hit_count() -> int:
	return GameConfig.MOTH_HITS


func hitbox_height() -> float:
	return BODY_HEIGHT


func can_be_struck() -> bool:
	return phase != State.DORMANT and super.can_be_struck()


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 1.45, 0), Vector3(0, 1.75, -0.1)]


## Light that is visible to it right now, or 0. Nearest worker wins.
func spot_flashlight(range_m: float = GameConfig.MOTH_NOTICE_RANGE) -> int:
	var best := 0
	var best_distance := range_m
	for player in level.get_players():
		if not _shines(player):
			continue
		var distance := player.global_position.distance_to(global_position)
		if distance < best_distance and _sees(player):
			best = player.get_peer_id()
			best_distance = distance
	return best


func lure_point() -> Vector3:
	if supplies == null:
		return Vector3.INF
	var light := supplies.work_light_position()
	if light == Vector3.INF or light.distance_to(global_position) > GameConfig.MOTH_LURE_RANGE:
		return Vector3.INF
	return light


## Switches to the lure or to a seen flashlight. True when it reacted.
func _react() -> bool:
	var lure := lure_point()
	if lure != Vector3.INF:
		target_point = lure
		target_peer = 0
		_route_to(lure)
		publish(State.LURED)
		return true
	var peer := spot_flashlight()
	if peer == 0:
		return false
	target_peer = peer
	velocity = Vector3.ZERO
	publish(State.NOTICING)
	return true


func _drift(delta: float) -> void:
	if _hover_left > 0.0:
		_hover_left -= delta
		rotation.y += delta * 0.8
		if _hover_left <= 0.0:
			_drift_to_next_perch()
	elif _follow(DRIFT_SPEED, delta):
		_hover_left = HOVER_SEC


func _circle_lure(delta: float) -> void:
	var lure := lure_point()
	if lure == Vector3.INF:
		_drift_to_nearest_perch()
		publish(State.DRIFTING)
		return
	if lure.distance_to(target_point) > 0.3:
		target_point = lure
		_route_to(lure)
	if _follow(LURE_SPEED, delta):
		rotation.y += delta * 3.0


## The warning: it turns to the light with glowing wing spots and a buzz.
func _notice(delta: float) -> void:
	var player := Player.find_by_peer(get_tree(), target_peer)
	if lure_point() != Vector3.INF:
		_react()
		return
	if player == null or not _shines(player) or not _sees(player) \
			or player.global_position.distance_to(global_position) > GameConfig.MOTH_NOTICE_RANGE * CHASE_RANGE_SCALE:
		target_peer = 0
		_drift_to_nearest_perch()
		publish(State.DRIFTING)
		return
	_turn_towards(player.global_position, delta)
	target_point = player.global_position
	if elapsed >= (GameConfig.SOLO_MOTH_TELL_SEC if Net.is_solo else GameConfig.MOTH_TELL_SEC):
		_route_to(target_point)
		_repath_left = REPATH_SEC
		publish(State.DIVING)


## Chases the light while it stays on, else the spot where it went dark.
func _dive(delta: float) -> void:
	_catch_nearby()
	if lure_point() != Vector3.INF:
		_react()
		return
	_repath_left -= delta
	var player := Player.find_by_peer(get_tree(), target_peer)
	var chasing := player != null and _shines(player) \
		and player.global_position.distance_to(global_position) < GameConfig.MOTH_NOTICE_RANGE * CHASE_RANGE_SCALE
	if chasing and _repath_left <= 0.0:
		_repath_left = REPATH_SEC
		target_point = player.global_position
		_route_to(target_point)
	elif not chasing:
		target_peer = 0
	var arrived := _follow(SOLO_DIVE_SPEED if Net.is_solo else DIVE_SPEED, delta)
	if (arrived and not chasing) or elapsed >= DIVE_MAX_SEC:
		target_peer = 0
		publish(State.SEARCHING)


func _shines(player: Player) -> bool:
	return player != null and not player.is_dead and player.seat_index < 0 and player.is_flashlight_on()


func _sees(player: Player) -> bool:
	var exclude: Array[RID] = [get_rid()]
	for other in level.get_players():
		exclude.append(other.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * SIGHT_HEIGHT,
		player.global_position + Vector3.UP * 1.5, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS, exclude)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _catch_nearby() -> void:
	for player in level.get_players():
		if can_catch(player, CATCH_RANGE):
			level.kill_player(player.get_peer_id())


func _drift_to_next_perch() -> void:
	_hover_left = 0.0
	if perches.is_empty():
		_route_to(den)
		return
	_perch_index = (_perch_index + 1) % perches.size()
	_route_to(perches[_perch_index])


func _drift_to_nearest_perch() -> void:
	_hover_left = 0.0
	if perches.is_empty():
		_route_to(den)
		return
	var best := 0
	for index in perches.size():
		if perches[index].distance_squared_to(global_position) < perches[best].distance_squared_to(global_position):
			best = index
	_perch_index = best
	_route_to(perches[best])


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
	_body = MothBody.new()
	_rig.add_child(_body)
	_rig.position.y = POSES[State.DORMANT]["height"]


func update_pose() -> void:
	var target: Dictionary = POSES.get(phase, POSES[State.DRIFTING])
	var height: float = target["height"]
	var spread: float = target["spread"]
	var glow: float = target["glow"]
	var cling: float = target["cling"]
	var trail: float = target["trail"]
	var wake: float = target["wake"]
	var bob := 0.0 if phase == State.DORMANT else sin(elapsed * 2.7) * 0.07
	_rig.position.y = lerpf(_rig.position.y, height + bob, 0.08)
	_body.spread = lerpf(_body.spread, spread, 0.12)
	_body.glow = lerpf(_body.glow, glow, 0.15)
	_body.cling = lerpf(_body.cling, cling, 0.1)
	_body.trail = lerpf(_body.trail, trail, 0.08)
	# The body wakes in one jerk, not a fade.
	_body.wake = lerpf(_body.wake, wake, 0.35)
	_body.flap_rate = target["rate"]
	_body.flap_size = target["size"]
	# Dives lean nose-down; the rest of the time it hangs level.
	_rig.rotation.x = lerpf(_rig.rotation.x, -0.35 if phase == State.DIVING else 0.0, 0.1)
	_body.pose(elapsed)


func phase_changed() -> void:
	if phase == State.NOTICING:
		Sfx.play_at(self, Sfx.moth_buzz(), global_position + Vector3.UP * SIGHT_HEIGHT, 3.0)
