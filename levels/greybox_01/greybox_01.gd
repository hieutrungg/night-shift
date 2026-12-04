extends GreyboxLevel
## Greybox 01: one-floor office block, 12 rooms around a central corridor,
## a fenced parking lot below it (truck, parked cars, street lamps, gate);
## mannequins start in the showroom (top right), the staff lockers and the
## meeting room; bigger groups wake more of them. Bulky loot (B) waits in the
## archive, top-left, which is as far from the entrance as the showroom.
## Legend: see greybox_level.gd. Outdoor dressing: greybox_01_decor.gd.

const ITEM_POOL: Array[ItemData] = [
	preload("res://features/items/data/radio.tres"),
	preload("res://features/items/data/lamp.tres"),
	preload("res://features/items/data/laptop.tres"),
	preload("res://features/items/data/toaster.tres"),
	preload("res://features/items/data/blender.tres"),
	preload("res://features/items/data/speaker.tres"),
	preload("res://features/items/data/books.tres"),
]

const BULKY_POOL: Array[ItemData] = [
	preload("res://features/items/data/crt_tv.tres"),
	preload("res://features/items/data/mini_fridge.tres"),
]


func _get_layout() -> PackedStringArray:
	return OfficeLayout.BASE_ROWS if Net.layout_rows.is_empty() else Net.layout_rows


func _get_item_pool() -> Array[ItemData]:
	return ITEM_POOL


func _get_decor() -> Array[Array]:
	var entries := Greybox01Decor.entries()
	var reserved: Array[Rect2] = []
	for cell in get_reserved_cells():
		if OfficeLayout.needs_clearance(_rows, cell):
			reserved.append(Rect2(Vector2(cell), Vector2.ONE))
	if reserved.is_empty():
		return entries
	var available: Array[Array] = []
	for entry in entries:
		var id: String = entry[0]
		var x: float = entry[1]
		var z: float = entry[2]
		var turn: float = entry[3]
		var footprint := _footprint(id, Vector2(x, z), turn)
		if not reserved.any(func(zone: Rect2) -> bool: return zone.intersects(footprint)):
			available.append(entry)
	return available


func _get_bulky_pool() -> Array[ItemData]:
	return BULKY_POOL


func _get_sign_key() -> String:
	return "WORLD_COMPANY_SIGN"
