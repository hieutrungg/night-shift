class_name ShiftDispatch
extends Node3D
## The host validates the nearby operator and owns the state for this shift.

signal ping_received(action: int, zone: int, sender: int, expires_at: float)

enum Action { ZONE, RALLY, HELP, RETURN, LAMP, FIELD_SWITCH }

const ACTION_KEYS: PackedStringArray = [
	"WORLD_DISPATCH_ZONE", "WORLD_DISPATCH_RALLY", "WORLD_DISPATCH_HELP",
	"WORLD_DISPATCH_RETURN", "WORLD_DISPATCH_LAMP", "WORLD_DISPATCH_TIMER",
]
const METRICS_PATH: String = "user://dispatch-playtest.jsonl"
const BOARD_SAMPLE_SEC: float = 0.5
const REACH: float = 2.8
const STATUS_IDLE: Color = Color("#abbab2")
const STATUS_READY: Color = Color("#a8e7bd")
const STATUS_ACTIVE: Color = Color("#f5ce82")
const STATUS_COOLDOWN: Color = Color("#e99170")

var van: Van
var round_manager: RoundManager
var site: ShiftSites.Site

var selected_zone: int = 0
var lamp_on: bool = false
var _off_at: float = 0.0
var _ready_at: float = 0.0
var _ping_ready_at: float = 0.0
var _zone_ready_at: float = 0.0
var _zone_keys: PackedStringArray
var _console: DispatchConsole
var _lamp: SpotLight3D
var _lens: StandardMaterial3D
var _field_switch: StaticBody3D
var _field_pilot: StandardMaterial3D
var _shown_second: int = -1
var _shown_phase: int = -1

var _first_loot_sec: float = -1.0
var _pings: int = 0
var _lamp_uses: int = 0
var _board_player_sec: float = 0.0
var _sample_elapsed: float = 0.0
var _events: Array[Dictionary] = []


func _ready() -> void:
	_build_site()
	_console = DispatchConsole.new()
	_console.name = "DispatchConsole"
	_console.position = van.to_local(van.approach_point()) + Vector3(-1.30, 1.36, 0.86)
	van.add_child(_console)
	_console.build(self)
	if multiplayer.is_server():
		Net.dispatch_requested.connect(_on_request)
		round_manager.round_ended.connect(_record_metrics)
	Net.dispatch_state_received.connect(_on_state)
	Net.dispatch_ping_received.connect(_on_ping)
	Settings.locale_changed.connect(_on_locale_changed)
	round_manager.collected_changed.connect(_on_loot_changed)
	_refresh_console()


func _process(delta: float) -> void:
	var playing := round_manager.is_playing()
	if multiplayer.is_server():
		if lamp_on and (not playing or elapsed() >= _off_at):
			Net.publish_dispatch_state(selected_zone, false, _off_at, _ready_at)
		if playing:
			_sample_board(delta)
	_lamp.visible = playing and lamp_on
	_lens.emission_energy_multiplier = 0.9 if _lamp.visible else 0.04
	var second := ceili(round_manager.time_left)
	if second != _shown_second or round_manager.phase != _shown_phase:
		_refresh_console()


func zone_key(zone: int) -> String:
	return _zone_keys[zone]


func elapsed() -> float:
	return round_manager.duration_sec - round_manager.time_left


## Where the handoff lamp hangs, in level space.
func handoff_point() -> Vector3:
	return _lamp.position


func control_position(action: int) -> Vector3:
	if action == Action.FIELD_SWITCH:
		return _field_switch.global_position
	return _console.button_position(action)


func note_deposit() -> void:
	if _first_loot_sec < 0.0:
		_first_loot_sec = elapsed()


func can_use(player: Player, action: int) -> bool:
	if not round_manager.is_playing() or not is_instance_valid(player) or player.is_dead or player.seat_index >= 0:
		return false
	if action < Action.ZONE or action > Action.FIELD_SWITCH:
		return false
	if action == Action.FIELD_SWITCH and not is_instance_valid(_field_switch):
		return false
	if action == Action.LAMP and Net.is_solo:
		return false
	if (action == Action.LAMP or action == Action.FIELD_SWITCH) and (lamp_on or elapsed() < _ready_at):
		return false
	return player.global_position.distance_to(control_position(action)) <= REACH


func use(_player: Player, action: int) -> void:
	Net.request_dispatch(action)


