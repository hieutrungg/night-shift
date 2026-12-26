class_name SubstationLevel
extends GreyboxLevel
## Abandoned substation. The lit transformer hall is the short way north, but
## the lamp moth circles its lamps; the dark cable gallery on the west side is
## longer and needs a flashlight, which is exactly what the moth hunts.

## Three oil transformers stand in the middle of the hall (x, z, width, depth).
const TRANSFORMERS: Array[Rect2] = [Rect2(8.0, 8.5, 3.0, 3.0), Rect2(16.0, 8.5, 3.0, 3.0), Rect2(24.0, 8.5, 3.0, 3.0)]
const TANK_HEIGHT: float = 1.95
const HALL: Rect2 = Rect2(5.0, 6.0, 27.0, 8.0)
const GALLERY: Rect2 = Rect2(1.0, 1.0, 3.0, 19.0)
## The work order counts capacitor banks carried north to south down the gallery.
const WORK_ORDER_PASSAGE: Rect2 = Rect2(1.0, 5.0, 3.0, 11.0)
## Floor points under the hall lamps, in the order the moth circles them.
const PERCHES: Array[Vector3] = [
	Vector3(6.5, 0.03, 6.5), Vector3(19.5, 0.03, 6.5), Vector3(29.5, 0.03, 6.5),
	Vector3(29.5, 0.03, 13.5), Vector3(19.5, 0.03, 13.5), Vector3(6.5, 0.03, 13.5),
]
## It sleeps clinging to the hall ceiling, between the first two transformers.
const DEN: Vector3 = Vector3(13.5, 0.03, 7.5)
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/ceramic_fuse.tres"),
	preload("res://features/items/data/panel_meter.tres"),
	preload("res://features/items/data/insulator_string.tres"),
]
const BANKS: Array[ItemData] = [preload("res://features/items/data/capacitor_bank.tres")]
const PLAQUE_PIXEL: float = 0.00127

var moth: LampMoth


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.SUBSTATION


func _get_layout() -> PackedStringArray:
	return _get_variant_rows()


func _get_sign_key() -> String:
	return "WORLD_SUBSTATION"


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return BANKS


func _get_decor() -> Array[Array]:
	return [
		["pallet_rack", 12.5, 1.45, 0.0], ["pallet_rack", 20.0, 4.55, 0.0],
		["factory_scanner", 9.0, 18.6, 0.0], ["factory_box", 21.6, 16.2, 0.0],
		["factory_pipe", 26.5, 19.3, 0.0],
		["streetLamp", 19.5, 23.2, 0.0], ["streetLamp", 28.7, 25.0, 0.0],
		["palletStack", 5.2, 24.2, 0.0], ["dumpster", 29.3, 22.7, 0.0],
	]


func _build() -> void:
	super._build()
	var tank := IndustrialGraphics.surface("chipped_paint", 1.6, Color("#7f9484"))
	var fin := IndustrialGraphics.surface("chipped_paint", 1.0, Color("#647568"))
	var porcelain := IndustrialGraphics.material(Color("#7d4a2d"))
	porcelain.roughness = 0.2
	for rect in TRANSFORMERS:
		_build_transformer(rect, tank, fin, porcelain)
	_build_cable_trays()


