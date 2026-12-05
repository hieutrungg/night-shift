class_name ShiftRecorder
extends Node
## Writes this machine's own logbook from replicated data: no RPCs. Every peer
## runs one, and only records what its player did or saw.

var site: ShiftSites.Site = ShiftSites.Site.OFFICE
var round_manager: RoundManager

## Each threat counts once per shift, not on every check while it stays in view.
var _seen_this_shift: Dictionary[int, bool] = {}
var _next_check_sec: float = 0.0


func _ready() -> void:
	round_manager.round_started.connect(_on_round_started)
	Net.survey_report_received.connect(_on_survey_report)
	Net.contract_changed.connect(_on_contract_changed)


func _process(delta: float) -> void:
	_next_check_sec -= delta
	if _next_check_sec > 0.0:
		return
	_next_check_sec = GameConfig.SIGHTING_INTERVAL_SEC
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for node in get_tree().get_nodes_in_group(Profile.THREAT_GROUP):
		var threat := node as Node3D
		var entry := entry_for(threat)
		if entry < 0 or _seen_this_shift.has(entry) or not _in_plain_view(camera, threat):
			continue
		_seen_this_shift[entry] = true
		Profile.record_sighting(entry as Profile.Threat)


static func entry_for(node: Node) -> int:
	if node is Mannequin:
		return Profile.Threat.MANNEQUIN
	if node is InventoryTrolley:
		return Profile.Threat.TROLLEY
	if node is CargoJaw:
		return Profile.Threat.CARGO_JAW
	if node is SeamStalker:
		return Profile.Threat.SEAM_STALKER
	if node is PipeCrawler:
		return Profile.Threat.PIPE_CRAWLER
	if node is FloorListener:
		return Profile.Threat.FLOOR_LISTENER
	if node is LampMoth:
		return Profile.Threat.LAMP_MOTH
	if node is RailHanger:
		return Profile.Threat.RAIL_HANGER
	return -1


func _in_plain_view(camera: Camera3D, threat: Node3D) -> bool:
	if threat == null or not threat.is_visible_in_tree():
		return false
	var point := threat.global_position + Vector3.UP
	var eye := camera.global_position
	if eye.distance_to(point) > GameConfig.SIGHTING_RANGE or not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, point, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS)
	var local := Player.find_by_peer(get_tree(), multiplayer.get_unique_id())
	if local != null:
		query.exclude = [local.get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider := hit["collider"] as Node
	return collider == threat or threat.is_ancestor_of(collider)


func _on_round_started(_duration_sec: float, _quota: int) -> void:
	_seen_this_shift.clear()
	if not Net.is_practice():
		Profile.record_shift(site)


func _on_survey_report(_post: int, sender: int, _at_sec: float) -> void:
	if sender == multiplayer.get_unique_id():
		Profile.record_survey(site)


func _on_contract_changed() -> void:
	var contract := Net.contract
	if Net.is_practice() or not contract.is_completed():
		return
	# One contract object per session, so its instance plus id never repeats.
	Profile.record_contract("%d:%d" % [contract.get_instance_id(), contract.id], contract.hard)