func _on_request(peer_id: int, action: int) -> void:
	var player := Player.find_by_peer(get_tree(), peer_id)
	if not can_use(player, action):
		return
	var now := elapsed()
	match action:
		Action.ZONE:
			if now >= _zone_ready_at:
				_zone_ready_at = now + GameConfig.DISPATCH_ZONE_INTERVAL_SEC
				Net.publish_dispatch_state((selected_zone + 1) % _zone_keys.size(), lamp_on, _off_at, _ready_at)
		Action.RALLY, Action.HELP, Action.RETURN:
			if now >= _ping_ready_at:
				_ping_ready_at = now + GameConfig.DISPATCH_PING_INTERVAL_SEC
				_pings += 1
				var zone := _zone_keys.size() - 1 if action == Action.RETURN else selected_zone
				_measure_event(action, zone)
				Net.publish_dispatch_ping(action, zone, peer_id, now + GameConfig.DISPATCH_PING_SEC)
		Action.LAMP, Action.FIELD_SWITCH:
			_lamp_uses += 1
			_measure_event(action, 0)
			var off := now + GameConfig.DISPATCH_LIGHT_SEC
			Net.publish_dispatch_state(selected_zone, true, off, off + GameConfig.DISPATCH_COOLDOWN_SEC)


func _on_state(zone: int, lit: bool, off_at: float, ready_at: float) -> void:
	if zone < 0 or zone >= _zone_keys.size():
		return
	selected_zone = zone
	lamp_on = lit
	_off_at = off_at
	_ready_at = ready_at
	_lamp.visible = lit and round_manager.is_playing()
	_lens.emission_energy_multiplier = 0.9 if lit else 0.04
	_refresh_console()


func _on_ping(action: int, zone: int, sender: int, expires_at: float) -> void:
	if action < Action.RALLY or action > Action.RETURN or zone < 0 or zone >= _zone_keys.size():
		return
	if round_manager.is_playing() and elapsed() < expires_at:
		ping_received.emit(action, zone, sender, expires_at)


func _refresh_console() -> void:
	_shown_second = ceili(round_manager.time_left)
	_shown_phase = round_manager.phase
	var clock := "%02d:%02d" % [floori(_shown_second / 60.0), _shown_second % 60]
	var lamp_key := "WORLD_DISPATCH_READY"
	var status := STATUS_READY
	var remaining := 0
	if not round_manager.is_playing():
		lamp_key = "WORLD_DISPATCH_STANDBY"
		status = STATUS_IDLE
	elif lamp_on:
		lamp_key = "WORLD_DISPATCH_ON"
		status = STATUS_ACTIVE
		remaining = maxi(0, ceili(_off_at - elapsed()))
	elif elapsed() < _ready_at:
		lamp_key = "WORLD_DISPATCH_COOLDOWN"
		status = STATUS_COOLDOWN
		remaining = ceili(_ready_at - elapsed())
	elif Net.is_solo:
		lamp_key = "WORLD_DISPATCH_SOLO"
	_console.show_status(tr(ShiftSites.TITLES[site]), tr(zone_key(selected_zone)), clock,
		"$%d / %d" % [round_manager.collected, round_manager.quota],
		tr(lamp_key).format({"seconds": remaining}), status)
	if _field_pilot != null:
		_field_pilot.albedo_color = status
		_field_pilot.emission = status
		_field_pilot.emission_energy_multiplier = 0.22 if status == STATUS_IDLE else 0.66


func _on_locale_changed(_locale: String) -> void:
	_refresh_console()


func _on_loot_changed(_collected: int, _quota: int) -> void:
	_refresh_console()


