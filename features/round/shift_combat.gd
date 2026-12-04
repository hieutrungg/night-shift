class_name ShiftCombat
extends Node3D
## The host resolves swings from the attacker's replicated view and the current level.

signal swing_resolved(hits: int, required_hits: int)

const FACING_DOT: float = 0.79

var round_manager: RoundManager
var _next_swing_at: Dictionary[int, float] = {}


func _ready() -> void:
	if multiplayer.is_server():
		Net.mallet_swing_requested.connect(_on_swing_requested)
		Net.player_left.connect(_forget_player)


func _on_swing_requested(peer_id: int) -> void:
	if not multiplayer.is_server() or not round_manager.is_playing():
		return
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null or player.is_dead or player.seat_index >= 0 or not is_instance_valid(player.held_item):
		return
	var weapon := player.held_item
	if not weapon.data.melee or weapon.holder_id != peer_id or weapon.is_queued_for_deletion():
		return
	var elapsed := round_manager.duration_sec - round_manager.time_left
	if elapsed < _next_swing_at.get(peer_id, 0.0):
		return
	_next_swing_at[peer_id] = elapsed + GameConfig.MALLET_SWING_INTERVAL
	var target := _find_target(player)
	if target == null:
		_show_swing.rpc(peer_id, 0, 0)
		return
	target.strike()
	_show_swing.rpc(peer_id, target.hits, target.required_hits)


func _find_target(player: Player) -> ThreatHealth:
	var view := player.get_view_transform()
	var best := GameConfig.MALLET_REACH
	var target: ThreatHealth
	var exclude: Array[RID] = []
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var worker := node as Player
		if worker != null:
			exclude.append(worker.get_rid())
	for node in get_tree().get_nodes_in_group(ThreatHealth.GROUP):
		var health := node as ThreatHealth
		if health == null or not health.can_be_hit() or not get_parent().is_ancestor_of(health):
			continue
		var target_exclude := exclude.duplicate()
		target_exclude.append(health.body.get_rid())
		for point in health.points:
			var at := health.body.to_global(point)
			var offset := at - view.origin
			var distance := offset.length()
			if distance <= 0.001 or distance > best or (-view.basis.z).dot(offset / distance) < FACING_DOT:
				continue
			var mask := GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS
			var ray := PhysicsRayQueryParameters3D.create(view.origin, at, mask, target_exclude)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				target = health
				best = distance
	return target


@rpc("authority", "call_local", "reliable")
func _show_swing(peer_id: int, hits: int, required_hits: int) -> void:
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player != null and is_instance_valid(player.held_item) and player.held_item.data.melee:
		player.held_item.play_mallet_swing()
	if peer_id == multiplayer.get_unique_id():
		swing_resolved.emit(hits, required_hits)


func _forget_player(peer_id: int) -> void:
	_next_swing_at.erase(peer_id)
