extends Node
## Multi-process network test. Each role runs as its own headless Godot:
##   godot --headless --path . res://tests/net_smoke.tscn -- --role=host
##   godot --headless --path . res://tests/net_smoke.tscn -- --role=client --name=C1
##   godot --headless --path . res://tests/net_smoke.tscn -- --role=extra
## The host waits for MAX_PLAYERS, gives the extra client time to be refused,
## starts the match and checks that every client's movement reaches it.
## tests/run_net_smoke.ps1 launches all of them.
##
## The runner moves itself to the tree root because starting the match
## changes the current scene, which would free this node.

const PORT: int = 17777
const ADDRESS: String = "127.0.0.1"
const CLIENT_SHIFT: float = 3.0
## This client unlocks and wears a logbook mark before joining.
const MARKED_CLIENT: String = "C2"
const EXTRA_ATTEMPT_WAIT_SEC: float = 8.0
## Gives the host time to check movement before clients start teleporting.
const CONTEST_START_DELAY_SEC: float = 3.0
## Lets a teleported position reach the host before a request is sent.
const POSITION_SETTLE_SEC: float = 1.0
## C1 and C2 both grab this item; C3 asks for FAR_ITEM from outside.
const CONTEST_ITEM: int = 0
const FAR_ITEM: int = 14
const CONTENDERS: PackedStringArray = ["C1", "C2"]
## The host kills this client to check death sync and spectating.
const VICTIM: String = "C3"
## The winner keeps the item this long so every client sees who holds it.
const WINNER_HOLD_SEC: float = 4.0
## Frames to let audio and nodes shut down before quitting (avoids exit leaks).
const SHUTDOWN_FRAMES: int = 30
## The host sets this mannequin pose; clients must see it.
const SYNC_POSE: int = 2
## Closer than this (m) means a decoy and a mannequin share a spot.
const DECOY_CLEARANCE: float = 0.3
const OUTDATED_VERSION: String = "0.0.0-outdated"
## Items spawned by greybox_01 at the start of a round (15 loot + 2 bulky).
const ITEM_COUNT: int = 17
## Lets clients check the result before the host starts the next round.
const ROUND_RESULT_WAIT_SEC: float = 2.0
const COMBAT_TARGET: Vector3 = Vector3(15.3, 0.04, 24.6)

var _failures: int = 0
var _role: String = ""
var _player_name: String = ""
var _final_site: ShiftSites.Site = ShiftSites.Site.MILL
var _port: int = PORT
var _practice: bool = false
var _combat: bool = false
var _crew_slots_at_start: Dictionary[int, int] = {}


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		_relaunch_at_root()
		return
	_parse_args()
	match _role:
		"host":
			if _combat:
				await _run_host_combat()
			elif _practice:
				await _run_host_practice()
			else:
				await _run_host()
		"client":
			if _combat:
				await _run_client_combat()
			elif _practice:
				await _run_client_practice()
			else:
				await _run_client()
		"extra":
			await _run_extra()
		"outdated":
			await _run_outdated()
		_:
			_check(false, "unknown role '%s'" % _role)
	_finish()


func _relaunch_at_root() -> void:
	var runner := Node.new()
	runner.name = "NetSmokeRunner"
	runner.set_script(get_script())
	get_tree().root.add_child.call_deferred(runner)


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--name="):
			_player_name = arg.trim_prefix("--name=")
		elif arg == "--pump":
			_final_site = ShiftSites.Site.PUMP
			_port = PORT + 1
		elif arg == "--practice":
			_practice = true
			_port = PORT + 2
		elif arg == "--combat":
			_combat = true
			_port = PORT + 3


func _run_host_combat() -> void:
	_check(Net.host("Host", _port, ShiftSites.Site.MILL, ShiftSites.Site.OFFICE) == OK, "host opens combat practice")
	var full := await _wait_until(func() -> bool: return Net.players.size() == GameConfig.MAX_PLAYERS, 20.0)
	_check(full, "combat practice admits the full crew")
	await _seconds(EXTRA_ATTEMPT_WAIT_SEC)
	_check(Net.start_game(), "host starts combat practice")
	var office := await _wait_for_combat()
	if office == null:
		return
	var mannequin := office.get_monster()
	mannequin.asleep_for = 40.0
	_teleport_mannequin(mannequin)
	var defeated := await _wait_until(mannequin.health.is_defeated, 17.0)
	_check(defeated and mannequin.health.hits == 3 and not mannequin.is_awake(),
		"host confirms three distinct swings and disables the threat")
	await _check_practice_gear(office)
	await _seconds(3.0)


func _teleport_mannequin(mannequin: Mannequin) -> void:
	mannequin.global_position = COMBAT_TARGET
	mannequin.velocity = Vector3.ZERO


func _run_client_combat() -> void:
	_check(Net.join(ADDRESS, _player_name, _port) == OK, "client joins combat practice")
	_check(await _wait_signal_or_timeout(Net.connected_to_lobby, 15.0), "client receives the combat room")
	var office := await _wait_for_combat()
	if office == null:
		return
	var mannequin := office.get_monster()
	if _player_name == CONTENDERS[0]:
		await _client_swing_mallet(office, mannequin)
	elif _player_name == CONTENDERS[1]:
		await _client_use_gear(office, ShiftContract.Supply.LONG_FLASHLIGHT)
	else:
		await _client_use_gear(office, ShiftContract.Supply.REFLECTOR)
	var killed := await _wait_until(func() -> bool:
		return is_instance_valid(mannequin) and mannequin.health.is_defeated(), 17.0)
	_check(killed and mannequin.health.hits == 3 and not mannequin.is_moving(), "client sees the same defeated mannequin")
	await _check_practice_gear(office)
	await _seconds(1.0)
	await _leave_match()


func _client_use_gear(level: GreyboxLevel, supply: int) -> void:
	var player := level.get_player()
	var gear := level.get_supply_item(supply)
	if gear == null:
		_check(false, "practice spawns the carried supply")
		return
	_teleport(player, gear.global_position + Vector3.BACK * 0.55)
	await _seconds(POSITION_SETTLE_SEC)
	gear.request_pick_up()
	var picked := await _wait_until(func() -> bool: return player.held_item == gear, 5.0)
	_check(picked, "client can pick up the delivered supply")
	if picked:
		player._use_held_gear()
		_check(await _wait_until(func() -> bool: return player.held_item == null, 5.0), "using gear releases the carry slot on the client")


func _check_practice_gear(level: GreyboxLevel) -> void:
	var supplies := level.get_node(^"Supplies") as ShiftSupplies
	var equipped := await _wait_until(func() -> bool:
		var worker := Player.find_by_peer(get_tree(), _peer_id_of(CONTENDERS[1]))
		return worker != null and worker.long_flashlight_seconds > 0 \
			and worker._flashlight.spot_range == GameConfig.LONG_FLASHLIGHT_RANGE, 5.0)
	_check(equipped and not Net.contract.has_supply(ShiftContract.Supply.LONG_FLASHLIGHT),
		"all peers see the same equipped long-range flashlight")
	var placed := await _wait_until(func() -> bool: return supplies.has_node(^"Reflector1"), 5.0)
	_check(placed and not Net.contract.has_supply(ShiftContract.Supply.REFLECTOR),
		"all peers see the same reflector and depleted team stock")


