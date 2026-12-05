class_name ShiftSupplies
extends Node3D
## Validates deployments and keeps the team's delivered gear in sync.

const FLOOR_CHECK_UP: float = 0.25
const FLOOR_CHECK_DOWN: float = 0.5
const LIGHT_HOUSING_SIZE: Vector3 = Vector3(0.35, 0.55, 0.24)
const LIGHT_HEIGHT: float = 0.62
const LIGHT_RANGE: float = 8.0
const LIGHT_ANGLE: float = 42.0
const LIGHT_ENERGY: float = 1.6
const CRATE_OFFSET: Vector3 = Vector3(-1.62, -0.10, -0.74)
const REFLECTOR_SPACING: float = 0.4

var round_manager: RoundManager
var _work_light: Node3D = null
var _battery_remaining: Dictionary[int, float] = {}
var _reflector_positions: Array[Vector3] = []


func _ready() -> void:
	if multiplayer.is_server():
		Net.supply_use_received.connect(_on_use_received)
	else:
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not round_manager.is_playing():
		return
	for peer_id: int in _battery_remaining.keys():
		var player := Player.find_by_peer(get_tree(), peer_id)
		if player == null or player.is_dead or not Net.players.has(peer_id):
			_battery_remaining.erase(peer_id)
		elif player.is_flashlight_on():
			_tick_battery(player, delta)


## Where the placed work light stands, or Vector3.INF when none is lit.
func work_light_position() -> Vector3:
	if is_instance_valid(_work_light) and not _work_light.is_queued_for_deletion():
		return _work_light.global_position
	return Vector3.INF


func request_use(supply: int, target: NodePath = NodePath()) -> void:
	if round_manager.is_playing() and Net.contract.has_supply(supply):
		Net.use_supply(supply, target)


@rpc("authority", "call_local", "reliable")
func show_delivery(at: Vector3) -> void:
	var crate := Node3D.new()
	crate.name = "SupplyCrate"
	crate.position = at + CRATE_OFFSET
	add_child(crate)
	var shell := IndustrialGraphics.material(Color("#3e574e"))
	var trim := IndustrialGraphics.material(Color("#222c2a"))
	var clasp := IndustrialGraphics.material(Color("#ce9845"))
	IndustrialGraphics.bezel(crate, Vector3.UP * 0.135, Vector3(0.71, 0.27, 0.45), 0.035, shell)
	IndustrialGraphics.bezel(crate, Vector3.UP * 0.27, Vector3(0.75, 0.07, 0.47), 0.025, trim)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(crate, Vector3(side * 0.24, 0.245, -0.23), Vector3(0.085, 0.085, 0.029), clasp)
	var sign := IndustrialGraphics.sign(crate, Vector3(0.0, 0.155, -0.233), "WORLD_SUPPLY_CRATE", PI)
	sign.pixel_size = 0.00085


func _on_use_received(peer_id: int, supply: int, target: NodePath) -> void:
	if not multiplayer.is_server():
		return
	if not round_manager.is_playing():
		return
	if not Net.contract.has_supply(supply):
		return
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null or player.is_dead or player.seat_index >= 0:
		return
	match supply:
		ShiftContract.Supply.WEDGE: _try_wedge(player, target)
		ShiftContract.Supply.WORK_LIGHT: _try_place_light(player)
		ShiftContract.Supply.LONG_FLASHLIGHT, ShiftContract.Supply.REFLECTOR:
			_try_use_held_gear(player, supply, target)


