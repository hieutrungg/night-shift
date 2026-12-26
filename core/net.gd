extends Node
## Autoload "Net": hosting, joining, the lobby roster and starting a match.
## The host (peer 1) owns the roster; clients only send requests.

signal roster_changed
signal connected_to_lobby
signal join_failed(reason_key: String)
signal all_players_loaded
signal player_left(peer_id: int)
signal contract_changed
signal supply_use_received(peer_id: int, supply: int, target: NodePath)
signal trolley_reset_received(peer_id: int, panel: int, pressed: bool)
signal dispatch_requested(peer_id: int, action: int)
signal dispatch_state_received(zone: int, lit: bool, off_at: float, ready_at: float)
signal dispatch_ping_received(action: int, zone: int, sender: int, expires_at: float)
signal pump_reserve_requested(peer_id: int)
signal mallet_swing_requested(peer_id: int)
signal survey_requested(peer_id: int, post: int)
signal survey_report_received(post: int, sender: int, at_sec: float)
signal site_offer_changed

const MENU_SCENE_PATH: String = "res://ui/main_menu/main_menu.tscn"
const NO_PRACTICE: int = -1
const MAX_NAME_LENGTH: int = 16
## Lets the rejection message reach the peer before it is disconnected.
const KICK_DELAY_SEC: float = 0.5
const LOADING_SCREEN_FRAMES: int = 2
## A refused client gives up on its own if the host never kicks it.
const REJECT_FALLBACK_SEC: float = 3.0
const LEAVE_FALLBACK_SEC: float = 2.0

## peer id -> display name. Only the host edits it; clients receive copies.
var players: Dictionary[int, String] = {}
## Logbook mark each crew member wears (Profile.Mark), set from their own profile.
var marks: Dictionary[int, int] = {}
## Host choice for the next contract, shown in every lobby.
var hard_contract: bool = false
var in_game: bool = false
## True for an offline single-player match (no network peer at all).
var is_solo: bool = false
var contract: ShiftContract = ShiftContract.new()
var level_id: ShiftSites.Site = ShiftSites.Site.OFFICE
var final_site: ShiftSites.Site = ShiftSites.Site.MILL
var practice_site: int = NO_PRACTICE
var layout_revision: int = 0
var layout_seed: int = 0
var layout_modules: PackedInt32Array = []
var layout_rows: PackedStringArray = []
var layout_code: String = ""
## Seeds rolled for each of ShiftSites.FINAL_SITES before the final shift, so the
## sheet can name every variant before the host chooses.
var site_offer: PackedInt32Array = []
var _offer_shift: Vector2i = Vector2i(-1, -1)
## Translation key explaining why the last session ended; the menu shows it once.
var last_end_reason_key: String = ""

var _local_name: String = ""
## Sent when joining; the host refuses a different build. Tests override it.
var game_version: String = GameConfig.GAME_VERSION
var _loaded_peers: Array[int] = []
var _crew_slots: Dictionary[int, int] = {}
## Reason the host gave for refusing us, while we wait to be disconnected.
var _pending_rejection: String = ""
var _leaving_match: bool = false
var _loading_screen: LoadingScreen = null
var _restarting_match: bool = false
var _loading_level: bool = false
var _level_timer: Timer


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_level_timer = Timer.new()
	_level_timer.name = "LevelLoadTimer"
	_level_timer.one_shot = true
	_level_timer.timeout.connect(_on_level_load_timeout)
	add_child(_level_timer)


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func is_practice() -> bool:
	return practice_site != NO_PRACTICE