func _client_swing_mallet(office: GreyboxLevel, mannequin: Mannequin) -> void:
	var player := office.get_player()
	var mallet := office.get_mallet()
	_teleport(player, mallet.global_position + Vector3.BACK * 0.65)
	await _seconds(POSITION_SETTLE_SEC)
	mallet.request_pick_up()
	_check(await _wait_until(func() -> bool: return player.held_item == mallet, 5.0), "client picks up the delivered mallet")
	_teleport(player, COMBAT_TARGET + Vector3.BACK * 1.55)
	player.rotation.y = 0.0
	player._head.look_at(COMBAT_TARGET + Vector3.UP * 1.7)
	await _seconds(POSITION_SETTLE_SEC)
	Net._request_mallet_swing.rpc_id(1, Net.contract.id, Net.contract.shift, Net.layout_revision - 1)
	await _seconds(0.25)
	_check(mannequin.health.hits == 0, "a stale swing cannot hit")
	for index in 3:
		Net.request_mallet_swing()
		Net.request_mallet_swing()
		var hit := await _wait_until(func() -> bool:
			return is_instance_valid(mannequin) and mannequin.health.hits >= index + 1, 2.5)
		_check(hit and mannequin.health.hits == index + 1, "client receives hit %d exactly once" % (index + 1))
		await _seconds(GameConfig.MALLET_SWING_INTERVAL + 0.15)


func _wait_for_combat() -> GreyboxLevel:
	var ready := await _wait_until(func() -> bool:
		var level := get_tree().current_scene as GreyboxLevel
		return level != null and level.get_player() != null and level.get_round().is_playing() \
			and level.get_monster() != null and level.get_mallet() != null, 27.0)
	_check(ready, "combat level and its equipment replicate")
	return get_tree().current_scene as GreyboxLevel if ready else null


func _run_host_practice() -> void:
	_check(Net.host("Host", _port, ShiftSites.Site.MILL, ShiftSites.Site.PUMP) == OK, "host opened a practice room")
	_check(not Net.start_game(), "practice uses the same online crew minimum")
	var full := await _wait_until(func() -> bool: return Net.players.size() == GameConfig.MAX_PLAYERS, 20.0)
	_check(full, "practice admits a full crew")
	await _seconds(EXTRA_ATTEMPT_WAIT_SEC)
	_check(Net.start_game(), "practice starts for the registered crew")
	var pump := await _wait_for_practice(-1)
	_check(pump != null and Net.contract.is_final_shift() and Net.contract.shift == 1,
		"the host starts directly in the single-shift pump station")
	if pump == null:
		return
	var round_manager := pump.get_round()
	var loaded := await _wait_until(func() -> bool: return round_manager.collected > 0, 34.0)
	_check(loaded, "the host received cargo brought through the low route by a client")
	round_manager.finish(RoundManager.EndReason.TIME_UP, Net.players.size())
	var report := pump.pump_report.summary
	_check(report.size() == PumpRouteReport.SUMMARY_SIZE and report[0] == 1 and report[1] == 1 and report[2] > 0,
		"host derives the route report from actual replicated movement and deposit")
	_check(report.size() == PumpRouteReport.SUMMARY_SIZE and report[PumpRouteReport.RESERVE_USED_INDEX] == 1
		and report[PumpRouteReport.RESERVE_CROSSINGS_INDEX] == 1
		and is_equal_approx(pump.water_cycle.phase_duration(), _extended_low_duration(pump.water_cycle)),
		"two client requests spend one reserve, and the loaded crossing counts in its window")
	var old_id := pump.get_instance_id()
	var seed_value := Net.layout_seed
	await _seconds(ROUND_RESULT_WAIT_SEC)
	pump.restart_round()
	var replay := await _wait_for_practice(old_id)
	_check(replay != null and Net.layout_seed == seed_value and replay.pump_report.summary.is_empty(),
		"host replays the same practice seed with a fresh report")
	_check(replay != null and not replay.water_cycle.reserve_used, "the host starts the replay with a new reserve")
	var crew_left := await _wait_until(func() -> bool: return Net.players.size() == 1, 5.0)
	_check(crew_left and replay != null and replay.get_round().end_reason == RoundManager.EndReason.CREW_SHORT,
		"all three clients can leave the replay together and the host closes the shift")


func _run_client_practice() -> void:
	_check(Net.join(ADDRESS, _player_name, _port) == OK, "client joined the practice room")
	var joined := await _wait_signal_or_timeout(Net.connected_to_lobby, 15.0)
	_check(joined and Net.practice_site == ShiftSites.Site.PUMP, "lobby displays the host's practice site")
	var pump := await _wait_for_practice(-1)
	_check(pump != null and Net.contract.is_final_shift() and Net.contract.shift_count == 1,
		"client loads the selected site directly")
	if pump == null:
		return
	if _player_name == CONTENDERS[0]:
		await _bring_practice_cargo(pump)
	else:
		await _activate_practice_reserve(pump)
	var report := await _wait_until(func() -> bool: return pump._hud._pump_results.visible, 35.0)
	_check(report and pump.pump_report.summary[0] == 1 and pump.pump_report.summary[1] == 1,
		"client sees the same host-authoritative route report after settlement")
	_check(report and pump.pump_report.summary[PumpRouteReport.RESERVE_CROSSINGS_INDEX] == 1,
		"client receives the team's reserve crossing")
	var old_id := pump.get_instance_id()
	var seed_value := Net.layout_seed
	var replay := await _wait_for_practice(old_id)
	_check(replay != null and Net.layout_seed == seed_value and replay.pump_report.summary.is_empty(),
		"client receives the practice replay with cleared results")
	_check(replay != null and not replay.water_cycle.reserve_used, "the replay returns the reserve on the client")
	# Let the host sample the active replay before this crew leaves together.
	await _seconds(1.0)
	await _leave_match()


func _bring_practice_cargo(level: PumpStationLevel) -> void:
	var player := level.get_player()
	var item := level.get_item(0)
	_teleport(player, item.global_position + Vector3(0.44, 0, 0))
	await _seconds(POSITION_SETTLE_SEC)
	item.request_pick_up()
	_check(await _wait_until(func() -> bool: return player.held_item == item, 3.0), "client picks up real cargo")
	_teleport(player, Vector3(16.5, 0.04, 6.25))
	await _seconds(POSITION_SETTLE_SEC)
	var window := await _wait_until(func() -> bool:
		return level.water_cycle.reserve_used and level.water_cycle.is_in_reserve_window(), 22.0)
	_check(window, "client sees the extended low-water window while holding cargo")
	player.rotation.y = PI
	Input.action_press(InputActions.MOVE_FORWARD)
	var crossed := await _wait_until(func() -> bool: return player.global_position.z >= 15.86, 7.0)
	Input.action_release(InputActions.MOVE_FORWARD)
	_check(crossed, "client walks the full low route before loading")
	_teleport(player, level.get_van().approach_point())
	await _seconds(POSITION_SETTLE_SEC)
	level.get_van().request_deposit()


func _activate_practice_reserve(level: PumpStationLevel) -> void:
	var water := level.water_cycle
	var checks_rejections := _player_name == CONTENDERS[1]
	if checks_rejections:
		Net.request_pump_reserve()
		await _seconds(POSITION_SETTLE_SEC)
		_check(not water.reserve_used, "distant clients cannot start the reserve from the truck")
	var player := level.get_player()
	var button := level.reserve_panel.button_position()
	_teleport(player, Vector3(button.x, 0.04, button.z - 0.90))
	await _seconds(POSITION_SETTLE_SEC)
	if checks_rejections:
		Net._request_pump_reserve.rpc_id(1, Net.contract.id, Net.contract.shift, Net.layout_revision - 1)
		await _seconds(POSITION_SETTLE_SEC)
		_check(not water.reserve_used, "a request from the previous layout cannot spend the reserve")
	else:
		_check(await _wait_until(func() -> bool: return water.reserve_used, 9.0), "teammate activates the reserve first")
	Net.request_pump_reserve()
	var used := await _wait_until(func() -> bool: return water.reserve_used, 3.0)
	_check(used and is_equal_approx(water.phase_duration(), _extended_low_duration(water)),
		"the client receives one extra low-water window")


