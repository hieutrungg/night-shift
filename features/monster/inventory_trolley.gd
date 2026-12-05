class_name InventoryTrolley
extends Node3D
## The host samples the players already replicated by ENet. Peers animate the rail from phase changes.

signal player_hit(peer_id: int)
signal bypass_started

enum Phase { OFF, COUNTING, BYPASSED, WARNING, CHARGING, RETURNING }

const TRIP_HALF_WIDTH: float = 1.45
const TRIP_DEAD_ZONE: float = 0.14
const MAX_SAMPLE_STEP: float = 1.5
const GROUND_REACH: float = 0.85
const HIT_HALF_WIDTH: float = 0.84
const HIT_LENGTH_MARGIN: float = 0.64
const PANEL_REACH: float = 2.2
const WARNING_SHAKE: float = 0.055
const WARNING_SHAKE_RATE: float = 55.0
const AMBER: Color = Color(0.98, 0.57, 0.12)
const RED: Color = Color(0.96, 0.14, 0.12)
const TEAL: Color = Color(0.20, 0.85, 0.72)

var round_manager: RoundManager
var phase: Phase = Phase.OFF
var trip_count: int = 0

var _phase_elapsed: float = 0.0
var _holder: int = 0
var _held_panel: int = 0
var _last_samples: Dictionary[int, Vector3] = {}
var _trip_sides: Dictionary[int, Vector2i] = {}
var _rail_material: StandardMaterial3D
var _reset_pilot: StandardMaterial3D

@onready var _cart: Node3D = $Cart
@onready var _rail_end: Marker3D = $RailEnd
@onready var _status: Label3D = $Cart/Status
@onready var _rail: MeshInstance3D = $Rail
@onready var _pips: Array[MeshInstance3D] = [$Cart/Pip1, $Cart/Pip2, $Cart/Pip3]
@onready var _strips: Array[MeshInstance3D] = [$TripNorth, $TripSouth]
@onready var _panels: Array[StaticBody3D] = [$ResetNorth, $ResetSouth]
@onready var _controls: Array[Interactable] = [$ResetNorth/Interactable, $ResetSouth/Interactable]
@onready var _reset_signs: Array[Label3D] = [$ResetNorth/Sign, $ResetSouth/Sign]
@onready var _handoff_signs: Array[Label3D] = [$HandoffNorth/Mark, $HandoffSouth/Mark]
@onready var _sound: AudioStreamPlayer3D = $Cart/Sound


func _ready() -> void:
	add_to_group(Profile.THREAT_GROUP)
	_rail_material = StandardMaterial3D.new()
	_rail_material.emission_enabled = true
	_rail_material.emission_energy_multiplier = 0.35
	_rail.material_override = _rail_material
	_build_reset_faces()
	for index in _controls.size():
		var control := _controls[index]
		control.hold_to_interact = not Net.is_solo
		control.interacted.connect(_interact_reset.bind(index, true))
		control.interaction_released.connect(_interact_reset.bind(index, false))
	Settings.locale_changed.connect(_refresh_status)
	if multiplayer.is_server():
		Net.trolley_reset_received.connect(_on_reset_received)


func _build_reset_faces() -> void:
	var face := IndustrialGraphics.textured_material(Color("#2d3b35"), IndustrialGraphics.Finish.METAL)
	var guard := IndustrialGraphics.material(Color("#101a18"))
	var key := IndustrialGraphics.material(Color("#a3854b"))
	_reset_pilot = IndustrialGraphics.material(AMBER, 0.52)
	for panel in _panels:
		IndustrialGraphics.bezel(panel, Vector3(0.106, 0, 0), Vector3(0.308, 0.341, 0.027),
			0.027, face).rotation.y = PI * 0.5
		IndustrialGraphics.rod(panel, Vector3(0.119, -0.035, 0), Vector3(0.132, -0.035, 0),
			0.071, 0.070, guard, 16)
		IndustrialGraphics.rod(panel, Vector3(0.132, -0.035, 0), Vector3(0.148, -0.035, 0),
			0.053, 0.048, key, 16)
		IndustrialGraphics.rod(panel, Vector3(0.119, 0.057, 0.090), Vector3(0.127, 0.057, 0.090),
			0.013, 0.013, _reset_pilot, 10)


