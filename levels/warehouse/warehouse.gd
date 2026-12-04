class_name WarehouseLevel
extends GreyboxLevel

const LANE: Rect2 = Rect2(12.0, 8.0, 8.0, 9.0)
const DEN: Vector3 = Vector3(21.5, 0.03, 11.5)
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/barcode_reader.tres"),
	preload("res://features/items/data/bench_scale.tres"),
	preload("res://features/items/data/spare_parts.tres"),
]
const BULKY: Array[ItemData] = [preload("res://features/items/data/freight_crate.tres")]

var cargo_jaw: CargoJaw


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.WAREHOUSE


func _get_layout() -> PackedStringArray:
	return ShiftSites.rows_for(get_site())


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return BULKY


func _get_sign_key() -> String:
	return "WORLD_WAREHOUSE"


func _create_materials() -> void:
	super._create_materials()
	_wall_material.albedo_color = Color(0.62, 0.70, 0.73)
	_ceiling_material.albedo_color = Color(0.47, 0.51, 0.54)
	_floor_material = _make_textured_material(GROUND_TEXTURE, 3.5, Color(0.74, 0.81, 0.85))


func _get_decor() -> Array[Array]:
	return [
		["pallet_rack", 2.70, 2.00, 0.0], ["pallet_rack", 6.50, 3.00, 90.0],
		["pallet_rack", 7.30, 8.00, 0.0], ["pallet_rack", 3.00, 17.30, 0.0],
		["pallet_rack", 26.40, 2.60, 0.0], ["pallet_rack", 29.30, 4.00, 0.0],
		["pallet_rack", 26.20, 8.30, 0.0], ["pallet_rack", 29.50, 13.20, 90.0],
		["pallet_rack", 29.20, 18.50, 0.0], ["pallet_rack", 11.20, 2.00, 90.0],
		["factory_box", 19.30, 2.20, 0.0], ["factory_box", 20.80, 3.80, 0.0],
		["factory_conveyor", 10.80, 11.70, 0.0], ["factory_conveyor", 10.80, 9.70, 0.0],
		["factory_scanner", 21.70, 16.50, 0.0], ["factory_scanner", 7.10, 14.40, 0.0],
		["streetLamp", 19.50, 23.20, 0.0], ["streetLamp", 28.70, 25.00, 0.0],
		["palletStack", 5.20, 24.20, 0.0], ["dumpster", 29.30, 22.70, 0.0],
	]


func _setup_site() -> void:
	_draw_lane()
	cargo_jaw = CargoJaw.new()
	cargo_jaw.name = "CargoJaw"
	cargo_jaw.level = self
	cargo_jaw.round_manager = get_round()
	cargo_jaw.lane = LANE
	cargo_jaw.den = DEN
	cargo_jaw.position = DEN
	cargo_jaw.rotation.y = PI * 0.5
	add_child(cargo_jaw)
	if multiplayer.is_server():
		cargo_jaw.cargo_delivered.connect(get_work_order().mark_recovered_cargo)


func _draw_lane() -> void:
	var markings := Node3D.new()
	markings.name = "InspectionLane"
	add_child(markings)
	var amber := IndustrialGraphics.material(Color("#bb792e"), 0.22)
	for x: float in [LANE.position.x, LANE.end.x]:
		IndustrialGraphics.box(markings, Vector3(x, 0.02, LANE.get_center().y),
			Vector3(0.07, 0.009, LANE.size.y), amber)
	for z: float in [LANE.position.y, LANE.end.y]:
		for segment in 12:
			var x := LANE.position.x + (segment + 0.5) * LANE.size.x / 12.0
			IndustrialGraphics.box(markings, Vector3(x, 0.021, z), Vector3(0.39, 0.009, 0.14), amber)
	_draw_holding_bay(markings)
	IndustrialGraphics.plaque(markings, Vector3(16.5, 2.29, 17.8), "WORLD_JAW_LANE", 1.74, 0.00127)
	IndustrialGraphics.plaque(markings, Vector3(21.4, 2.13, 11.1), "WORLD_CARGO_HOLD", 1.06, 0.00142)
	IndustrialGraphics.plaque(markings, Vector3(7.5, 2.15, 16.9), "WORLD_LONG_ROUTE", 1.06, 0.00142)
	IndustrialGraphics.plaque(markings, Vector3(25.6, 2.13, 17.1), "WORLD_LONG_ROUTE", 1.06, 0.00142)


func _draw_holding_bay(markings: Node3D) -> void:
	var at := DEN + Vector3(0.35, -0.01, 0.0)
	var footprint := Vector2(1.65, 2.75)
	var stain := IndustrialGraphics.textured_material(Color("#4f3531"), IndustrialGraphics.Finish.METAL)
	var border := IndustrialGraphics.material(Color("#c28d64"), 0.15)
	IndustrialGraphics.box(markings, at, Vector3(footprint.x, 0.008, footprint.y), stain)
	for side: float in [-1.0, 1.0]:
		var edge_x := side * (footprint.x * 0.5 - 0.07)
		IndustrialGraphics.box(markings, at + Vector3(edge_x, 0.008, 0),
			Vector3(0.064, 0.006, footprint.y - 0.15), border)
		for index in 6:
			var x := (float(index) - 2.5) * 0.235
			var mark := IndustrialGraphics.box(markings, at + Vector3(x, 0.008, side * (footprint.y * 0.5 - 0.19)),
				Vector3(0.065, 0.006, 0.25), border)
			mark.rotation.y = 0.64