func _extended_low_duration(water: PumpWaterCycle) -> float:
	return water.durations[PumpWaterCycle.Phase.LOW] + PumpWaterCycle.RESERVE_SECONDS


func _wait_for_practice(old_id: int) -> PumpStationLevel:
	var ready := await _wait_until(func() -> bool:
		var level := get_tree().current_scene as PumpStationLevel
		return (level != null and level.get_instance_id() != old_id and level.is_node_ready()
			and level.get_player() != null and level.get_round().is_playing()), 27.0)
	return get_tree().current_scene as PumpStationLevel if ready else null


func _run_host() -> void:
	_check(Net.host("Host", _port, _final_site) == OK, "host started on port %d" % _port)
	_check(not Net.can_start_game(), "cannot start with 1 player")
	_check(not Net.start_game(), "start_game refused with 1 player")
	var full := await _wait_until(func() -> bool: return Net.players.size() == GameConfig.MAX_PLAYERS, 40.0)
	_check(full, "lobby reached %d players (has %d)" % [GameConfig.MAX_PLAYERS, Net.players.size()])
	_check(Net.can_start_game(), "can start with a full lobby")
	await _seconds(EXTRA_ATTEMPT_WAIT_SEC)
	_check(Net.players.size() == GameConfig.MAX_PLAYERS, "extra player was not admitted")

	_check(Net.start_game(), "match started")
	var spawned := await _wait_until(func() -> bool: return _level_players().size() == GameConfig.MAX_PLAYERS, 30.0)
	_check(spawned, "host sees %d players (has %d)" % [GameConfig.MAX_PLAYERS, _level_players().size()])
	_check(await _wait_until(func() -> bool: return not Net.is_loading_screen_shown(), 10.0), "host loading screen clears once seated")
	var arrival := await _wait_until(_arrival_synced, 10.0)
	_check(arrival, "host sees all players seated during arrival")
	var engine_started := await _wait_until(_truck_engine_playing, 5.0)
	_check(engine_started, "host hears engine during arrival")
	var ready := await _wait_until(func() -> bool: return (get_tree().current_scene as GreyboxLevel).get_round().is_playing(), 25.0)
	_check(ready, "host sees arrival complete")
	var host_level := get_tree().current_scene as GreyboxLevel
	_check_office_layout(host_level)
	_check_mannequins_on_host(host_level)
	var monster := host_level.get_monster()
	_check(monster != null, "mannequin spawned on the host")
	# This test is about sync, not the chase: keep every mannequin asleep.
	for sleeper in host_level.get_monsters():
		sleeper.asleep_for = INF
	if monster != null:
		monster.pose_index = SYNC_POSE
	var moved := await _wait_until(_all_clients_moved, 15.0)
	_check(moved, "every client's movement reached the host")
	await _run_host_music_check(monster)
	await _run_host_contest()
	# Let clients finish their own checks before the host leaves.
	await _seconds(3.0)


func _run_host_music_check(monster: Mannequin) -> void:
	if monster == null:
		return
	# Reproduce movement while keeping the AI asleep, isolating audio replication.
	for _frame in 60:
		monster.position.x += 0.04
		await get_tree().physics_frame
	var music := monster.get_node(^"Music") as AudioStreamPlayer3D
	_check(music.playing, "host plays music while mannequin moves")
	await _seconds(0.6)
	_check(music.playing, "host keeps music playing briefly after mannequin stops")
	await _seconds(monster.music_stop_delay_sec)
	_check(not music.playing, "host stops music after the movement tail")
	monster.pose_index = SYNC_POSE
	var client := Player.find_by_peer(get_tree(), _peer_id_of("C1"))
	_check(client != null and not client.is_flashlight_on(), "client flashlight off state reached the host")


func _run_host_contest() -> void:
	var level := get_tree().current_scene as GreyboxLevel
	var item := level.get_item(CONTEST_ITEM)
	var door := level.get_doors()[0]
	var taken := await _wait_until(func() -> bool: return item.is_held() and door.is_open, 20.0)
	_check(taken, "contested item taken and door opened by clients")
	_check(_is_contender(item.holder_id), "item went to one contender (holder %d)" % item.holder_id)
	var holders := 0
	for player in level.get_players():
		if player.held_item == item:
			holders += 1
	_check(holders == 1, "exactly one player holds the item (got %d)" % holders)
	_check(not level.get_item(FAR_ITEM).is_held(), "far pick-up was refused")
	await _run_host_round(level, item)


## The winner loads the item into the van; the host ends the round and starts
## the next one, and every peer must follow.
func _run_host_round(level: GreyboxLevel, item: Item) -> void:
	var value := item.data.value
	var item_count := level.get_items().size()
	var round_manager := level.get_round()
	var deposited := await _wait_until(
		func() -> bool: return level.get_item(CONTEST_ITEM) == null and round_manager.collected == value, 20.0)
	_check(deposited, "winner loaded the item into the van (+%d)" % value)
	_check(level.get_items().size() == item_count - 1, "deposited item removed on the host")
	round_manager.add_collected(round_manager.quota - round_manager.collected)
	var trip := level.get_trip()
	var boarded := await _wait_until(func() -> bool: return trip.seats.has(_peer_id_of("C1")) and trip.seats.has(_peer_id_of("C2")), 20.0)
	_check(boarded and trip.driver_id == _peer_id_of("C1"), "host sees same boarded players and driver")
	if not boarded:
		for peer_id: int in [_peer_id_of("C1"), _peer_id_of("C2")]:
			var candidate := Player.find_by_peer(get_tree(), peer_id)
			if candidate != null:
				print("  DEBUG boarding ", peer_id, " position=", candidate.global_position, " van=", trip.van.global_position, " distance=", trip.van.distance_to(candidate.global_position), " seats=", trip.seats, " driver=", trip.driver_id)
	var engine_started := await _wait_until(_truck_engine_playing, 10.0)
	_check(engine_started, "host hears engine during departure")
	var ended := await _wait_until(func() -> bool: return round_manager.phase == RoundManager.Phase.ENDED, 20.0)
	var victim := Player.find_by_peer(get_tree(), _peer_id_of(VICTIM))
	_check(ended and round_manager.success and round_manager.end_reason == RoundManager.EndReason.DRIVER_LEFT and round_manager.survivors == 2 and round_manager.left_names.has("C3") and round_manager.left_names.has("Host") and victim != null and victim.is_dead, "driver leaves client behind with matching result")
	var work_light := ShiftContract.Supply.WORK_LIGHT
	var banked := round_manager.collected
	_check(Net.contract.settled and Net.contract.banked == banked, "host banks the surviving team's loot once")
	var ordered := await _wait_until(func() -> bool: return Net.contract.has_ordered(work_light), 10.0)
	_check(ordered, "host accepted a supply order from the clients")
	var reflectors := await _wait_until(func() -> bool: return Net.contract.ordered_count(ShiftContract.Supply.REFLECTOR) == 2, 8.0)
	_check(reflectors, "the host accepts a second marker after the first order is confirmed")
	await _seconds(ROUND_RESULT_WAIT_SEC)
	_check(Net.contract.credits == _expected_delivery_credits(banked), "racing orders charge only for the accepted quantities")
	var old_level_id := level.get_instance_id()
	var old_layout_code := Net.layout_code
	level.restart_round()
	var restarted := await _wait_until(func() -> bool: return _is_new_round(old_level_id), 30.0)
	_check(restarted, "new round running with %d players" % GameConfig.MAX_PLAYERS)
	_check(restarted and Net.layout_code != old_layout_code, "next shift selects a different site")
	_check(Net.contract.shift == 2 and Net.contract.banked == banked and Net.contract.has_supply(work_light)
		and Net.contract.available_count(ShiftContract.Supply.REFLECTOR) == 2,
		"host preserved the contract and delivered the order across the scene reload")
	if restarted:
		await _run_host_contract_tail()