## The tank is collision inside the navigation region, so the moth and the
## crew path around it; fins and bushings are only visual.
func _build_transformer(rect: Rect2, tank: StandardMaterial3D, fin: StandardMaterial3D,
		porcelain: StandardMaterial3D) -> void:
	var center := rect.get_center()
	var plinth := IndustrialGraphics.surface("concrete_floor", 2.0)
	var details := Node3D.new()
	_geometry.add_child(details)
	IndustrialGraphics.box(details, Vector3(center.x, 0.06, center.y), Vector3(rect.size.x + 0.3, 0.12, rect.size.y + 0.3), plinth)
	_add_block(Vector3(center.x, TANK_HEIGHT * 0.5, center.y), Vector3(rect.size.x - 0.7, TANK_HEIGHT, rect.size.y - 0.5), tank)
	for side: float in [-1.0, 1.0]:
		for index in 7:
			var z := rect.position.y + 0.55 + index * 0.32
			IndustrialGraphics.box(details, Vector3(center.x + side * (rect.size.x * 0.5 - 0.22), 0.95, z),
				Vector3(0.4, 1.45, 0.05), fin)
	for index in 3:
		var at := Vector3(center.x - 0.7 + index * 0.7, TANK_HEIGHT, center.y)
		for disc in 4:
			var y := at.y + 0.05 + disc * 0.12
			IndustrialGraphics.rod(details, at + Vector3.UP * (y - at.y), at + Vector3.UP * (y - at.y + 0.05),
				0.12, 0.07, porcelain, 14)
		IndustrialGraphics.rod(details, at, at + Vector3.UP * 0.62, 0.035, 0.035, fin, 8)
	# Oil conservator on its brackets, lid rim and base rim.
	var drum := Vector3(center.x, TANK_HEIGHT + 0.42, center.y - rect.size.y * 0.5 + 0.45)
	IndustrialGraphics.rod(details, drum - Vector3.RIGHT * 0.85, drum + Vector3.RIGHT * 0.85, 0.2, 0.2, tank, 18)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.rod(details, drum + Vector3.RIGHT * side * 0.85, drum + Vector3.RIGHT * side * 0.88, 0.22, 0.22, fin, 18)
		IndustrialGraphics.box(details, Vector3(drum.x + side * 0.6, TANK_HEIGHT + 0.12, drum.z), Vector3(0.07, 0.24, 0.24), fin)
	for height: float in [0.2, TANK_HEIGHT - 0.02]:
		IndustrialGraphics.box(details, Vector3(center.x, height, center.y),
			Vector3(rect.size.x - 0.6, 0.07, rect.size.y - 0.4), fin)
	var warning := IndustrialGraphics.material(Color("#d8b13c"), 0.15)
	for side: float in [-1.0, 1.0]:
		var face := Vector3(center.x, 1.35, center.y + side * (rect.size.y * 0.5 - 0.24))
		IndustrialGraphics.box(details, face, Vector3(0.62, 0.42, 0.02), warning)
		IndustrialGraphics.plaque(_geometry, face + Vector3(0, 0, side * 0.02), "WORLD_SUBSTATION_DANGER", 0.6,
			0.0009, 0.0 if side > 0.0 else PI)
	IndustrialGraphics.merge(details)


## Cable trays along the gallery's west wall show it is a service route.
func _build_cable_trays() -> void:
	var tray := IndustrialGraphics.surface("chipped_paint", 1.0, Color("#6d736e"))
	var cable := IndustrialGraphics.material(Color("#161816"))
	var x := GALLERY.position.x + 0.18
	var length := GALLERY.size.y - 0.2
	var mid := GALLERY.get_center().y
	for height: float in [2.05, 2.5]:
		IndustrialGraphics.box(_geometry, Vector3(x, height, mid), Vector3(0.3, 0.04, length), tray)
		for index in 3:
			IndustrialGraphics.rod(_geometry, Vector3(x - 0.08 + index * 0.08, height + 0.045, GALLERY.position.y + 0.1),
				Vector3(x - 0.08 + index * 0.08, height + 0.045, GALLERY.end.y - 0.1), 0.025, 0.025, cable, 6)


func _get_survey_blocked() -> Array[Rect2]:
	var blocked := super._get_survey_blocked()
	for rect in TRANSFORMERS:
		blocked.append(rect.grow(0.6))
	return blocked


func _setup_site() -> void:
	_build_signs()
	moth = LampMoth.new()
	moth.name = "LampMoth"
	moth.level = self
	moth.round_manager = get_round()
	moth.supplies = _supplies
	moth.den = DEN
	moth.perches.assign(PERCHES)
	moth.position = DEN
	add_child(moth)
	get_light_flicker().restless.append(moth)
	if multiplayer.is_server():
		get_work_order().bind_passage(WORK_ORDER_PASSAGE)


func _build_signs() -> void:
	var signs := Node3D.new()
	signs.name = "Signs"
	add_child(signs)
	IndustrialGraphics.plaque(signs, Vector3(12.0, 2.45, 15.06), "WORLD_SUBSTATION_HALL", 1.9, PLAQUE_PIXEL)
	IndustrialGraphics.plaque(signs, Vector3(12.0, 2.45, 13.94), "WORLD_SUBSTATION_HALL", 1.9, PLAQUE_PIXEL, PI)
	IndustrialGraphics.plaque(signs, Vector3(2.5, 2.35, 16.4), "WORLD_SUBSTATION_GALLERY", 1.6, PLAQUE_PIXEL)
	IndustrialGraphics.plaque(signs, Vector3(2.5, 2.35, 4.6), "WORLD_SUBSTATION_GALLERY", 1.6, PLAQUE_PIXEL, PI)
