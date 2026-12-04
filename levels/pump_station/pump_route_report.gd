class_name PumpRouteReport
extends Node
## Counts continuous, loaded crossings and matches the same loot at the truck.

signal summary_received

enum Route { LOW, DECK }

class Crossing:
	var route: int
	var item: Item
	var holder_revision: int
	var previous: Vector3
	var started_from_north: bool
	var entered: bool
	var saw_rising_water: bool

class Handoff:
	var route: int
	var at_sec: float

const ROUTE_KEYS: PackedStringArray = ["WORLD_PUMP_BASIN", "WORLD_PUMP_CATWALK"]
const REPORT_DIRECTORY: String = "user://pump-playtest"
const APPROACH_DISTANCE: float = 1.10
const MAX_STEP: float = 1.5
const TURNBACK_MARGIN: float = 0.20
const STRIDE: int = 3
const ROUTE_COUNT: int = 2
const REROUTES_INDEX: int = ROUTE_COUNT * STRIDE
const RESERVE_USED_INDEX: int = REROUTES_INDEX + 1
const RESERVE_CROSSINGS_INDEX: int = RESERVE_USED_INDEX + 1
const SUMMARY_SIZE: int = RESERVE_CROSSINGS_INDEX + 1

var round_manager: RoundManager
var water: PumpWaterCycle
var deck_passage: Rect2
var deck_height: float
var summary: PackedInt32Array = []

var _samples: Dictionary[int, Crossing] = {}
var _handoffs: Dictionary[int, Handoff] = {}
var _turned_back: Dictionary[int, bool] = {}
var _crossings: PackedInt32Array = [0, 0]
var _delivered: PackedInt32Array = [0, 0]
var _delivery_ms: PackedInt32Array = [0, 0]
var _turnbacks: int = 0
var _reroutes: int = 0
var _reserve_crossings: int = 0


func _ready() -> void:
	process_physics_priority = 1
	set_physics_process(multiplayer.is_server())
	if multiplayer.is_server():
		round_manager.round_ended.connect(_report_round)
		Net.player_left.connect(_forget_peer)


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server() or not round_manager.is_playing():
		return
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var player := node as Player
		if player != null:
			_sample(player)


func note_deposit(item: Item) -> void:
	if not multiplayer.is_server() or not round_manager.is_playing():
		return
	var key := item.get_instance_id()
	var handoff: Handoff = _handoffs.get(key)
	if handoff != null:
		_delivered[handoff.route] += 1
		_delivery_ms[handoff.route] += roundi(maxf(_elapsed() - handoff.at_sec, 0.0) * 1000.0)
	_handoffs.erase(key)
	_turned_back.erase(key)


func get_summary_text() -> String:
	if summary.size() != SUMMARY_SIZE:
		return ""
	var lines := PackedStringArray()
	for route in ROUTE_COUNT:
		var offset := route * STRIDE
		var delivered := summary[offset + 1]
		var line := tr("ROUND_PUMP_ROUTE").format({
			"route": tr(ROUTE_KEYS[route]), "crossings": summary[offset], "delivered": delivered,
		})
		if delivered > 0:
			var average := "%.1f" % (float(summary[offset + 2]) / (1000.0 * delivered))
			line += " " + tr("ROUND_PUMP_AVERAGE").format({"seconds": average})
		lines.append(line)
	lines.append(tr("ROUND_PUMP_REROUTES").format({"count": summary[REROUTES_INDEX]}))
	if summary[RESERVE_USED_INDEX] > 0:
		lines.append(tr("ROUND_PUMP_RESERVE_USED").format({"count": summary[RESERVE_CROSSINGS_INDEX]}))
	else:
		lines.append(tr("ROUND_PUMP_RESERVE_UNUSED"))
	return "\n".join(lines)


