class_name RailHanger
extends IndustrialThreat
## Cold storage creature that hangs head-down from a trolley on the ceiling
## hook rail and can only travel along it. It sees workers who stand upright
## near the rail; crouching hides them. Only the host decides, from the crouch
## state each player's synchronizer already sends, so it needs no RPC.

enum State { DORMANT, PATROLLING, NOTICING, CHASING, SEARCHING }

const PATROL_SPEED: float = 1.3
const CHASE_SPEED: float = 4.6
const SOLO_CHASE_SPEED: float = 3.6
const PAUSE_SEC: float = 2.2
const SEARCH_SEC: float = 2.5
const REPATH_SEC: float = 0.3
const CATCH_RANGE: float = 1.25
## It looks out from its dangling head and shoulders.
const SIGHT_HEIGHT: float = 1.4
## A standing worker's head; crouched workers are lower than any crate stack.
const STANDING_HEAD: float = 1.5
const BODY_HEIGHT: float = 2.0
const TURN_RATE: float = 7.0

## How it hangs per state: arm reach, body swing, eye glow and plastic wrap.
const POSES: Dictionary[int, Dictionary] = {
	State.DORMANT: {"reach": 0.0, "lift": 0.0, "glow": 0.0, "wrap": 1.0, "sway": 0.02},
	State.PATROLLING: {"reach": 0.15, "lift": 0.1, "glow": 0.15, "wrap": 0.0, "sway": 0.08},
	State.NOTICING: {"reach": 0.7, "lift": 0.55, "glow": 1.0, "wrap": 0.0, "sway": 0.0},
	State.CHASING: {"reach": 1.0, "lift": 0.8, "glow": 1.0, "wrap": 0.0, "sway": 0.0},
	State.SEARCHING: {"reach": 0.45, "lift": 0.3, "glow": 0.6, "wrap": 0.0, "sway": 0.12},
}

## Rail junctions on the floor plan (y is the floor) and the runs between them.
var rail_points: PackedVector3Array = []
var rail_links: Array[Vector2i] = []
## Junctions it visits in turn while nothing is in sight.
var patrol: PackedInt32Array = []
var den: Vector3
## Peer it is after (0 for none). Host only.
var target_peer: int = 0

var _graph: AStar3D
var _path: PackedVector3Array = []
var _path_index: int = 0
var _patrol_index: int = 0
var _pause_left: float = 0.0
var _repath_left: float = 0.0
var _swing: float = 0.0
var _body: HangerBody


func begin_hunt() -> void:
	target_peer = 0
	publish(State.DORMANT)


func hunt(delta: float) -> void:
	match phase:
		State.DORMANT:
			var wake := GameConfig.SOLO_HANGER_WAKE_DELAY_SEC if Net.is_solo else GameConfig.HANGER_WAKE_DELAY_SEC
			if elapsed >= wake:
				_patrol_next()
				publish(State.PATROLLING)
		State.PATROLLING:
			if not _react():
				_patrol(delta)
		State.NOTICING:
			_notice(delta)
		State.CHASING:
			_chase(delta)
		State.SEARCHING:
			_catch_nearby()
			rotation.y += delta * 2.0
			if not _react() and elapsed >= SEARCH_SEC:
				_patrol_nearest()
				publish(State.PATROLLING)


func end_hunt() -> void:
	global_position = den
	_path.clear()
	target_peer = 0
	super.end_hunt()


func disturbs_lights() -> bool:
	return phase != State.DORMANT and not health.is_defeated()


func melee_hit_count() -> int:
	return GameConfig.HANGER_HITS


func hitbox_height() -> float:
	return BODY_HEIGHT


func can_be_struck() -> bool:
	return phase != State.DORMANT and super.can_be_struck()


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 1.55, 0), Vector3(0, 1.05, 0)]


## Upright worker it can see right now, or 0. Nearest one wins.
func spot_worker() -> int:
	var best := 0
	var best_distance := GameConfig.HANGER_NOTICE_RANGE
	for player in level.get_players():
		if not _exposed(player):
			continue
		var distance := _flat(player.global_position).distance_to(_flat(global_position))
		if distance < best_distance:
			best = player.get_peer_id()
			best_distance = distance
	return best


## Horizontal distance from a floor point to the nearest stretch of rail.
func rail_distance(at: Vector3) -> float:
	return _flat(at).distance_to(_flat(closest_on_rail(at)))


func closest_on_rail(at: Vector3) -> Vector3:
	return _point_on_link(_closest_link(at), at)


func _react() -> bool:
	var peer := spot_worker()
	if peer == 0:
		return false
	target_peer = peer
	_path.clear()
	publish(State.NOTICING)
	return true


func _patrol(delta: float) -> void:
	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left <= 0.0:
			_patrol_next()
	elif _follow(PATROL_SPEED, delta):
		_pause_left = PAUSE_SEC


## The warning: its trolley rattles, it turns and its arms come up.
func _notice(delta: float) -> void:
	var player := Player.find_by_peer(get_tree(), target_peer)
	if not _exposed(player):
		_lose_target()
		return
	_turn_towards(player.global_position, delta)
	if elapsed >= (GameConfig.SOLO_HANGER_TELL_SEC if Net.is_solo else GameConfig.HANGER_TELL_SEC):
		_route_to(player.global_position)
		_repath_left = REPATH_SEC
		publish(State.CHASING)


## Slides along the rail to the point nearest the worker while they stay upright.
func _chase(delta: float) -> void:
	_catch_nearby()
	var player := Player.find_by_peer(get_tree(), target_peer)
	if not _exposed(player):
		_lose_target()
		return
	_repath_left -= delta
	if _repath_left <= 0.0:
		_repath_left = REPATH_SEC
		_route_to(player.global_position)
	_follow(SOLO_CHASE_SPEED if Net.is_solo else CHASE_SPEED, delta)
	_turn_towards(player.global_position, delta)