func _run_host_contract_tail() -> void:
	var second := get_tree().current_scene as GreyboxLevel
	_check_site(second, ShiftSites.Site.WAREHOUSE)
	var supplies := second.get_node(^"Supplies") as ShiftSupplies
	var placed := await _wait_until(func() -> bool: return supplies.has_node(^"WorkLight"), 30.0)
	_check(placed and Net.players.size() == GameConfig.MAX_PLAYERS - 1
		and not Net.contract.has_supply(ShiftContract.Supply.WORK_LIGHT), "a three-player crew deploys the shared light once")
	var dispatch := second.get_dispatch()
	var signalled := await _wait_until(func() -> bool: return dispatch._pings > 0, 10.0)
	_check(signalled and dispatch.selected_zone == 1 and dispatch._pings == 1,
		"host accepts only the current shift and rate limits simultaneous signals")
	var jaw := (second as WarehouseLevel).cargo_jaw
	var bait := second.get_item(second.get_item_spawns().size())
	var warned := await _wait_until(func() -> bool: return jaw.phase == CargoJaw.State.WARNING, 14.0)
	_check(warned, "the host detects the client's carried bait")
	var taken := await _wait_until(func() -> bool: return bait.carried_by_monster, 8.0)
	_check(taken and bait.holder_id == Item.NO_HOLDER, "the host transfers the single item to the jaw")
	var two_remain := await _wait_until(func() -> bool:
		return Net.players.size() == GameConfig.MIN_PLAYERS and not bait.carried_by_monster, 12.0)
	_check(two_remain and bait.global_position.x > WarehouseLevel.LANE.end.x,
		"the jaw releases the original loot after a player disconnects")
	if not two_remain:
		return
	_check(dispatch.lamp_on and dispatch._lamp_uses == 1, "handoff lamp keeps its timer when its operator disconnects")
	var round_manager := second.get_round()
	var before := Net.contract.credits
	var loaded := await _wait_until(func() -> bool: return round_manager.work_order_completed, 10.0)
	_check(loaded and Net.contract.last_work_order_reward == 0, "client deposits the verified crate before settlement")
	second.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	_check(not dispatch.lamp_on, "settling turns off the handoff lamp")
	_check(Net.contract.last_work_order_reward == GameConfig.WORK_ORDER_REWARD
		and Net.contract.credits == before + round_manager.collected + GameConfig.WORK_ORDER_REWARD,
		"the host pays the warehouse work order once")
	var offered := await _wait_until(func() -> bool: return Net.offers_site_choice(), 3.0)
	var final_seed := Net.offered_seed(_final_site)
	Net.choose_final_site(_final_site)
	await _seconds(POSITION_SETTLE_SEC)
	_check(offered and final_seed != 0 and Net.final_site == _final_site,
		"the host offers a seeded site sheet and only its own pick counts")
	second.restart_round()
	var third := await _wait_for_final_shift()
	_check(third != null, "two players can finish loading the contract's final shift")
	if third == null:
		return
	_check_site(third, _final_site)
	_check(Net.layout_seed == final_seed and third.get_variant() == ShiftSites.variant_for(_final_site, final_seed),
		"the final shift uses the seed and variant from the sheet")
	_check(not third.get_round().work_order_completed and Net.contract.last_work_order_reward == 0,
		"the next shift starts without the warehouse work order")
	if third is PumpStationLevel:
		await _run_host_pump(third as PumpStationLevel)
	else:
		await _run_host_mill(third as SewingMillLevel)
	var remaining := Net.contract.target - Net.contract.banked
	third.get_round().add_collected(remaining)
	third.get_round().finish(RoundManager.EndReason.TIME_UP, 1)
	_check(Net.contract.banked == Net.contract.target, "final settlement meets the fixed target")
	var completed_id := Net.contract.id
	await _seconds(ROUND_RESULT_WAIT_SEC)
	third.restart_round()
	var interrupted := await _wait_until(func() -> bool:
		var level := get_tree().current_scene as GreyboxLevel
		return (Net.contract.id > completed_id and level != null and level.is_node_ready()
			and level.get_round().end_reason == RoundManager.EndReason.CREW_SHORT), 20.0)
	_check(interrupted and Net.contract.banked == 0 and not Net.lock_next_shift(),
		"losing the last client interrupts the new contract and blocks another shift")


func _run_host_mill(level: SewingMillLevel) -> void:
	var stalker := level.seam_stalker
	var warned := await _wait_until(func() -> bool: return stalker.phase == SeamStalker.State.WARNING, 10.0)
	_check(warned, "the host sees the wrong door trigger the stalker's warning")
	var open := await _wait_until(func() -> bool: return stalker.doors.any(
		func(door: Door) -> bool: return door.is_open), 10.0)
	_check(open, "the host opens the unguarded door for the client")


func _run_host_pump(level: PumpStationLevel) -> void:
	var water := level.water_cycle
	await _seconds(1.5)
	for expected: PumpWaterCycle.Phase in [
		PumpWaterCycle.Phase.RISING, PumpWaterCycle.Phase.HIGH, PumpWaterCycle.Phase.FALLING, PumpWaterCycle.Phase.LOW,
	]:
		water.phase_elapsed = water.durations[water.phase]
		await _seconds(0.9)
		_check(water.phase == expected, "host publishes pump phase %d" % expected)
	var crawler := level.crawler
	_check(crawler.phase == PipeCrawler.State.HIDDEN and crawler.global_position.is_equal_approx(crawler.pipe_mouth),
		"the host returns the crawler to the pipe")


func _run_client() -> void:
	if _player_name == MARKED_CLIENT:
		Profile.record_contract("net-smoke", false)
		Profile.choose_mark(Profile.Mark.CONTRACTOR)
	_check(Net.join(ADDRESS, _player_name, _port) == OK, "join started")
	var in_lobby := await _wait_signal_or_timeout(Net.connected_to_lobby, 20.0)
	_check(in_lobby, "joined the lobby")
	_check(Net.final_site == _final_site, "the lobby displays the final site selected by the host")
	_check(not Net.can_start_game(), "client cannot start the match")
	var spawned := await _wait_until(func() -> bool: return _level_players().size() == GameConfig.MAX_PLAYERS, 60.0)
	_check(spawned, "client sees %d players (has %d)" % [GameConfig.MAX_PLAYERS, _level_players().size()])
	var level := get_tree().current_scene as GreyboxLevel
	var me := level.get_player() if level != null else null
	_check(me != null and me.is_multiplayer_authority(), "client controls its own player")
	_check_office_layout(level)
	_check(await _wait_until(func() -> bool: return not Net.is_loading_screen_shown(), 10.0), "loading screen clears once we are seated")
	if me == null:
		return
	var arrival := await _wait_until(_arrival_synced, 10.0)
	_check(arrival, "client sees all players seated during arrival")
	await _check_mannequins_on_client(get_tree().current_scene as GreyboxLevel)
	var engine_started := await _wait_until(_truck_engine_playing, 5.0)
	_check(engine_started, "client hears engine during arrival")
	var ready := await _wait_until(func() -> bool: return level.get_round().is_playing(), 25.0)
	_check(ready, "client sees arrival complete")
	for other in _level_players():
		if other != me and other.is_multiplayer_authority():
			_check(false, "client must not control player %s" % other.name)
	var local_body := me.get_node(^"Body") as WorkerBody
	var remote_body := Player.find_by_peer(get_tree(), 1).get_node(^"Body") as WorkerBody
	_check(local_body != null and not local_body.visible and remote_body != null and remote_body.visible,
		"client sees other crew in PPE and keeps its own first-person view")
	var visible_numbers: Array[String] = []
	for player in _level_players():
		_crew_slots_at_start[player.get_peer_id()] = player.crew_slot
		var body := player.get_node(^"Body") as WorkerBody
		if body != null and body._crew_numbers[0].text == "%02d" % (player.crew_slot + 1) \
				and not visible_numbers.has(body._crew_numbers[0].text):
			visible_numbers.append(body._crew_numbers[0].text)
	_check(visible_numbers.size() == GameConfig.MAX_PLAYERS, "a full crew displays four distinct uniform numbers")
	_check_marks()
	var monster_spawned := await _wait_until(func() -> bool: return level.get_monster() != null, 10.0)
	_check(monster_spawned, "client mannequin loaded before movement audio check")
	if not monster_spawned:
		return
	if _player_name == "C1" and me.is_flashlight_on():
		me.toggle_flashlight()
	me.global_position.x += CLIENT_SHIFT
	var monster := level.get_monster()
	var music := monster.get_node(^"Music") as AudioStreamPlayer3D
	var heard := await _wait_until(func() -> bool: return music.playing, 10.0)
	_check(heard, "client plays music from synced mannequin movement")
	var silent := await _wait_until(func() -> bool: return not music.playing, 5.0)
	_check(silent, "client stops music when synced mannequin stops")
	await _seconds(CONTEST_START_DELAY_SEC)
	await _run_client_contest(me)
	if Net.is_online():
		var host_left := await _wait_until(func() -> bool: return not Net.is_online(), 60.0)
		_check(host_left, "host ended the session")


