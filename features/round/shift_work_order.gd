class_name ShiftWorkOrder
extends Node
## Host-side evidence for the optional job. Marks belong to individual items.

class Crossing:
	var item: Item
	var holder_revision: int
	var passage: int
	var previous: Vector3
	var started_at_entry: bool

const BRIEF_KEYS: PackedStringArray = [
	"HUD_WORK_ORDER_OFFICE", "HUD_WORK_ORDER_WAREHOUSE", "HUD_WORK_ORDER_MILL", "HUD_WORK_ORDER_PUMP",
	"HUD_WORK_ORDER_SCRAP", "HUD_WORK_ORDER_SUBSTATION", "HUD_WORK_ORDER_COLD_STORAGE",
]
const MAX_SAMPLE_STEP: float = 1.5
const APPROACH_DEPTH: float = 1.25
const MAX_FLOOR_HEIGHT: float = 0.85

var round_manager: RoundManager
var site: ShiftSites.Site

var _trolley: InventoryTrolley
var _stalker: SeamStalker
var _deck_height: float
var _passages: Array[Rect2] = []
var _samples: Dictionary[int, Crossing] = {}


func _ready() -> void:
	process_physics_priority = 1
	set_physics_process(multiplayer.is_server() and site != ShiftSites.Site.WAREHOUSE)
	if multiplayer.is_server():
		Net.player_left.connect(_forget_peer)


func _physics_process(_delta: float) -> void:
	if not _is_open():
		_samples.clear()
		return
	for node in get_tree().get_nodes_in_group(Player.GROUP):
		var player := node as Player
		if player != null:
			_sample(player)


static func accepts(site_id: ShiftSites.Site, data: ItemData) -> bool:
	match site_id:
		ShiftSites.Site.OFFICE: return data.bulky
		ShiftSites.Site.WAREHOUSE: return data.name_key == "ITEM_FREIGHT_CRATE"
		ShiftSites.Site.MILL: return data.name_key == "ITEM_FABRIC_CARTON"
		ShiftSites.Site.PUMP: return data.name_key == "ITEM_PUMP_VALVE"
		ShiftSites.Site.SCRAP: return data.name_key == "ITEM_COMPACTOR_BALE"
		ShiftSites.Site.SUBSTATION: return data.name_key == "ITEM_CAPACITOR_BANK"
		ShiftSites.Site.COLD_STORAGE: return data.name_key == "ITEM_COMPRESSOR_UNIT"
	return false


func bind_trolley(trolley: InventoryTrolley) -> void:
	_trolley = trolley
	_passages.assign([trolley.work_order_passage()])
	trolley.bypass_started.connect(_reset_crossings)


func bind_stalker(stalker: SeamStalker) -> void:
	_stalker = stalker
	for index in stalker.doors.size():
		_passages.append(stalker.transfer_passage(index))
		stalker.doors[index].toggled.connect(_on_transfer_toggled.bind(index))


func bind_dry_path(bounds: Rect2, deck_height: float) -> void:
	_passages.assign([bounds])
	_deck_height = deck_height


## A passage that counts whenever it is crossed in the right direction.
func bind_passage(bounds: Rect2) -> void:
	_passages.assign([bounds])


func mark_recovered_cargo(item: Item) -> void:
	if _is_open() and item.work_order_target:
		item.work_order_verified = true


func record_deposit(item: Item) -> void:
	if _is_open() and item.work_order_target and item.work_order_verified:
		round_manager.fulfill_work_order()


func _is_open() -> bool:
	return (multiplayer.is_server() and Net.contract.is_active() and not Net.contract.settled
		and round_manager.is_playing() and not round_manager.work_order_completed)


func _sample(player: Player) -> void:
	var peer_id := player.get_peer_id()
	var item := player.held_item
	var at := player.global_position
	if (player.is_dead or player.seat_index >= 0 or not Net.players.has(peer_id)
			or not is_instance_valid(item) or item.is_queued_for_deletion() or item.holder_id != peer_id
			or not item.work_order_target or item.work_order_verified or absf(at.y) > MAX_FLOOR_HEIGHT):
		_samples.erase(peer_id)
		return
	var passage := _active_passage_at(at)
	if passage < 0:
		_samples.erase(peer_id)
		return
	var crossing: Crossing = _samples.get(peer_id)
	var bounds := _passages[passage]
	if (crossing == null or crossing.item != item or crossing.holder_revision != item.holder_revision
			or crossing.passage != passage or crossing.previous.distance_to(at) > MAX_SAMPLE_STEP):
		crossing = Crossing.new()
		crossing.item = item
		crossing.holder_revision = item.holder_revision
		crossing.passage = passage
		_samples[peer_id] = crossing
	if at.z <= bounds.position.y:
		crossing.started_at_entry = true
	crossing.previous = at
	if crossing.started_at_entry and at.z >= bounds.end.y:
		item.work_order_verified = true
		_samples.erase(peer_id)


func _active_passage_at(at: Vector3) -> int:
	for index in _passages.size():
		var bounds := _passages[index]
		if (at.x < bounds.position.x or at.x > bounds.end.x
				or at.z < bounds.position.y - APPROACH_DEPTH or at.z > bounds.end.y + APPROACH_DEPTH):
			continue
		if _trolley != null and _trolley.phase == InventoryTrolley.Phase.BYPASSED:
			return index
		if _stalker != null and _stalker.is_clear_transfer(index):
			return index
		if site == ShiftSites.Site.PUMP and at.y >= _deck_height - 0.12:
			return index
		if site in [ShiftSites.Site.SCRAP, ShiftSites.Site.SUBSTATION, ShiftSites.Site.COLD_STORAGE]:
			return index
	return -1


func _forget_peer(peer_id: int) -> void:
	_samples.erase(peer_id)


func _reset_crossings() -> void:
	_samples.clear()


func _on_transfer_toggled(_open: bool, index: int) -> void:
	for peer_id: int in _samples.keys():
		if _samples[peer_id].passage == index:
			_samples.erase(peer_id)