func host(player_name: String, port: int = GameConfig.DEFAULT_PORT,
		last_site: ShiftSites.Site = ShiftSites.Site.MILL, drill_site: int = NO_PRACTICE, hard: bool = false) -> Error:
	_close_peer()
	var peer := ENetMultiplayerPeer.new()
	# One spare slot so an extra peer can be told "room full" instead of timing out.
	var error := peer.create_server(port, GameConfig.MAX_PLAYERS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_set_session_sites(last_site, drill_site, hard)
	players[1] = _clean_name(player_name, 1)
	marks[1] = Profile.worn_mark()
	_set_window_title(players[1])
	roster_changed.emit()
	connected_to_lobby.emit()
	return OK


func join(address: String, player_name: String, port: int = GameConfig.DEFAULT_PORT) -> Error:
	_close_peer()
	_local_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address.strip_edges(), port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	return OK


func leave() -> void:
	_close_peer()


func return_to_menu(reason_key: String = "") -> void:
	if reason_key.is_empty() and is_online() and not multiplayer.is_server() \
			and players.has(multiplayer.get_unique_id()):
		if _leaving_match:
			return
		_leaving_match = true
		var peer := multiplayer.multiplayer_peer
		_request_leave.rpc_id(1)
		get_tree().create_timer(LEAVE_FALLBACK_SEC).timeout.connect(_finish_leaving.bind(peer))
		return
	_show_menu(reason_key)


func _finish_leaving(peer: MultiplayerPeer) -> void:
	if _leaving_match and multiplayer.multiplayer_peer == peer:
		_show_menu("")


func _show_menu(reason_key: String) -> void:
	# A solo match may be left from the pause screen.
	get_tree().paused = false
	_close_peer()
	last_end_reason_key = reason_key
	get_tree().change_scene_to_file(MENU_SCENE_PATH)


## Offline single-player match: no port is opened and the 2-4 player rule for
## online matches is untouched.
func start_solo(player_name: String, last_site: ShiftSites.Site = ShiftSites.Site.MILL,
		drill_site: int = NO_PRACTICE, hard: bool = false) -> void:
	_close_peer()
	is_solo = true
	_set_session_sites(last_site, drill_site, hard)
	players[1] = _clean_name(player_name, 1)
	marks[1] = Profile.worn_mark()
	_set_window_title(players[1])
	_broadcast_begin_game()


func _set_session_sites(last_site: ShiftSites.Site, drill_site: int, hard: bool) -> void:
	final_site = last_site if ShiftSites.FINAL_SITES.has(last_site) else ShiftSites.Site.MILL
	practice_site = drill_site if ShiftSites.has_site(drill_site) else NO_PRACTICE
	hard_contract = hard and practice_site == NO_PRACTICE


func can_start_game() -> bool:
	return (multiplayer.is_server() and is_online() and not in_game
		and players.size() >= GameConfig.MIN_PLAYERS
		and players.size() <= GameConfig.MAX_PLAYERS)


func start_game() -> bool:
	if not can_start_game():
		return false
	var peer_ids := players.keys()
	peer_ids.sort()
	for index in peer_ids.size():
		_crew_slots[peer_ids[index]] = index
	_broadcast_begin_game()
	return true


func get_crew_slot(peer_id: int) -> int:
	return _crew_slots.get(peer_id, 0)


## Host only: reloads the level on every peer for a new round.
func restart_match() -> bool:
	if not multiplayer.is_server() or not _restarting_match or not has_shift_crew():
		return false
	_broadcast_begin_game()
	return true


func has_shift_crew() -> bool:
	return is_solo or (is_online() and players.size() >= GameConfig.MIN_PLAYERS)


## Locks orders before GreyboxLevel drains the outgoing scene's replication.
func lock_next_shift() -> bool:
	if not multiplayer.is_server():
		return false
	if not in_game or not has_shift_crew() or not contract.settled or _restarting_match:
		return false
	_restarting_match = true
	return true


func begin_contract_shift(first_shift_quota: int) -> void:
	if not multiplayer.is_server():
		return
	if not in_game or not has_shift_crew():
		return
	if _restarting_match and not contract.is_final_shift():
		contract.advance()
	else:
		contract.start(first_shift_quota, is_practice(), hard_contract)
	_restarting_match = false
	_broadcast_contract()


func settle_contract_shift(credited: int, work_order_reward: int) -> void:
	if not multiplayer.is_server():
		return
	if contract.settle(credited, work_order_reward):
		_broadcast_contract()
		if not is_practice() and contract.shift == contract.shift_count - 1:
			_roll_site_offer()


## True while the results of the shift before the final one show the site sheet.
func offers_site_choice() -> bool:
	return in_game and not is_practice() and contract.is_active() and contract.settled 		and contract.shift == contract.shift_count - 1 and _offer_shift == Vector2i(contract.id, contract.shift) 		and site_offer.size() == ShiftSites.FINAL_SITES.size()


func offered_seed(site: ShiftSites.Site) -> int:
	var index := ShiftSites.FINAL_SITES.find(site)
	return site_offer[index] if index >= 0 and index < site_offer.size() else 0


## Only the host picks; everyone else sees the choice on the same sheet.
func choose_final_site(site: ShiftSites.Site) -> void:
	_request_final_site.rpc_id(1, contract.id, contract.shift, site)


@rpc("any_peer", "call_local", "reliable")
func _request_final_site(contract_id: int, shift: int, site: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != 1:
		return
	if not contract.matches(contract_id, shift) or not offers_site_choice() or _restarting_match 			or not ShiftSites.FINAL_SITES.has(site as ShiftSites.Site):
		return
	final_site = site as ShiftSites.Site
	_broadcast_site_offer()


func _roll_site_offer() -> void:
	site_offer.clear()
	for _site in ShiftSites.FINAL_SITES:
		site_offer.append(int(randi()) + 1)
	_offer_shift = Vector2i(contract.id, contract.shift)
	_broadcast_site_offer()


func _broadcast_site_offer() -> void:
	for peer_id in _remote_players():
		_sync_site_offer.rpc_id(peer_id, contract.id, contract.shift, site_offer, final_site)
	site_offer_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_site_offer(contract_id: int, shift: int, seeds: PackedInt32Array, chosen: int) -> void:
	if not ShiftSites.FINAL_SITES.has(chosen as ShiftSites.Site) or seeds.size() != ShiftSites.FINAL_SITES.size():
		return
	site_offer = seeds
	_offer_shift = Vector2i(contract_id, shift)
	final_site = chosen as ShiftSites.Site
	site_offer_changed.emit()


func can_order_supply(supply: int) -> bool:
	return in_game and has_shift_crew() and not _restarting_match and contract.can_order(supply)


func order_supply(supply: int) -> void:
	_request_supply_order.rpc_id(1, contract.id, contract.shift, supply, contract.ordered_count(supply))


func use_supply(supply: int, target: NodePath) -> void:
	_request_supply_use.rpc_id(1, contract.id, contract.shift, layout_revision, supply, target)


func set_trolley_reset(panel: int, pressed: bool) -> void:
	_request_trolley_reset.rpc_id(1, contract.id, contract.shift, panel, pressed)


func request_dispatch(action: int) -> void:
	_request_dispatch.rpc_id(1, contract.id, contract.shift, layout_revision, action)


func request_survey(post: int) -> void:
	_request_survey.rpc_id(1, contract.id, contract.shift, layout_revision, post)


func request_pump_reserve() -> void:
	_request_pump_reserve.rpc_id(1, contract.id, contract.shift, layout_revision)


func request_mallet_swing() -> void:
	_request_mallet_swing.rpc_id(1, contract.id, contract.shift, layout_revision)


func publish_dispatch_state(zone: int, lit: bool, off_at: float, ready_at: float) -> void:
	if not multiplayer.is_server():
		return
	for peer_id: int in _remote_players():
		_receive_dispatch_state.rpc_id(peer_id, contract.id, contract.shift, layout_revision,
			zone, lit, off_at, ready_at)
	dispatch_state_received.emit(zone, lit, off_at, ready_at)


func publish_dispatch_ping(action: int, zone: int, sender: int, expires_at: float) -> void:
	if not multiplayer.is_server():
		return
	for peer_id: int in _remote_players():
		_receive_dispatch_ping.rpc_id(peer_id, contract.id, contract.shift, layout_revision,
			action, zone, sender, expires_at)
	dispatch_ping_received.emit(action, zone, sender, expires_at)


@rpc("any_peer", "call_local", "reliable")
func _request_dispatch(contract_id: int, shift: int, revision: int, action: int) -> void:
	if not multiplayer.is_server() or _loading_level or revision != layout_revision:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		dispatch_requested.emit(peer_id, action)


func publish_survey_report(post: int, sender: int, at_sec: float) -> void:
	if not multiplayer.is_server():
		return
	for peer_id: int in _remote_players():
		_receive_survey_report.rpc_id(peer_id, contract.id, contract.shift, layout_revision, post, sender, at_sec)
	survey_report_received.emit(post, sender, at_sec)


@rpc("any_peer", "call_local", "reliable")
func _request_survey(contract_id: int, shift: int, revision: int, post: int) -> void:
	if not multiplayer.is_server() or _loading_level or revision != layout_revision:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		survey_requested.emit(peer_id, post)


@rpc("authority", "call_remote", "reliable")
func _receive_survey_report(contract_id: int, shift: int, revision: int, post: int, sender: int,
		at_sec: float) -> void:
	if in_game and revision == layout_revision and contract.matches(contract_id, shift):
		survey_report_received.emit(post, sender, at_sec)


@rpc("any_peer", "call_local", "reliable")
func _request_pump_reserve(contract_id: int, shift: int, revision: int) -> void:
	if not multiplayer.is_server() or _loading_level or revision != layout_revision:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		pump_reserve_requested.emit(peer_id)


@rpc("any_peer", "call_local", "reliable")
func _request_mallet_swing(contract_id: int, shift: int, revision: int) -> void:
	if not multiplayer.is_server() or _loading_level or revision != layout_revision:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		mallet_swing_requested.emit(peer_id)


@rpc("authority", "call_remote", "reliable")
func _receive_dispatch_state(contract_id: int, shift: int, revision: int, zone: int,
		lit: bool, off_at: float, ready_at: float) -> void:
	if in_game and revision == layout_revision and contract.matches(contract_id, shift):
		dispatch_state_received.emit(zone, lit, off_at, ready_at)


@rpc("authority", "call_remote", "reliable")
func _receive_dispatch_ping(contract_id: int, shift: int, revision: int, action: int,
		zone: int, sender: int, expires_at: float) -> void:
	if in_game and revision == layout_revision and contract.matches(contract_id, shift):
		dispatch_ping_received.emit(action, zone, sender, expires_at)


# Requests land here even if their level was unloaded while they were in flight.
@rpc("any_peer", "call_local", "reliable")
func _request_supply_use(contract_id: int, shift: int, revision: int, supply: int, target: NodePath) -> void:
	if not multiplayer.is_server() or _loading_level or revision != layout_revision:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		supply_use_received.emit(peer_id, supply, target)


@rpc("any_peer", "call_local", "reliable")
func _request_trolley_reset(contract_id: int, shift: int, panel: int, pressed: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _shift_action_is_current(contract_id, shift, peer_id):
		trolley_reset_received.emit(peer_id, panel, pressed)


func _shift_action_is_current(contract_id: int, shift: int, peer_id: int) -> bool:
	return in_game and not _restarting_match and not contract.settled and players.has(peer_id) \
		and contract.matches(contract_id, shift)


func consume_supply(supply: int) -> bool:
	if not multiplayer.is_server():
		return false
	if not contract.consume(supply):
		return false
	_broadcast_contract()
	return true


@rpc("any_peer", "call_local", "reliable")
func _request_supply_order(contract_id: int, shift_number: int, supply: int, expected_quantity: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not players.has(sender) or not contract.matches(contract_id, shift_number) or not can_order_supply(supply):
		return
	if contract.place_order(supply, expected_quantity):
		_broadcast_contract()


@rpc("authority", "call_local", "reliable")
func _sync_contract(contract_id: int, shift_number: int, target: int, banked: int, credits: int,
		last_credited: int, settled: bool, ordered: Dictionary, available: Dictionary, work_order_reward: int,
		shift_count: int, hard: bool) -> void:
	contract.id = contract_id
	contract.hard = hard
	contract.shift = shift_number
	contract.shift_count = shift_count
	contract.target = target
	contract.banked = banked
	contract.credits = credits
	contract.last_credited = last_credited
	contract.last_work_order_reward = work_order_reward
	contract.settled = settled
	contract.ordered.assign(ordered)
	contract.available.assign(available)
	contract_changed.emit()


func _broadcast_contract() -> void:
	for peer_id in _remote_players():
		_sync_contract.rpc_id(peer_id, contract.id, contract.shift, contract.target, contract.banked,
			contract.credits, contract.last_credited, contract.settled, contract.ordered, contract.available,
			contract.last_work_order_reward, contract.shift_count, contract.hard)
	contract_changed.emit()


## Lives on the root so it survives the scene change; the level hides it
## once this machine's own player exists.
func show_loading_screen() -> void:
	if _loading_screen == null:
		_loading_screen = LoadingScreen.new(ShiftSites.TITLES[level_id])
		get_tree().root.add_child.call_deferred(_loading_screen)


func hide_loading_screen() -> void:
	if _loading_screen != null:
		_loading_screen.queue_free()
		_loading_screen = null


func is_loading_screen_shown() -> bool:
	return _loading_screen != null


## Called by the level once it is ready on this peer. The host spawns players
## only after every peer reported, so no spawn message is lost.
func report_level_loaded(site: ShiftSites.Site, rows: PackedStringArray) -> void:
	var code := ShiftSites.fingerprint(site, rows) if in_game else ""
	if multiplayer.is_server():
		_mark_loaded(1, layout_revision, code)
	else:
		_level_loaded.rpc_id(1, layout_revision, code)


@rpc("authority", "call_local", "reliable")
func _begin_game(revision: int, version: int, site: int, seed_value: int,
		modules: PackedInt32Array, code: String, practice: bool) -> void:
	var rows := ShiftSites.rows_for(site, modules)
	if version != ShiftSites.VERSION or rows.is_empty() or ShiftSites.fingerprint(site, rows) != code:
		return_to_menu("ERR_LAYOUT_MISMATCH")
		return
	level_id = site as ShiftSites.Site
	practice_site = site if practice else NO_PRACTICE
	layout_revision = revision
	layout_seed = seed_value
	layout_modules = modules
	layout_rows = rows
	layout_code = code
	get_tree().paused = false
	in_game = true
	_loading_level = true
	_loaded_peers.clear()
	if multiplayer.is_server():
		_level_timer.start(GameConfig.LEVEL_LOAD_TIMEOUT_SEC)
	show_loading_screen()
	# Loading the level blocks the window, so let the loading screen draw first.
	for _frame in LOADING_SCREEN_FRAMES:
		await get_tree().process_frame
	if in_game and _loading_level and layout_revision == revision:
		if get_tree().change_scene_to_file(ShiftSites.SCENES[site]) != OK:
			if multiplayer.is_server():
				_abort_level_load("ERR_LAYOUT_LOAD_FAILED")
			else:
				return_to_menu("ERR_LAYOUT_LOAD_FAILED")


@rpc("any_peer", "call_remote", "reliable")
func _level_loaded(revision: int, code: String) -> void:
	if not multiplayer.is_server():
		return
	_mark_loaded(multiplayer.get_remote_sender_id(), revision, code)


@rpc("authority", "call_remote", "reliable")
func _level_load_aborted(revision: int, reason: String) -> void:
	if in_game and layout_revision == revision:
		return_to_menu(reason)


func _on_level_load_timeout() -> void:
	if not multiplayer.is_server() or not _loading_level:
		return
	var pending := players.keys().filter(func(peer_id: int) -> bool: return not _loaded_peers.has(peer_id))
	print("LAYOUT TIMEOUT rev=%d site=%d seed=%d code=%s pending=%s" % [layout_revision, level_id, layout_seed, layout_code.left(12), pending])
	_abort_level_load("ERR_LAYOUT_LOAD_TIMEOUT")


func _abort_level_load(reason: String) -> void:
	if not multiplayer.is_server() or not _loading_level:
		return
	_loading_level = false
	_level_timer.stop()
	for peer_id in _remote_players():
		_level_load_aborted.rpc_id(peer_id, layout_revision, reason)
	# Let the registered clients receive the reason before closing the session.
	get_tree().create_timer(KICK_DELAY_SEC).timeout.connect(_finish_level_abort.bind(layout_revision, reason))


func _finish_level_abort(revision: int, reason: String) -> void:
	if in_game and layout_revision == revision:
		return_to_menu(reason)


@rpc("any_peer", "call_remote", "reliable")
func _request_register(player_name: String, version: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	# A different build would desync silently, so refuse it with a clear reason.
	var reason := "ERR_VERSION_MISMATCH" if version != GameConfig.GAME_VERSION else _admission_problem()
	if not reason.is_empty():
		_reject(peer_id, reason)
		return
	players[peer_id] = _clean_name(player_name, peer_id)
	_broadcast_roster()


## Sent right after registering, so an older build still gets the version message.
@rpc("any_peer", "call_remote", "reliable")
func _request_mark(mark: int) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not players.has(peer_id) or in_game:
		return
	marks[peer_id] = clampi(mark, 0, Profile.Mark.size() - 1)
	_broadcast_roster()


@rpc("authority", "call_local", "reliable")
func _sync_roster(roster: Dictionary, crew_marks: Dictionary, last_site: ShiftSites.Site, drill_site: int,
		hard: bool) -> void:
	var was_listed := players.has(multiplayer.get_unique_id())
	players.assign(roster)
	marks.assign(crew_marks)
	_set_session_sites(last_site, drill_site, hard)
	roster_changed.emit()
	if not was_listed and players.has(multiplayer.get_unique_id()):
		_set_window_title(players[multiplayer.get_unique_id()])
		connected_to_lobby.emit()


@rpc("authority", "call_remote", "reliable")
func _rejected(reason_key: String) -> void:
	# The host closes the connection: closing it from here races the host's
	# messages about other peers joining, which it would still send to us.
	_pending_rejection = reason_key
	get_tree().create_timer(REJECT_FALLBACK_SEC).timeout.connect(_finish_rejection)


func _finish_rejection() -> void:
	if _pending_rejection.is_empty():
		return
	var reason := _pending_rejection
	_fail_join(reason)


func _on_peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var reason := _admission_problem()
	if not reason.is_empty():
		_reject(peer_id, reason)
	# Otherwise wait for the peer to send its name.


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	if not players.erase(peer_id):
		return
	marks.erase(peer_id)
	_loaded_peers.erase(peer_id)
	_broadcast_roster()
	player_left.emit(peer_id)
	if _loading_level:
		_notify_if_loaded()


func _on_connected_to_server() -> void:
	_request_register.rpc_id(1, _local_name, game_version)
	_request_mark.rpc_id(1, Profile.worn_mark())


func _on_connection_failed() -> void:
	_fail_join("ERR_CONNECT_FAILED")


func _on_server_disconnected() -> void:
	if not _pending_rejection.is_empty():
		_finish_rejection()
		return
	_show_menu("" if _leaving_match else "MSG_HOST_LEFT")


@rpc("any_peer", "call_remote", "reliable")
func _request_leave() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id):
		# Let SceneMultiplayer consume packets already queued from this player.
		_kick.call_deferred(peer_id)


func _admission_problem() -> String:
	if in_game:
		return "ERR_GAME_IN_PROGRESS"
	if players.size() >= GameConfig.MAX_PLAYERS:
		return "ERR_ROOM_FULL"
	return ""


func _reject(peer_id: int, reason_key: String) -> void:
	_rejected.rpc_id(peer_id, reason_key)
	get_tree().create_timer(KICK_DELAY_SEC).timeout.connect(_kick.bind(peer_id))


func _kick(peer_id: int) -> void:
	if is_online() and multiplayer.is_server() and multiplayer.get_peers().has(peer_id):
		# Through SceneMultiplayer, so the peer leaves its relay list right away.
		(multiplayer as SceneMultiplayer).disconnect_peer(peer_id)
		_on_peer_disconnected(peer_id)


func _fail_join(reason_key: String) -> void:
	_close_peer()
	last_end_reason_key = reason_key
	join_failed.emit(reason_key)


## Only registered players get lobby messages: a refused peer is still
## connected until it is kicked, and must never load the level.
func _broadcast_roster() -> void:
	var roster: Dictionary = players.duplicate()
	var crew_marks: Dictionary = marks.duplicate()
	for peer_id: int in _remote_players():
		_sync_roster.rpc_id(peer_id, roster, crew_marks, final_site, practice_site, hard_contract)
	_sync_roster(roster, crew_marks, final_site, practice_site, hard_contract)


func _broadcast_begin_game(seed_value: int = 0) -> void:
	if not multiplayer.is_server():
		return
	var revision := layout_revision + 1
	var replay := is_practice() and _restarting_match
	if seed_value == 0:
		seed_value = layout_seed if replay else int(randi()) + 1
	var next_shift := contract.shift + 1 if _restarting_match and not contract.is_final_shift() else 1
	var site := ShiftSites.for_shift(next_shift, final_site)
	if is_practice():
		site = practice_site as ShiftSites.Site
	elif next_shift == contract.shift_count and offers_site_choice() and offered_seed(site) != 0:
		seed_value = offered_seed(site)
	var modules := ShiftSites.variant_modules(site, ShiftSites.variant_for(site, seed_value))
	if site == ShiftSites.Site.OFFICE:
		modules = layout_modules if replay else OfficeLayout.choose(seed_value, layout_modules)
	var code := ShiftSites.fingerprint(site, ShiftSites.rows_for(site, modules))
	print("LAYOUT rev=%d site=%d seed=%d modules=%s code=%s" % [revision, site, seed_value, str(modules), code.left(12)])
	for peer_id: int in _remote_players():
		_begin_game.rpc_id(peer_id, revision, ShiftSites.VERSION, site, seed_value, modules, code, is_practice())
	_begin_game(revision, ShiftSites.VERSION, site, seed_value, modules, code, is_practice())


func _remote_players() -> Array[int]:
	var remote: Array[int] = []
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return remote
	for peer_id: int in multiplayer.get_peers():
		if not players.has(peer_id):
			continue
		# ENet can close a peer before SceneMultiplayer emits its disconnect signal.
		var connection := enet.get_peer(peer_id)
		if connection != null and connection.get_state() == ENetPacketPeer.STATE_CONNECTED:
			remote.append(peer_id)
	return remote


func _mark_loaded(peer_id: int, revision: int, code: String) -> void:
	if not players.has(peer_id) or _loaded_peers.has(peer_id):
		return
	if in_game:
		if not _loading_level or revision != layout_revision:
			return
		if code != layout_code:
			_abort_level_load("ERR_LAYOUT_MISMATCH")
			return
	_loaded_peers.append(peer_id)
	_notify_if_loaded()


func _notify_if_loaded() -> void:
	if not _all_loaded():
		return
	_loading_level = false
	_level_timer.stop()
	all_players_loaded.emit()


func _all_loaded() -> bool:
	for peer_id: int in players.keys():
		if not _loaded_peers.has(peer_id):
			return false
	return true


func _clean_name(player_name: String, peer_id: int) -> String:
	var cleaned := player_name.strip_edges().left(MAX_NAME_LENGTH)
	if cleaned.is_empty():
		cleaned = tr("UI_DEFAULT_PLAYER_NAME").format({"number": peer_id % 1000})
	return cleaned


func _close_peer() -> void:
	_level_timer.stop()
	_loading_level = false
	if is_online():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	marks.clear()
	hard_contract = false
	_loaded_peers.clear()
	_crew_slots.clear()
	_pending_rejection = ""
	_leaving_match = false
	hide_loading_screen()
	in_game = false
	is_solo = false
	contract = ShiftContract.new()
	_restarting_match = false
	level_id = ShiftSites.Site.OFFICE
	final_site = ShiftSites.Site.MILL
	practice_site = NO_PRACTICE
	layout_seed = 0
	layout_modules = PackedInt32Array()
	layout_rows = PackedStringArray()
	layout_code = ""
	site_offer = PackedInt32Array()
	_offer_shift = Vector2i(-1, -1)


func _set_window_title(player_name: String) -> void:
	# Makes several local test instances easy to tell apart.
	get_window().title = "%s - %s" % [tr("UI_GAME_TITLE"), player_name]