func _run_client_contest(me: Player) -> void:
	var level := get_tree().current_scene as GreyboxLevel
	var item := level.get_item(CONTEST_ITEM)
	var door := level.get_doors()[0]
	if _player_name in CONTENDERS:
		# Two spots next to the item so the contenders don't overlap.
		var offset := Vector3(1.5, 0.0, 1.0) if _player_name == CONTENDERS[0] else Vector3(1.0, 0.0, 2.0)
		_teleport(me, Vector3(item.global_position.x, 0.1, item.global_position.z) + offset)
		await _seconds(POSITION_SETTLE_SEC)
		item.request_pick_up()
	else:
		var far_item := level.get_item(FAR_ITEM)
		far_item.request_pick_up()
		_teleport(me, door.global_position + Vector3(1.5, 0.1, 0.5))
		await _seconds(POSITION_SETTLE_SEC)
		door.request_set_open(true)
		await _seconds(POSITION_SETTLE_SEC)
		_check(not far_item.is_held(), "host refused a far pick-up")

	var settled := await _wait_until(func() -> bool: return item.is_held() and door.is_open, 15.0)
	_check(settled, "sees the contested item taken and the door open")
	var winner := item.holder_id
	_check(_is_contender(winner), "item went to one contender (holder %d)" % winner)
	var i_won := winner == me.get_peer_id()
	_check((me.held_item == item) == i_won, "local held item matches the host's decision")
	await _run_client_round(level, me, item, i_won)


func _run_client_round(level: GreyboxLevel, me: Player, item: Item, i_won: bool) -> void:
	var value := item.data.value
	var round_manager := level.get_round()
	if i_won:
		await _seconds(WINNER_HOLD_SEC)
		var van := level.get_van()
		_teleport(me, van.approach_point())
		await _seconds(POSITION_SETTLE_SEC)
		van.request_deposit()
	# The host tops up the quota right after the deposit, so only a minimum holds.
	var deposited := await _wait_until(
		func() -> bool: return level.get_item(CONTEST_ITEM) == null and round_manager.collected >= value, 15.0)
	_check(deposited and me.held_item == null, "deposit seen on this peer (+%d)" % value)
	await _run_client_departure(level, me)
	await _check_victim(level)
	var engine_started := await _wait_until(_truck_engine_playing, 10.0)
	_check(engine_started, "client hears engine during departure")
	var ended := await _wait_until(func() -> bool: return round_manager.phase == RoundManager.Phase.ENDED, 20.0)
	_check(ended and round_manager.success and round_manager.end_reason == RoundManager.EndReason.DRIVER_LEFT and round_manager.survivors == 2 and round_manager.left_names.has("C3") and round_manager.left_names.has("Host"), "same driver departure result as the host")
	var banked := round_manager.collected
	var work_light := ShiftContract.Supply.WORK_LIGHT
	_check(Net.contract.settled and Net.contract.banked == banked, "client receives the same banked amount")
	_check(not round_manager.work_order_completed and Net.contract.last_work_order_reward == 0,
		"ordinary loot does not fulfill a work order or prevent departure")
	if _player_name in CONTENDERS:
		Net.order_supply(work_light)
		Net._request_supply_order.rpc_id(1, Net.contract.id, Net.contract.shift, ShiftContract.Supply.REFLECTOR, 0)
	await _check_marker_order()
	var ordered := await _wait_until(func() -> bool: return Net.contract.has_ordered(work_light), 8.0)
	_check(ordered, "client receives one ordered light")
	var old_level_id := level.get_instance_id()
	var old_layout_code := Net.layout_code
	var restarted := await _wait_until(func() -> bool: return _is_new_round(old_level_id), 30.0)
	_check(restarted, "new round loaded after play again")
	_check(restarted and Net.layout_code != old_layout_code, "client loads the different site on the next shift")
	_check(Net.contract.shift == 2 and Net.contract.banked == banked and Net.contract.credits == _expected_delivery_credits(banked)
		and Net.contract.has_supply(work_light) and Net.contract.available_count(ShiftContract.Supply.REFLECTOR) == 2,
		"second shift shows the agreed purchases and unchanged banked loot")
	var next := get_tree().current_scene as GreyboxLevel
	_check(next != null and not next.get_player().is_dead, "client is alive in the next shift")
	_check_crew_slots()
	_check_site(next, ShiftSites.Site.WAREHOUSE)
	if restarted:
		await _run_client_contract_tail(next)


func _check_marker_order() -> void:
	var supply := ShiftContract.Supply.REFLECTOR
	var reached := await _wait_until(func() -> bool: return Net.contract.ordered_count(supply) == 1, 6.0)
	_check(reached, "competing requests for the same marker produce one order")
	if _player_name == CONTENDERS[0] and reached:
		await _seconds(0.5)
		Net.order_supply(supply)


func _expected_delivery_credits(banked: int) -> int:
	var price: int = ShiftContract.CATALOG[ShiftContract.Supply.REFLECTOR]["price"]
	return GameConfig.CONTRACT_STARTING_CREDITS + banked - GameConfig.WORK_LIGHT_PRICE - price * 2