func _physics_process(delta: float) -> void:
	if phase == Phase.OFF:
		return
	var previous_z := _cart.position.z
	_phase_elapsed += delta
	_update_motion()
	if not multiplayer.is_server():
		return
	if not round_manager.is_playing():
		deactivate()
		return
	match phase:
		Phase.COUNTING: _scan_players()
		Phase.BYPASSED: _check_reset()
		Phase.WARNING:
			if _phase_elapsed >= GameConfig.TROLLEY_WARNING_SEC:
				_publish(Phase.CHARGING, trip_count)
		Phase.CHARGING:
			_check_hits(previous_z, _cart.position.z)
			if phase == Phase.CHARGING and _phase_elapsed >= GameConfig.TROLLEY_CHARGE_SEC:
				_publish(Phase.RETURNING, 0)
		Phase.RETURNING:
			if _phase_elapsed >= GameConfig.TROLLEY_RETURN_SEC:
				_publish(Phase.COUNTING, 0)


func activate() -> void:
	if multiplayer.is_server():
		_publish(Phase.COUNTING, 0)


func deactivate() -> void:
	if multiplayer.is_server() and phase != Phase.OFF:
		_holder = 0
		_publish(Phase.OFF, 0)


func work_order_passage() -> Rect2:
	var start := _strips[0].global_position.z - TRIP_DEAD_ZONE
	var end := _strips[1].global_position.z + TRIP_DEAD_ZONE
	return Rect2(global_position.x - TRIP_HALF_WIDTH, start, TRIP_HALF_WIDTH * 2.0, end - start)


func _scan_players() -> void:
	if not multiplayer.is_server():
		return
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var player := node as Player
		if _can_trigger(player):
			_scan_trip_lines(player)
			if phase != Phase.COUNTING:
				return


func _scan_trip_lines(player: Player) -> void:
	var peer_id := player.get_peer_id()
	var spot := to_local(player.global_position)
	var previous: Vector3 = _last_samples.get(peer_id, spot)
	_last_samples[peer_id] = spot
	var sides: Vector2i = _trip_sides.get(peer_id, Vector2i.ZERO)
	for index in _strips.size():
		var gap := spot.z - _strips[index].position.z
		if absf(gap) < TRIP_DEAD_ZONE:
			continue
		var side := 1 if gap > 0.0 else -1
		var crossed := sides[index] != 0 and sides[index] != side
		sides[index] = side
		if crossed and absf(spot.x) <= TRIP_HALF_WIDTH and absf(previous.x) <= TRIP_HALF_WIDTH \
				and spot.distance_to(previous) <= MAX_SAMPLE_STEP:
			var next_count := trip_count + 1
			var next_phase := Phase.WARNING if next_count == GameConfig.TROLLEY_TRIPS_TO_CHARGE else Phase.COUNTING
			_publish(next_phase, next_count)
			if next_phase == Phase.WARNING:
				break
	_trip_sides[peer_id] = sides


func _check_hits(previous_z: float, current_z: float) -> void:
	if not multiplayer.is_server():
		return
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var player := node as Player
		if not _can_trigger(player):
			continue
		var spot := to_local(player.global_position)
		if absf(spot.x) <= HIT_HALF_WIDTH and spot.z >= previous_z - HIT_LENGTH_MARGIN \
				and spot.z <= current_z + HIT_LENGTH_MARGIN:
			player_hit.emit(player.get_peer_id())
			if phase != Phase.CHARGING:
				return


func _can_trigger(player: Player) -> bool:
	return player != null and not player.is_queued_for_deletion() and not player.is_dead \
		and player.seat_index < 0 and Net.players.has(player.get_peer_id()) \
		and absf(player.global_position.y - global_position.y) <= GROUND_REACH


func _interact_reset(_player: Player, panel: int, pressed: bool) -> void:
	Net.set_trolley_reset(panel, pressed)


func _on_reset_received(peer_id: int, panel: int, pressed: bool) -> void:
	if not multiplayer.is_server():
		return
	if not round_manager.is_playing() or panel < 0 or panel >= _panels.size():
		return
	if not pressed:
		if phase == Phase.BYPASSED and _holder == peer_id and _held_panel == panel:
			_release_reset()
		return
	if phase != Phase.COUNTING and phase != Phase.WARNING:
		return
	if not _can_reach_panel(peer_id, panel):
		return
	_holder = 0 if Net.is_solo else peer_id
	_held_panel = panel
	_publish(Phase.BYPASSED, 0)


