class_name SewingMillLevel
extends GreyboxLevel

const GATES: Array[Vector2i] = [Vector2i(11, 10), Vector2i(20, 10)]
## Variant 1 moves the transfer pair next to the side rooms.
const SIDE_GATES: Array[Vector2i] = [Vector2i(9, 10), Vector2i(23, 10)]
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/sewing_guide.tres"),
	preload("res://features/items/data/sewing_drive.tres"),
	preload("res://features/items/data/bobbin_case.tres"),
]
const BULKY: Array[ItemData] = [preload("res://features/items/data/fabric_carton.tres")]

var seam_stalker: SeamStalker


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.MILL


func _get_layout() -> PackedStringArray:
	return _get_variant_rows()


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return BULKY


func _get_sign_key() -> String:
	return "WORLD_MILL"


func _create_materials() -> void:
	super._create_materials()
	_wall_material.albedo_color = Color(0.73, 0.62, 0.59)
	_floor_material.albedo_color = Color(0.70, 0.60, 0.58)


func _get_decor() -> Array[Array]:
	return [
		["fabric_rack", 2.20, 2.30, 90.0], ["fabric_rack", 6.50, 1.55, 0.0],
		["fabric_rack", 9.60, 3.35, 90.0], ["fabric_rack", 21.70, 4.10, 0.0],
		["fabric_rack", 25.50, 1.80, 90.0], ["fabric_rack", 29.70, 3.70, 90.0],
		["factory_cutting", 13.00, 3.60, 0.0], ["factory_cutting", 19.60, 1.80, 90.0],
		["sewing_station", 3.00, 7.00, 0.0], ["sewing_station", 6.75, 7.80, 0.0],
		["sewing_station", 13.30, 7.50, 0.0], ["sewing_station", 18.20, 7.50, 0.0],
		["sewing_station", 26.00, 8.90, 0.0], ["sewing_station", 5.75, 13.30, 0.0],
		["sewing_station", 10.10, 16.00, 90.0], ["sewing_station", 22.30, 16.10, 90.0],
		["factory_machine", 14.10, 14.80, 0.0], ["factory_machine", 18.90, 14.80, 0.0],
		["fabric_rack", 7.10, 18.80, 90.0], ["fabric_rack", 25.30, 18.80, 90.0],
		["factory_box", 28.60, 14.00, 0.0], ["streetLamp", 19.50, 23.20, 0.0],
		["streetLamp", 28.30, 26.00, 0.0], ["palletStack", 6.00, 23.50, 0.0],
	]


func _setup_site() -> void:
	seam_stalker = SeamStalker.new()
	seam_stalker.name = "SeamStalker"
	seam_stalker.level = self
	seam_stalker.round_manager = get_round()
	var gates := SIDE_GATES if get_variant() == 1 else GATES
	for index in gates.size():
		var cell := gates[index]
		var doorway := _cell_center(cell.x, cell.y)
		var key := "WORLD_TRANSFER_A" if index == 0 else "WORLD_TRANSFER_B"
		_mark_transfer(doorway, key)
		seam_stalker.doors.append(get_node(NodePath("Door_%d_%d" % [cell.x, cell.y])) as Door)
		seam_stalker.anchors.append(doorway + Vector3(0.0, 0.03, 0.87))
	seam_stalker.position = seam_stalker.anchors[posmod(Net.layout_seed, gates.size())]
	seam_stalker.rotation.y = PI
	add_child(seam_stalker)
	if multiplayer.is_server():
		get_work_order().bind_stalker(seam_stalker)
	IndustrialGraphics.plaque(self, Vector3(4.9, 2.28, 11.38), "WORLD_LONG_ROUTE", 1.06, 0.00142)
	IndustrialGraphics.plaque(self, Vector3(27.9, 2.28, 11.38), "WORLD_LONG_ROUTE", 1.06, 0.00142)
	IndustrialGraphics.plaque(self, Vector3(16.5, 2.1, 13.9), "WORLD_SEAM_CLUE", 1.70, 0.00135)


func _mark_transfer(doorway: Vector3, key: String) -> void:
	var paint := IndustrialGraphics.material(Color("#a17f53"), 0.08)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.plaque(self, doorway + Vector3(0.0, 2.51, side * 0.55), key,
			1.10, 0.00134, 0.0 if side > 0.0 else PI)
		for edge: float in [-1.0, 1.0]:
			IndustrialGraphics.box(self, doorway + Vector3(edge * 0.376, 0.014, side * 0.79),
				Vector3(0.052, 0.007, 0.36), paint)
			IndustrialGraphics.box(self, doorway + Vector3(edge * 0.305, 0.014, side * 0.94),
				Vector3(0.18, 0.007, 0.052), paint)