func _run_client_contract_tail(second: GreyboxLevel) -> void:
	if _player_name == VICTIM:
		await _leave_match()
		return
	var second_round := second.get_round()
	var playing := await _wait_until(second_round.is_playing, 25.0)
	_check(playing, "second shift starts with the remaining crew")
	var supplies := second.get_node(^"Supplies") as ShiftSupplies
	if playing and _player_name == CONTENDERS[0]:
		_teleport(second.get_player(), second.get_van().approach_point())
		await _seconds(POSITION_SETTLE_SEC)
		Net._request_supply_use.rpc_id(1, Net.contract.id, Net.contract.shift - 1, Net.layout_revision,
			ShiftContract.Supply.WORK_LIGHT, NodePath())
		await _seconds(POSITION_SETTLE_SEC)
		_check(Net.contract.has_supply(ShiftContract.Supply.WORK_LIGHT) and not supplies.has_node(^"WorkLight"),
			"an old shift cannot spend the current shift's supply")
		supplies.request_use(ShiftContract.Supply.WORK_LIGHT)
	var placed := await _wait_until(func() -> bool: return supplies.has_node(^"WorkLight"), 10.0)
	_check(placed and not Net.contract.has_supply(ShiftContract.Supply.WORK_LIGHT), "client sees the shared light and spent stock")
	await _run_client_dispatch(second)
	await _run_client_warehouse(second as WarehouseLevel)
	if not Net.is_online():
		return
	var settled := await _wait_until(func() -> bool: return second_round.phase == RoundManager.Phase.ENDED, 10.0)
	_check(settled, "second shift settles on the client")
	_check(second_round.work_order_completed and Net.contract.last_work_order_reward == GameConfig.WORK_ORDER_REWARD
		and second._hud._result_detail.text.contains(tr("ROUND_WORK_ORDER_REWARD").format({"reward": GameConfig.WORK_ORDER_REWARD})),
		"the extraction reward and results reach the surviving client")
	var offered := await _wait_until(func() -> bool: return Net.offers_site_choice(), 5.0)
	var sheet := second._hud._site_sheet
	_check(offered and sheet.visible and Net.final_site == _final_site
		and sheet._cards.all(func(card: Button) -> bool: return card.disabled),
		"the client sees the host's site sheet without picking")
	var sheet_seed := Net.offered_seed(_final_site)
	var other := ShiftSites.FINAL_SITES[(ShiftSites.FINAL_SITES.find(_final_site) + 1) % ShiftSites.FINAL_SITES.size()]
	Net.choose_final_site(other)
	var third := await _wait_for_final_shift()
	_check(third != null, "two-player crew reaches the third shift on the client")
	if third == null:
		return
	_check_crew_slots()
	_check_site(third, _final_site)
	_check(Net.layout_seed == sheet_seed and third.get_variant() == ShiftSites.variant_for(_final_site, sheet_seed),
		"every client loads the variant named on its sheet")
	var zone := "WORLD_PUMP_HANDOFF" if _final_site == ShiftSites.Site.PUMP else "WORLD_DISPATCH_VIEW"
	_check(not third.get_dispatch().lamp_on and third.get_dispatch().selected_zone == 0
		and third.get_dispatch().zone_key(0) == zone, "the final site clears old dispatch state")
	_check(third.get_survey().reports.is_empty() and not third.get_survey().surveyed.has(true),
		"the final site starts with a blank survey map")
	if third is PumpStationLevel:
		await _run_client_pump(third as PumpStationLevel)
	else:
		await _run_client_mill(third as SewingMillLevel)
	var final_round := third.get_round()
	var ended := await _wait_until(func() -> bool: return final_round.phase == RoundManager.Phase.ENDED, 10.0)
	_check(ended and Net.contract.banked == Net.contract.target, "client receives the completed contract")
	var completed_id := Net.contract.id
	var new_contract := await _wait_until(func() -> bool: return Net.contract.id > completed_id, 15.0)
	_check(new_contract, "client sees a fresh contract before leaving")
	await _leave_match()


## Only the marked client unlocked a sleeve mark; every peer must draw it the same way.
func _check_marks() -> void:
	var matching := 0
	for player in _level_players():
		var crew_name: String = Net.players.get(player.get_peer_id(), "")
		var marked := crew_name == MARKED_CLIENT
		var expected := Profile.Mark.CONTRACTOR if marked else Profile.Mark.NONE
		var body := player.get_node(^"Body") as WorkerBody
		if player.mark == expected and body._mark_bands[0].visible == marked:
			matching += 1
	_check(matching == GameConfig.MAX_PLAYERS and not Net.contract.hard, "every peer shows C2's sleeve mark and nobody else's")


func _check_crew_slots() -> void:
	var workers := _level_players()
	_check(not workers.is_empty() and workers.all(func(player: Player) -> bool:
		return _crew_slots_at_start.get(player.get_peer_id(), -1) == player.crew_slot),
		"returning crew keep their uniform numbers across shifts")


func _run_client_dispatch(level: GreyboxLevel) -> void:
	var dispatch := level.get_dispatch()
	var first_operator := _player_name == CONTENDERS[0]
	var at := dispatch.control_position(ShiftDispatch.Action.ZONE if first_operator else ShiftDispatch.Action.LAMP)
	_teleport(level.get_player(), Vector3(at.x, 0.1, at.z - 1.05))
	var locale_before := TranslationServer.get_locale()
	var muted_before := AudioServer.is_bus_mute(0)
	TranslationServer.set_locale("en" if first_operator else "vi")
	AudioServer.set_bus_mute(0, not first_operator)
	if first_operator:
		await _seconds(POSITION_SETTLE_SEC)
		Net._request_dispatch.rpc_id(1, Net.contract.id, Net.contract.shift, Net.layout_revision - 1, ShiftDispatch.Action.ZONE)
		Net._request_dispatch.rpc_id(1, Net.contract.id, Net.contract.shift - 1, Net.layout_revision, ShiftDispatch.Action.ZONE)
		await _seconds(POSITION_SETTLE_SEC)
		_check(dispatch.selected_zone == 0, "old layout and shift dispatch requests are rejected")
		Net.request_dispatch(ShiftDispatch.Action.ZONE)
		Net.request_dispatch(ShiftDispatch.Action.RALLY)
		Net.request_dispatch(ShiftDispatch.Action.HELP)
	var heard := await _wait_until(func() -> bool: return level._hud._dispatch_label.visible, 7.0)
	var expected := "Rally • Weighing lane" if first_operator else "Tập kết • Làn cân"
	_check(heard and dispatch.selected_zone == 1 and level._hud._dispatch_zone == 1
		and level._hud._dispatch_action == ShiftDispatch.Action.RALLY
		and level._hud._dispatch_label.text.contains(expected), "named rally is readable in the peer's language with or without audio")
	if not first_operator:
		Net.request_dispatch(ShiftDispatch.Action.RETURN)
	await _seconds(0.4)
	_check(level._hud._dispatch_action == ShiftDispatch.Action.RALLY, "a burst does not replace the rally")
	await _run_client_survey(level, first_operator)
	AudioServer.set_bus_mute(0, muted_before)
	TranslationServer.set_locale(locale_before)


## C1 reports from the first post; every client must see the same map state.
func _run_client_survey(level: GreyboxLevel, reporter: bool) -> void:
	var survey := level.get_survey()
	var reporter_id: int = Net.players.find_key(CONTENDERS[0])
	if reporter:
		var post := survey.posts[0]
		var front := post.cell - post.wall
		_teleport(level.get_player(), Vector3(front.x + 0.5, 0.1, front.y + 0.5))
		await _seconds(POSITION_SETTLE_SEC)
		Net._request_survey.rpc_id(1, Net.contract.id, Net.contract.shift, Net.layout_revision - 1, 1)
		Net.request_survey(0)
	var reported := await _wait_until(func() -> bool: return survey.reports.has(reporter_id), 7.0)
	_check(reported and survey.surveyed[0] and not survey.surveyed[1] and survey.reports[reporter_id].post == 0
		and level._hud._survey_label.visible, "a survey report reaches every client; old-layout reports are dropped")
	var board := level.get_van().get_node(^"SurveyBoard") as SurveyBoard
	var number := "%02d" % (Net.get_crew_slot(reporter_id) + 1)
	_check(board._crew_label.text.contains(number) and board._markers[Net.get_crew_slot(reporter_id)].visible,
		"the truck map places the reporter by uniform number")