func _can_reach_panel(peer_id: int, panel: int) -> bool:
	var player := Player.find_by_peer(get_tree(), peer_id)
	return _can_trigger(player) and absf(to_local(player.global_position).x) <= TRIP_HALF_WIDTH \
		and player.global_position.distance_to(_panels[panel].global_position) <= PANEL_REACH


func _check_reset() -> void:
	if not multiplayer.is_server():
		return
	if Net.is_solo:
		if _phase_elapsed >= GameConfig.SOLO_TROLLEY_BYPASS_SEC:
			_release_reset()
	elif not _can_reach_panel(_holder, _held_panel):
		_release_reset()


func _release_reset() -> void:
	_holder = 0
	_publish(Phase.COUNTING, 0)


func _publish(next_phase: Phase, count: int) -> void:
	if not multiplayer.is_server():
		return
	for peer_id: int in multiplayer.get_peers():
		if Net.players.has(peer_id):
			_sync_state.rpc_id(peer_id, next_phase, count)
	_sync_state(next_phase, count)


@rpc("authority", "call_local", "reliable")
func _sync_state(next_phase: Phase, count: int) -> void:
	var changed := phase != next_phase
	phase = next_phase
	trip_count = count
	if changed:
		_phase_elapsed = 0.0
		if phase == Phase.BYPASSED:
			bypass_started.emit()
		if phase == Phase.COUNTING or phase == Phase.OFF:
			_last_samples.clear()
			_trip_sides.clear()
		_update_motion()
	visible = phase != Phase.OFF
	for index in _panels.size():
		_panels[index].collision_layer = GameConfig.LAYER_DOORS if visible else 0
		_controls[index].enabled = visible
	_refresh_status()
	if phase == Phase.WARNING or phase == Phase.CHARGING:
		_sound.stream = Sfx.beep() if phase == Phase.WARNING else Sfx.thud()
		_sound.play()
	elif phase == Phase.OFF:
		_sound.stop()


func _update_motion() -> void:
	var spot := Vector3.ZERO
	match phase:
		Phase.WARNING:
			spot.x = sin(_phase_elapsed * WARNING_SHAKE_RATE) * WARNING_SHAKE
		Phase.CHARGING:
			spot.z = _rail_end.position.z * clampf(_phase_elapsed / GameConfig.TROLLEY_CHARGE_SEC, 0.0, 1.0)
		Phase.RETURNING:
			spot.z = _rail_end.position.z * (1.0 - clampf(_phase_elapsed / GameConfig.TROLLEY_RETURN_SEC, 0.0, 1.0))
	_cart.position = spot


func _refresh_status(_locale: String = "") -> void:
	if phase == Phase.OFF:
		return
	for sign in _reset_signs:
		sign.text = "WORLD_TROLLEY_RESET"
	for sign in _handoff_signs:
		sign.text = "WORLD_TROLLEY_HANDOFF"
	var tone := AMBER
	match phase:
		Phase.BYPASSED, Phase.RETURNING: tone = TEAL
		Phase.WARNING, Phase.CHARGING: tone = RED
	_rail_material.albedo_color = tone.darkened(0.65)
	_rail_material.emission = tone
	_reset_pilot.albedo_color = tone
	_reset_pilot.emission = tone
	for index in _pips.size():
		_pips[index].visible = index < trip_count
	var key := "WORLD_TROLLEY_COUNT"
	match phase:
		Phase.BYPASSED: key = "WORLD_TROLLEY_BYPASS"
		Phase.WARNING, Phase.CHARGING: key = "WORLD_TROLLEY_CLEAR"
		Phase.RETURNING: key = "WORLD_TROLLEY_RETURNING"
	_status.text = tr(key).format({"count": trip_count, "total": GameConfig.TROLLEY_TRIPS_TO_CHARGE})
	_status.modulate = tone.lightened(0.3)
	var prompt := "HUD_TROLLEY_HOLD_RESET"
	if Net.is_solo:
		prompt = "HUD_TROLLEY_SOLO_RESET"
	if phase == Phase.BYPASSED or phase == Phase.CHARGING or phase == Phase.RETURNING:
		prompt = "HUD_TROLLEY_RESET_BUSY"
	for control in _controls:
		control.prompt_key = prompt