func _lose_target() -> void:
	target_peer = 0
	_path.clear()
	publish(State.SEARCHING)


## Upright, alive, off the truck, near the rail and in clear sight.
func _exposed(player: Player) -> bool:
	if player == null or player.is_dead or player.seat_index >= 0 or player.crouching:
		return false
	if _flat(player.global_position).distance_to(_flat(global_position)) > GameConfig.HANGER_NOTICE_RANGE * 1.3:
		return false
	return rail_distance(player.global_position) <= GameConfig.HANGER_RAIL_REACH and _sees(player)


func _sees(player: Player) -> bool:
	var exclude: Array[RID] = [get_rid()]
	for other in level.get_players():
		exclude.append(other.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * SIGHT_HEIGHT,
		player.global_position + Vector3.UP * STANDING_HEAD, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS, exclude)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _catch_nearby() -> void:
	for player in level.get_players():
		if not player.crouching and can_catch(player, CATCH_RANGE):
			level.kill_player(player.get_peer_id())


func _patrol_next() -> void:
	_pause_left = 0.0
	if patrol.is_empty():
		_route_to(den)
		return
	_patrol_index = (_patrol_index + 1) % patrol.size()
	_route_to(rail_points[patrol[_patrol_index]])


func _patrol_nearest() -> void:
	_pause_left = 0.0
	if patrol.is_empty():
		_route_to(den)
		return
	var best := 0
	for index in patrol.size():
		var point := rail_points[patrol[index]]
		if point.distance_squared_to(global_position) < rail_points[patrol[best]].distance_squared_to(global_position):
			best = index
	_patrol_index = best
	_route_to(rail_points[patrol[best]])


## Plans a run along the rail from where it hangs to the rail point nearest `at`.
func _route_to(at: Vector3) -> void:
	if _graph == null:
		_build_graph()
	var start := _closest_link(global_position)
	var goal := _closest_link(at)
	var start_id := rail_points.size()
	var goal_id := start_id + 1
	_graph.add_point(start_id, _point_on_link(start, global_position))
	_graph.add_point(goal_id, _point_on_link(goal, at))
	for end: int in [start_id, goal_id]:
		var link := rail_links[start if end == start_id else goal]
		_graph.connect_points(end, link.x)
		_graph.connect_points(end, link.y)
	if start == goal:
		_graph.connect_points(start_id, goal_id)
	_path = _graph.get_point_path(start_id, goal_id)
	_graph.remove_point(start_id)
	_graph.remove_point(goal_id)
	_path_index = 0


func _build_graph() -> void:
	_graph = AStar3D.new()
	for index in rail_points.size():
		_graph.add_point(index, rail_points[index])
	for link in rail_links:
		_graph.connect_points(link.x, link.y)


## Index of the rail link that passes nearest to a floor point.
func _closest_link(at: Vector3) -> int:
	var best_link := 0
	var best_distance := INF
	for index in rail_links.size():
		var distance := _point_on_link(index, at).distance_squared_to(Vector3(at.x, den.y, at.z))
		if distance < best_distance:
			best_distance = distance
			best_link = index
	return best_link


func _point_on_link(index: int, at: Vector3) -> Vector3:
	var a := rail_points[rail_links[index].x]
	var b := rail_points[rail_links[index].y]
	var point := Geometry3D.get_closest_point_to_segment(Vector3(at.x, a.y, at.z), a, b)
	return Vector3(point.x, den.y, point.z)


## True once the last waypoint is reached. It glides on the rail, no physics.
func _follow(speed: float, delta: float) -> bool:
	var step := speed * delta
	while _path_index < _path.size():
		var waypoint := _path[_path_index]
		waypoint.y = global_position.y
		var offset := waypoint - global_position
		if offset.length() > step:
			if phase == State.PATROLLING:
				_turn_towards(waypoint, delta)
			global_position += offset.normalized() * step
			_swing = lerpf(_swing, speed / CHASE_SPEED, 0.1)
			return false
		global_position = waypoint
		step -= offset.length()
		_path_index += 1
	_swing = lerpf(_swing, 0.0, 0.05)
	return true


func _turn_towards(at: Vector3, delta: float) -> void:
	var offset := at - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.005:
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), minf(delta * TURN_RATE, 1.0))


static func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


func build_rig() -> void:
	_body = HangerBody.new()
	_rig.add_child(_body)


func update_pose() -> void:
	var target: Dictionary = POSES.get(phase, POSES[State.PATROLLING])
	var reach: float = target["reach"]
	var lift: float = target["lift"]
	var glow: float = target["glow"]
	var wrap: float = target["wrap"]
	_body.reach = lerpf(_body.reach, reach, 0.12)
	_body.lift = lerpf(_body.lift, lift, 0.12)
	_body.glow = lerpf(_body.glow, glow, 0.15)
	_body.wrap = lerpf(_body.wrap, wrap, 0.05)
	_body.sway = target["sway"]
	# Moving fast swings the body back on its hook.
	var trail := _swing if multiplayer.is_server() else (0.6 if phase == State.CHASING else 0.0)
	_body.trail = lerpf(_body.trail, trail, 0.1)
	_body.pose(elapsed)


func phase_changed() -> void:
	if phase == State.NOTICING:
		Sfx.play_at(self, Sfx.hanger_rattle(), global_position + Vector3.UP * HangerBody.RAIL_HEIGHT, 3.0)