func _run_client_warehouse(level: WarehouseLevel) -> void:
	var jaw := level.cargo_jaw
	var bait := level.get_item(level.get_item_spawns().size())
	var player := level.get_player()
	if _player_name == CONTENDERS[0]:
		_teleport(player, bait.global_position + Vector3(0.5, 0.0, 0.0))
		await _seconds(POSITION_SETTLE_SEC)
		bait.request_pick_up()
		_check(await _wait_until(func() -> bool: return player.held_item == bait, 5.0), "client takes a real item as bait")
		_teleport(player, Vector3(17.3, 0.1, 12.6))
	var warned := await _wait_until(func() -> bool: return jaw.phase == CargoJaw.State.WARNING, 13.0)
	_check(warned, "both clients see the cargo jaw warn at the same phase")
	if _player_name == CONTENDERS[0] and warned:
		bait.request_drop(Transform3D(Basis.IDENTITY, Vector3(17.3, 0.82, 11.5)), Vector3.ZERO)
		_teleport(player, Vector3(16.5, 0.1, 18.3))
	var taken := await _wait_until(func() -> bool: return bait.carried_by_monster, 7.0)
	_check(taken and bait.holder_id == Item.NO_HOLDER, "client sees the same item taken by the jaw")
	_check(jaw.global_position.distance_to(WarehouseLevel.DEN) > 1.0,
		"client receives the jaw's movement as well as its phase")
	if _player_name == CONTENDERS[1]:
		Net.request_dispatch(ShiftDispatch.Action.LAMP)
		_check(await _wait_until(func() -> bool: return level.get_dispatch().lamp_on, 3.0),
			"operator receives the handoff circuit after requesting it")
		await _leave_match()
		return
	var released := await _wait_until(func() -> bool: return not bait.carried_by_monster, 9.0)
	_check(released and bait.global_position.x > WarehouseLevel.LANE.end.x and not player.is_dead,
		"client sees the bait returned to the holding area and survives")
	_check(level.get_dispatch().lamp_on or level.get_round().phase == RoundManager.Phase.ENDED,
		"remaining crew receives the handoff circuit before settlement")
	await _recover_work_order_crate(level, bait)


func _recover_work_order_crate(level: WarehouseLevel, crate: Item) -> void:
	var verified := await _wait_until(func() -> bool: return crate.work_order_verified, 3.0)
	_check(verified and crate.work_order_target and not level.get_round().work_order_completed,
		"client sees the verified tag before delivering a specific crate")
	_teleport(level.get_player(), Vector3(crate.global_position.x - 0.65, 0.1, crate.global_position.z))
	await _seconds(POSITION_SETTLE_SEC)
	crate.request_pick_up()
	_check(await _wait_until(func() -> bool: return level.get_player().held_item == crate, 3.0),
		"client recovers the same crate from the holding bay")
	_teleport(level.get_player(), level.get_van().approach_point())
	await _seconds(POSITION_SETTLE_SEC)
	level.get_van().request_deposit()


func _run_client_mill(level: SewingMillLevel) -> void:
	var stalker := level.seam_stalker
	var player := level.get_player()
	var ready := await _wait_until(func() -> bool: return stalker.phase == SeamStalker.State.LATCHED, 7.0)
	_check(ready, "client sees the stalker latch onto a transfer door")
	var index := posmod(Net.layout_seed, stalker.doors.size())
	var wrong := stalker.doors[index]
	var safe := stalker.doors[1 - index]
	_teleport(player, stalker.anchors[index] + Vector3(0.0, 0.07, 0.7))
	await _seconds(POSITION_SETTLE_SEC)
	wrong.request_set_open(true)
	var warned := await _wait_until(func() -> bool: return stalker.phase == SeamStalker.State.WARNING, 5.0)
	_check(warned and not wrong.is_open, "the wrong door stays closed and the stalker warns on the client")
	_teleport(player, stalker.anchors[1 - index] + Vector3(0.0, 0.07, 0.35))
	await _seconds(POSITION_SETTLE_SEC)
	safe.request_set_open(true)
	_check(await _wait_until(func() -> bool: return safe.is_open, 6.0), "the other door opens on both peers")

func _run_client_pump(level: PumpStationLevel) -> void:
	var player := level.get_player()
	var water := level.water_cycle
	_teleport(player, Vector3(7.0, PumpStationLevel.DECK_HEIGHT + 0.06, 11.0))
	var ready := await _wait_until(func() -> bool:
		return water.phase == PumpWaterCycle.Phase.RISING and level.crawler.phase == PipeCrawler.State.EMERGING, 8.0)
	_check(ready, "client sees the warning and the crawler emerging")
	var high := await _wait_until(func() -> bool:
		return water.phase == PumpWaterCycle.Phase.HIGH and level.crawler.phase == PipeCrawler.State.HUNTING, 4.0)
	_check(high and water.slows_at(Vector3(16.5, 0.05, 11.0)) and not water.slows_at(player.global_position),
		"the flooded basin and dry catwalk agree with the host")
	var drained := await _wait_until(func() -> bool:
		return water.phase == PumpWaterCycle.Phase.LOW and level.crawler.phase == PipeCrawler.State.HIDDEN, 5.0)
	_check(drained and not player.is_dead, "the water drains and the client stays safe on the catwalk")



func _leave_match() -> void:
	Net.return_to_menu()
	var at_menu := await _wait_until(func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == Net.MENU_SCENE_PATH, 10.0)
	_check(at_menu and not Net.is_online(), "leaving unloads the level and returns to the menu")


func _check_office_layout(level: GreyboxLevel) -> void:
	if level == null or Net.layout_modules.is_empty():
		_check(false, "received the host's modular office")
		return
	var shortcut := OfficeLayout.SHORTCUTS[Net.layout_modules[-2]]
	var door := level.get_node_or_null(NodePath("Door_%d_%d" % [shortcut.x, shortcut.y])) as Door
	var rows_text := "".join(Net.layout_rows)
	var doors := rows_text.count("D") + rows_text.count("O")
	_check(Net.layout_code == level.get_layout_fingerprint() and level.get_doors().size() == doors
		and level.get_items().size() == ITEM_COUNT and door != null and door.is_open == (Net.layout_modules[-1] == 1),
		"office %s agrees with host on geometry, loot and shortcut state" % Net.layout_code.left(12))


func _check_site(level: GreyboxLevel, site: ShiftSites.Site) -> void:
	_check(level != null and level.get_site() == site and Net.level_id == site
		and level.get_layout_fingerprint() == Net.layout_code and _count_loot(level) == _layout_loot()
		and level.get_monsters().is_empty(), "industrial site %d matches the host layout and loot" % site)


## Loot the host's rows promise; seeded variants stock extra items.
func _layout_loot() -> int:
	var counts := ShiftSites.loot_counts(Net.layout_rows)
	return counts.x + counts.y


func _count_loot(level: GreyboxLevel) -> int:
	var count := 0
	for item: Item in level.get_items():
		if item.data.is_loot():
			count += 1
	return count


func _wait_for_final_shift() -> GreyboxLevel:
	var ready := await _wait_until(func() -> bool:
		var level := get_tree().current_scene as GreyboxLevel
		return (Net.contract.is_final_shift() and level != null and level.is_node_ready()
			and level.get_round().phase >= RoundManager.Phase.PLAYING
			and level.get_players().size() == GameConfig.MIN_PLAYERS), 25.0)
	return get_tree().current_scene as GreyboxLevel if ready else null