func _build_site() -> void:
	var light_at: Vector3
	var switch_at: Vector3
	var switch_turn: float = 0.0
	match site:
		ShiftSites.Site.OFFICE:
			_zone_keys = ["WORLD_DISPATCH_LOBBY", "WORLD_DISPATCH_HALL", "WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(18.5, 2.33, 19.0)
			switch_at = Vector3(19.78, 1.22, 19.49)
			switch_turn = -PI * 0.5
			_zone_sign(Vector3(18.5, 2.20, 10.0), zone_key(1))
		ShiftSites.Site.WAREHOUSE:
			_zone_keys = ["WORLD_DISPATCH_WAIT", "WORLD_DISPATCH_SCALE", "WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.5, 2.33, 18.7)
			switch_at = Vector3(18.45, 1.22, 19.88)
			switch_turn = PI
			_zone_sign(Vector3(16.5, 2.20, 14.25), zone_key(1))
		ShiftSites.Site.MILL:
			_zone_keys = ["WORLD_DISPATCH_VIEW", "WORLD_DISPATCH_GATE_A", "WORLD_DISPATCH_GATE_B", "WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.0, 2.33, 11.80)
			switch_at = Vector3(16.0, 1.22, 11.62)
		ShiftSites.Site.PUMP:
			_zone_keys = ["WORLD_PUMP_HANDOFF", "WORLD_PUMP_CATWALK", "WORLD_PUMP_BASIN", "WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.5, 2.33, 17.8)
			switch_at = Vector3(18.74, 1.22, 19.86)
			switch_turn = PI
		ShiftSites.Site.SCRAP:
			_zone_keys = ["WORLD_DISPATCH_LOBBY", "WORLD_SCRAP_METAL", "WORLD_SCRAP_QUIET", "WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.5, 2.33, 17.8)
			switch_at = Vector3(18.74, 1.22, 19.86)
			switch_turn = PI
		ShiftSites.Site.SUBSTATION:
			_zone_keys = ["WORLD_SUBSTATION_CONTROL", "WORLD_SUBSTATION_HALL", "WORLD_SUBSTATION_GALLERY",
				"WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.5, 2.33, 17.8)
			switch_at = Vector3(18.74, 1.22, 19.86)
			switch_turn = PI
		ShiftSites.Site.COLD_STORAGE:
			_zone_keys = ["WORLD_COLD_STORAGE_DOCK", "WORLD_COLD_STORAGE_HALL", "WORLD_COLD_STORAGE_CORRIDOR",
				"WORLD_DISPATCH_TRUCK"]
			light_at = Vector3(16.5, 2.33, 17.8)
			switch_at = Vector3(18.74, 1.22, 19.86)
			switch_turn = PI
	_zone_sign(light_at + Vector3(0, -0.19, 0.33), zone_key(0))
	_build_fixture(light_at)
	if Net.is_solo:
		_field_pilot = IndustrialGraphics.material(STATUS_IDLE, 0.22)
		_field_switch = DispatchConsole.build_field_switch(self, switch_at, switch_turn, self, _field_pilot)


func _build_fixture(light_at: Vector3) -> void:
	var housing := IndustrialGraphics.textured_material(Color("#424a44"), IndustrialGraphics.Finish.METAL)
	var cage := IndustrialGraphics.material(Color("#666757"))
	_lens = IndustrialGraphics.material(Color("#bf9f64"), 0.04)
	for offset: float in [-0.23, 0.23]:
		IndustrialGraphics.rod(self, light_at + Vector3(offset, 0.123, 0.0),
			light_at + Vector3(offset, 0.65, 0.0), 0.025, 0.027, housing, 8)
		IndustrialGraphics.box(self, light_at + Vector3(offset, 0.649, 0.0), Vector3(0.13, 0.035, 0.14), housing)
	IndustrialGraphics.bezel(self, light_at + Vector3.UP * 0.08, Vector3(0.75, 0.43, 0.16),
		0.07, housing).rotation.x = PI * 0.5
	IndustrialGraphics.bezel(self, light_at, Vector3(0.61, 0.31, 0.07), 0.043, _lens).rotation.x = PI * 0.5
	for offset: float in [-0.26, -0.13, 0.0, 0.13, 0.26]:
		IndustrialGraphics.rod(self, light_at + Vector3(offset, -0.046, -0.175),
			light_at + Vector3(offset, -0.046, 0.175), 0.008, 0.008, cage, 8)
	_lamp = SpotLight3D.new()
	_lamp.name = "HandoffLamp"
	_lamp.position = light_at - Vector3.UP * 0.07
	_lamp.rotation.x = -PI * 0.5
	_lamp.light_color = Color("#ffdf98")
	_lamp.light_energy = 3.1
	_lamp.spot_range = 7.0
	_lamp.spot_angle = 68.0
	_lamp.shadow_enabled = true
	_lamp.hide()
	_lamp.add_to_group(MannequinSight.LIGHT_GROUP)
	add_child(_lamp)


func _zone_sign(at: Vector3, key: String) -> void:
	IndustrialGraphics.plaque(self, at, key, 1.26, 0.0014)


func _sample_board(delta: float) -> void:
	_sample_elapsed += delta
	if _sample_elapsed < BOARD_SAMPLE_SEC:
		return
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var player := node as Player
		if (player != null and not player.is_dead and player.seat_index < 0
				and player.global_position.distance_to(_console.global_position) <= REACH):
			_board_player_sec += _sample_elapsed
	_sample_elapsed = 0.0


func _record_metrics(_success: bool, _collected: int, _quota: int) -> void:
	if lamp_on:
		Net.publish_dispatch_state(selected_zone, false, _off_at, _ready_at)
	if not GameConfig.records_playtest_metrics():
		return
	var record := {
		"contract": Net.contract.id, "shift": Net.contract.shift, "site": int(site),
		"solo": Net.is_solo, "first_loot_sec": snappedf(_first_loot_sec, 0.1),
		"pings": _pings, "lamp_uses": _lamp_uses,
		"board_player_sec": snappedf(_board_player_sec, 0.1), "left_behind": round_manager.left_names.size(),
		"events": _events,
	}
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(METRICS_PATH) else FileAccess.WRITE
	var file := FileAccess.open(METRICS_PATH, mode)
	if file == null:
		push_warning("Could not write dispatch playtest metrics")
		return
	file.seek_end()
	file.store_line(JSON.stringify(record))


func _measure_event(action: int, zone: int) -> void:
	_events.append({
		"at_sec": snappedf(elapsed(), 0.1), "action": ACTION_KEYS[action], "zone": zone_key(zone),
	})