func _sample(player: Player) -> void:
	var peer := player.get_peer_id()
	var item := player.held_item
	var at := player.global_position
	if (player.is_dead or player.seat_index >= 0 or not is_instance_valid(item)
			or item.is_queued_for_deletion() or item.holder_id != peer or not item.data.is_loot()):
		_samples.erase(peer)
		return
	var route := _route_at(at)
	if route < 0:
		_samples.erase(peer)
		return
	var bounds := water.basin if route == Route.LOW else deck_passage
	var trace: Crossing = _samples.get(peer)
	if (trace == null or trace.route != route or trace.item != item or trace.holder_revision != item.holder_revision
			or at.distance_to(trace.previous) > MAX_STEP):
		trace = Crossing.new()
		trace.route = route
		trace.item = item
		trace.holder_revision = item.holder_revision
		trace.started_from_north = at.z <= bounds.position.y
		_samples[peer] = trace
	trace.previous = at
	if not trace.started_from_north:
		trace.started_from_north = at.z <= bounds.position.y
		return
	_update_crossing(trace, bounds, at.z)


func _update_crossing(trace: Crossing, bounds: Rect2, z: float) -> void:
	if z > bounds.position.y + TURNBACK_MARGIN:
		trace.entered = true
		trace.saw_rising_water = trace.saw_rising_water or water.phase in [
			PumpWaterCycle.Phase.RISING, PumpWaterCycle.Phase.HIGH,
		]
	var key := trace.item.get_instance_id()
	if z >= bounds.end.y:
		_record_crossing(trace.route, key)
		trace.started_from_north = false
		trace.entered = false
		trace.saw_rising_water = false
	elif trace.entered and z <= bounds.position.y - TURNBACK_MARGIN:
		if trace.route == Route.LOW and trace.saw_rising_water:
			_turnbacks += 1
			_turned_back[key] = true
		trace.entered = false
		trace.saw_rising_water = false


func _record_crossing(route: int, key: int) -> void:
	_crossings[route] += 1
	if route == Route.LOW and water.is_in_reserve_window():
		_reserve_crossings += 1
	var handoff := Handoff.new()
	handoff.route = route
	handoff.at_sec = _elapsed()
	_handoffs[key] = handoff
	if _turned_back.erase(key) and route == Route.DECK:
		_reroutes += 1


func _route_at(at: Vector3) -> int:
	if at.y < 0.8 and _inside_approach(water.basin, at):
		return Route.LOW
	if at.y >= deck_height - 0.12 and at.y <= deck_height + 0.4 and _inside_approach(deck_passage, at):
		return Route.DECK
	return -1


func _inside_approach(bounds: Rect2, at: Vector3) -> bool:
	return (at.x >= bounds.position.x and at.x <= bounds.end.x
		and at.z >= bounds.position.y - APPROACH_DISTANCE and at.z <= bounds.end.y + APPROACH_DISTANCE)


func _forget_peer(peer: int) -> void:
	_samples.erase(peer)


func _elapsed() -> float:
	return round_manager.duration_sec - round_manager.time_left


func _report_round(_success: bool, _collected: int, _quota: int) -> void:
	if not multiplayer.is_server() or round_manager.end_reason == RoundManager.EndReason.CREW_SHORT:
		return
	var values := PackedInt32Array()
	for route in ROUTE_COUNT:
		values.append_array(PackedInt32Array([_crossings[route], _delivered[route], _delivery_ms[route]]))
	values.append_array(PackedInt32Array([_reroutes, int(water.reserve_used), _reserve_crossings]))
	_receive_summary.rpc(values)
	if GameConfig.records_playtest_metrics():
		_save_report()


@rpc("authority", "call_local", "reliable")
func _receive_summary(values: PackedInt32Array) -> void:
	summary = values
	summary_received.emit()


func _save_report() -> void:
	var folder := ProjectSettings.globalize_path(REPORT_DIRECTORY)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_warning("Could not create pump playtest report directory.")
		return
	var name := "%d-%d-%d.json" % [floori(Time.get_unix_time_from_system() * 1000.0), OS.get_process_id(), Net.layout_revision]
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	if file == null:
		push_warning("Could not save pump playtest report.")
		return
	file.store_string(JSON.stringify({
		"seed": Net.layout_seed, "practice": Net.is_practice(), "solo": Net.is_solo,
		"crossings": Array(_crossings), "delivered": Array(_delivered), "delivery_ms_total": Array(_delivery_ms),
		"low_turnbacks": _turnbacks, "reroutes_to_deck": _reroutes,
		"reserve_used": water.reserve_used, "reserve_crossings": _reserve_crossings,
	}))