func _run_client_departure(level: GreyboxLevel, me: Player) -> void:
	var trip := level.get_trip()
	var quota_ready := await _wait_until(func() -> bool: return level.get_round().collected >= level.get_round().quota, 15.0)
	_check(quota_ready, "quota reached on client")
	if _player_name == "C2":
		await _wait_until(func() -> bool: return trip.driver_id == _peer_id_of("C1"), 10.0)
	if _player_name in CONTENDERS:
		var deadline := Time.get_ticks_msec() + 10000
		while not trip.seats.has(me.get_peer_id()) and Time.get_ticks_msec() < deadline:
			var offset := Vector3.RIGHT if _player_name == "C2" else Vector3.ZERO
			_teleport(me, trip.van.approach_point() + offset)
			await _seconds(POSITION_SETTLE_SEC)
			if not trip.seats.has(me.get_peer_id()):
				trip.request_board_toggle()
			await _seconds(POSITION_SETTLE_SEC)
	var boarded := await _wait_until(func() -> bool: return trip.seats.has(_peer_id_of("C1")) and trip.seats.has(_peer_id_of("C2")), 15.0)
	_check(boarded and trip.driver_id == _peer_id_of("C1") and level.get_round().is_playing(), "client sees same phase, seats and driver")
	if _player_name == "C1":
		await _seconds(POSITION_SETTLE_SEC)
		trip.request_driver_hold(true)


func _check_victim(level: GreyboxLevel) -> void:
	_check(level.get_monster() != null, "mannequin spawned on this peer")
	var monster := level.get_monster()
	var posed := await _wait_until(func() -> bool: return monster != null and monster.pose_index == SYNC_POSE, 10.0)
	_check(posed, "mannequin pose synced from the host")
	var victim := Player.find_by_peer(get_tree(), _peer_id_of(VICTIM))
	if victim == null:
		_check(false, "victim player exists")
		return
	var dead := await _wait_until(func() -> bool: return victim.is_dead, 10.0)
	_check(dead and not victim.visible, "%s's death seen on this peer" % VICTIM)
	if _player_name != VICTIM:
		return
	var spectator := level.get_node_or_null(^"Spectator") as Spectator
	var target := spectator.get_target() if spectator != null else null
	_check(target != null and not target.is_dead, "dead player spectates a living player")


func _peer_id_of(player_name: String) -> int:
	for peer_id: int in Net.players.keys():
		if Net.players[peer_id] == player_name:
			return peer_id
	return 0


## Four players face GameConfig.mannequin_count(4) mannequins that wake one
## after another (spawn order = wake order).
func _check_mannequins_on_host(level: GreyboxLevel) -> void:
	var monsters := level.get_monsters()
	var expected := GameConfig.mannequin_count(Net.players.size())
	_check(monsters.size() == expected, "host spawned %d mannequins for %d players (got %d)" % [expected, Net.players.size(), monsters.size()])
	var staggered := true
	for index in range(1, monsters.size()):
		staggered = staggered and monsters[index].asleep_for > monsters[index - 1].asleep_for
	_check(staggered, "mannequins wake one after another")


## Spawn data travels with the spawner, so a client must have the same number
## of mannequins and must have applied the secret showroom swap: no decoy may
## stand where a real mannequin is.
func _check_mannequins_on_client(level: GreyboxLevel) -> void:
	var expected := GameConfig.mannequin_count(Net.players.size())
	var spawned := await _wait_until(func() -> bool: return level.get_monsters().size() == expected, 10.0)
	_check(spawned, "client sees %d mannequins (got %d)" % [expected, level.get_monsters().size()])
	var clashes := 0
	for node in get_tree().get_nodes_in_group(PropFactory.DECOY_GROUP):
		var decoy := node as Node3D
		for monster in level.get_monsters():
			var gap := Vector2(decoy.global_position.x - monster.global_position.x,
				decoy.global_position.z - monster.global_position.z)
			if gap.length() < DECOY_CLEARANCE:
				clashes += 1
	_check(clashes == 0, "showroom swap matches the host (no decoy on a real mannequin)")


## A client with another build is refused with a clear reason.
func _run_outdated() -> void:
	Net.game_version = OUTDATED_VERSION
	_check(Net.join(ADDRESS, "Old", _port) == OK, "outdated join started")
	var refused := await _wait_until(func() -> bool: return not Net.last_end_reason_key.is_empty(), 20.0)
	var reason := Net.last_end_reason_key
	_check(refused and reason == "ERR_VERSION_MISMATCH", "outdated build refused with ERR_VERSION_MISMATCH (got '%s')" % reason)


func _run_extra() -> void:
	_check(Net.join(ADDRESS, "Extra", _port) == OK, "extra join started")
	# join_failed carries an argument, so poll the stored reason instead.
	var refused := await _wait_until(func() -> bool: return not Net.last_end_reason_key.is_empty(), 20.0)
	var reason := Net.last_end_reason_key
	_check(refused and reason == "ERR_ROOM_FULL", "extra player refused with ERR_ROOM_FULL (got '%s')" % reason)


func _all_clients_moved() -> bool:
	var level := get_tree().current_scene as GreyboxLevel
	if level == null:
		return false
	var spawns := level.get_player_spawns()
	var peer_ids: Array[int] = []
	peer_ids.assign(Net.players.keys())
	peer_ids.sort()
	for index in peer_ids.size():
		if peer_ids[index] == 1:
			continue
		var player := level.get_node_or_null(NodePath("Players/%d" % peer_ids[index])) as Player
		if player == null or absf(player.global_position.x - spawns[index].x) < CLIENT_SHIFT * 0.8:
			return false
	return true


func _is_new_round(old_level_id: int) -> bool:
	var level := get_tree().current_scene as GreyboxLevel
	if level == null or level.get_instance_id() == old_level_id or not level.is_node_ready():
		return false
	var round_manager := level.get_round()
	return (round_manager.phase == RoundManager.Phase.ARRIVING and round_manager.collected == 0
		and level.get_players().size() == GameConfig.MAX_PLAYERS
		and _count_loot(level) == ITEM_COUNT
		and level.get_supply_item(ShiftContract.Supply.REFLECTOR, 1) != null)


func _arrival_synced() -> bool:
	var level := get_tree().current_scene as GreyboxLevel
	if level == null or level.get_round().phase != RoundManager.Phase.ARRIVING:
		return false
	for peer_id: int in Net.players.keys():
		if not level.get_trip().seats.has(peer_id):
			return false
		var player := Player.find_by_peer(get_tree(), peer_id)
		if player == null or not (player.get_node(^"Footsteps") as Footsteps).boarded:
			return false
	return level.get_trip().driver_id == 0


func _truck_engine_playing() -> bool:
	var level := get_tree().current_scene as GreyboxLevel
	if level == null or not is_instance_valid(level.get_van()):
		return false
	return (level.get_van().get_node(^"EngineSound") as AudioStreamPlayer3D).playing


func _is_contender(peer_id: int) -> bool:
	var player_name: String = Net.players.get(peer_id, "")
	return player_name in CONTENDERS


func _teleport(player: Player, at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO


func _level_players() -> Array[Player]:
	var level := get_tree().current_scene as GreyboxLevel
	if level == null or not level.is_node_ready():
		return []
	return level.get_players()


func _wait_until(condition: Callable, timeout_sec: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var done: bool = condition.call()
		if done:
			return true
		await get_tree().process_frame
	return false


func _wait_signal_or_timeout(target_signal: Signal, timeout_sec: float) -> bool:
	var fired := [false]
	var mark := func() -> void: fired[0] = true
	target_signal.connect(mark, CONNECT_ONE_SHOT)
	return await _wait_until(func() -> bool: return fired[0] == true, timeout_sec)


func _seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


func _check(condition: bool, label: String) -> void:
	var tag := "[%s %s]" % [_role, _player_name]
	if condition:
		print("  PASS ", tag, " ", label)
	else:
		_failures += 1
		print("  FAIL ", tag, " ", label)


func _finish() -> void:
	print("NET SMOKE %s: %s (%d failed)" % [_role, "OK" if _failures == 0 else "FAILED", _failures])
	Net.leave()
	get_tree().unload_current_scene()
	for _frame in SHUTDOWN_FRAMES:
		await get_tree().process_frame
	get_tree().quit(0 if _failures == 0 else 1)
