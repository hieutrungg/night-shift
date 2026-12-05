class_name ShiftContract
extends RefCounted
## The host edits the ledger. Clients display copies from Net.

enum Supply { NONE, WEDGE, WORK_LIGHT, MALLET, LONG_FLASHLIGHT, REFLECTOR }

const CATALOG: Dictionary[int, Dictionary] = {
	Supply.WEDGE: {"name": "ITEM_DOOR_WEDGE", "price": GameConfig.WEDGE_PRICE, "limit": 1},
	Supply.WORK_LIGHT: {"name": "ITEM_WORK_LIGHT", "price": GameConfig.WORK_LIGHT_PRICE, "limit": 1},
	Supply.MALLET: {"name": "ITEM_RESONANCE_MALLET", "price": GameConfig.MALLET_PRICE, "limit": 1},
	Supply.LONG_FLASHLIGHT: {"name": "ITEM_LONG_FLASHLIGHT", "price": GameConfig.LONG_FLASHLIGHT_PRICE, "limit": 1},
	Supply.REFLECTOR: {"name": "ITEM_REFLECTOR", "price": GameConfig.REFLECTOR_PRICE, "limit": 2},
}

var id: int = 0
var shift: int = 0
var shift_count: int = GameConfig.CONTRACT_SHIFTS
## A harder contract asks for more and starts with less money; unlocked in the logbook.
var hard: bool = false
var target: int = 0
var banked: int = 0
var credits: int = 0
var last_credited: int = 0
var last_work_order_reward: int = 0
var settled: bool = false
var ordered: Dictionary[int, int] = {}
var available: Dictionary[int, int] = {}


func is_active() -> bool:
	return shift > 0


func is_final_shift() -> bool:
	return shift == shift_count


func start(first_shift_quota: int, practice: bool = false, harder: bool = false) -> void:
	id += 1
	shift = 1
	hard = harder and not practice
	shift_count = 1 if practice else GameConfig.CONTRACT_SHIFTS
	target = first_shift_quota if practice else GameConfig.CONTRACT_QUOTA_MULTIPLIER * first_shift_quota
	if hard:
		var step := float(GameConfig.QUOTA_STEP)
		target = int(ceilf(target * GameConfig.HARD_CONTRACT_QUOTA_SCALE / step) * step)
	banked = 0
	credits = 0 if practice else GameConfig.CONTRACT_STARTING_CREDITS
	if hard:
		credits = GameConfig.HARD_CONTRACT_STARTING_CREDITS
	var stock: Dictionary[int, int] = {}
	if practice:
		for supply: int in CATALOG:
			stock[supply] = 1
	_begin_shift(stock)


func advance() -> void:
	shift += 1
	_begin_shift(ordered)


func settle(credited: int, work_order_reward: int = 0) -> bool:
	if not is_active() or settled:
		return false
	settled = true
	last_credited = credited
	last_work_order_reward = work_order_reward
	banked += credited
	credits += credited + work_order_reward
	available.clear()
	return true


func can_order(supply: int) -> bool:
	if not settled or is_final_shift() or not CATALOG.has(supply):
		return false
	var entry := CATALOG[supply]
	var price: int = entry["price"]
	var limit: int = entry["limit"]
	return credits >= price and ordered_count(supply) < limit


func place_order(supply: int, expected_quantity: int) -> bool:
	if not can_order(supply) or ordered_count(supply) != expected_quantity:
		return false
	var price: int = CATALOG[supply]["price"]
	credits -= price
	ordered[supply] = expected_quantity + 1
	return true


func ordered_count(supply: int) -> int:
	return ordered.get(supply, 0)


func available_count(supply: int) -> int:
	return available.get(supply, 0)


func has_ordered(supply: int) -> bool:
	return ordered_count(supply) > 0


func has_supply(supply: int) -> bool:
	return not settled and available_count(supply) > 0


func consume(supply: int) -> bool:
	if not has_supply(supply):
		return false
	available[supply] -= 1
	return true


## True once the final shift is settled with the target met.
func is_completed() -> bool:
	return is_active() and is_final_shift() and settled and banked >= target


func matches(contract_id: int, shift_number: int) -> bool:
	return is_active() and id == contract_id and shift == shift_number


func _begin_shift(supplies: Dictionary[int, int]) -> void:
	settled = false
	last_credited = 0
	last_work_order_reward = 0
	ordered = {}
	available = supplies