func _try_use_held_gear(player: Player, supply: int, target: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var gear := player.held_item
	var peer_id := player.get_peer_id()
	if not is_instance_valid(gear) or gear.is_queued_for_deletion() or gear.holder_id != peer_id:
		return
	if gear.data.supply != supply or gear.get_path() != target:
		return
	if supply == ShiftContract.Supply.LONG_FLASHLIGHT:
		if _battery_remaining.has(peer_id) or not Net.consume_supply(supply):
			return
		_battery_remaining[peer_id] = GameConfig.LONG_FLASHLIGHT_BATTERY_SEC
		_set_flashlight_charge.rpc(peer_id, ceili(GameConfig.LONG_FLASHLIGHT_BATTERY_SEC))
	elif not _try_place_reflector(player):
		return
	gear.consume()


func _tick_battery(player: Player, delta: float) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := player.get_peer_id()
	var remaining := maxf(_battery_remaining[peer_id] - delta, 0.0)
	var seconds := ceili(remaining)
	if seconds == 0:
		_battery_remaining.erase(peer_id)
		_set_flashlight_charge.rpc(peer_id, 0)
		return
	_battery_remaining[peer_id] = remaining
	if player.long_flashlight_seconds == seconds:
		return
	player.apply_flashlight_charge(seconds)
	if peer_id != multiplayer.get_unique_id():
		_set_flashlight_charge.rpc_id(peer_id, peer_id, seconds)


@rpc("authority", "call_local", "reliable")
func _set_flashlight_charge(peer_id: int, seconds: int) -> void:
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player != null:
		player.apply_flashlight_charge(seconds)


func _try_place_reflector(player: Player) -> bool:
	if not multiplayer.is_server():
		return false
	var hit := _floor_under(player)
	if hit.is_empty():
		return false
	var floor_position: Vector3 = hit["position"]
	var spot := to_local(floor_position)
	for existing: Vector3 in _reflector_positions:
		if existing.distance_to(spot) < REFLECTOR_SPACING:
			return false
	if not Net.consume_supply(ShiftContract.Supply.REFLECTOR):
		return false
	_show_reflector.rpc(spot)
	return true


@rpc("authority", "call_local", "reliable")
func _show_reflector(spot: Vector3) -> void:
	_reflector_positions.append(spot)
	var marker := IndustrialLootArt.create(IndustrialLootArt.Kind.REFLECTOR)
	marker.name = "Reflector%d" % _reflector_positions.size()
	marker.position = spot
	add_child(marker)


func _try_wedge(player: Player, target: NodePath) -> void:
	if not multiplayer.is_server() or target.is_empty():
		return
	var door := get_node_or_null(target) as Door
	if door == null or not get_parent().is_ancestor_of(door) or not door.can_wedge():
		return
	var panel_position := door.get_panel_position()
	if player.global_position.distance_to(panel_position) > GameConfig.INTERACT_MAX_DISTANCE:
		return
	var view := player.get_view_transform()
	var mask := GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS
	var query := PhysicsRayQueryParameters3D.create(view.origin, panel_position, mask, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Node = hit.get("collider") as Node
	if collider != null and not door.is_ancestor_of(collider):
		return
	if Net.consume_supply(ShiftContract.Supply.WEDGE):
		door.hold_open_by_host()


func _try_place_light(player: Player) -> void:
	if not multiplayer.is_server():
		return
	var hit := _floor_under(player)
	if hit.is_empty() or not Net.consume_supply(ShiftContract.Supply.WORK_LIGHT):
		return
	var floor_position: Vector3 = hit["position"]
	_show_light.rpc(to_local(floor_position), player.rotation.y)
	get_tree().create_timer(GameConfig.WORK_LIGHT_DURATION_SEC, false).timeout.connect(_expire_light)


func _floor_under(player: Player) -> Dictionary:
	var foot := player.global_position
	var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * FLOOR_CHECK_UP,
		foot + Vector3.DOWN * FLOOR_CHECK_DOWN, GameConfig.LAYER_WORLD, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


@rpc("authority", "call_local", "reliable")
func _show_light(spot: Vector3, facing: float) -> void:
	_work_light = Node3D.new()
	_work_light.name = "WorkLight"
	_work_light.position = spot
	_work_light.rotation.y = facing
	var housing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = LIGHT_HOUSING_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.96, 0.59, 0.14)
	mesh.material = material
	housing.mesh = mesh
	housing.position.y = LIGHT_HOUSING_SIZE.y * 0.5
	_work_light.add_child(housing)
	var light := SpotLight3D.new()
	light.spot_range = LIGHT_RANGE
	light.spot_angle = LIGHT_ANGLE
	light.light_energy = LIGHT_ENERGY
	light.shadow_enabled = true
	light.position.y = LIGHT_HEIGHT
	light.add_to_group(MannequinSight.LIGHT_GROUP)
	_work_light.add_child(light)
	add_child(_work_light)


func _expire_light() -> void:
	if not multiplayer.is_server():
		return
	_hide_light.rpc()


@rpc("authority", "call_local", "reliable")
func _hide_light() -> void:
	if is_instance_valid(_work_light):
		_work_light.queue_free()
		_work_light = null
