class_name ScrapYardLevel
extends GreyboxLevel
## Scrap sorting station. Yellow-edged steel floor carries sound to the floor
## listener; rubber mats and the inspection corridor are the quiet way round.

const METAL_ZONES: Array[Rect2] = [Rect2(11.0, 7.0, 11.0, 7.0), Rect2(23.0, 1.0, 9.0, 6.0)]
const QUIET_GAP: Rect2 = Rect2(1.0, 9.0, 3.0, 3.0)
const CORRIDOR: Rect2 = Rect2(29.0, 7.0, 3.0, 11.0)
## The work order counts bales carried north to south through the corridor.
const WORK_ORDER_PASSAGE: Rect2 = Rect2(29.0, 8.0, 3.0, 9.0)
const BELT_Z: float = 10.5
const BELT_DEPTH: float = 0.8
## Taller than a jump (about 0.9 m), so only the two gaps cross it.
const BELT_HEIGHT: float = 1.15
const BELT_SEGMENTS: Array[Vector2] = [Vector2(4.0, 14.0), Vector2(17.0, 28.0)]
const DEN: Vector3 = Vector3(16.5, 0.03, 3.5)
const PLATE_HEIGHT: float = 0.014
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/gear_cluster.tres"),
	preload("res://features/items/data/control_board.tres"),
	preload("res://features/items/data/copper_coil.tres"),
]
const BALES: Array[ItemData] = [preload("res://features/items/data/compactor_bale.tres")]

var listener: FloorListener


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.SCRAP


func _get_layout() -> PackedStringArray:
	return _get_variant_rows()


func _get_sign_key() -> String:
	return "WORLD_SCRAP"


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return BALES


## Steel plates ring underfoot: the crew hears the same floor the listener does.
func _step_sound_at(point: Vector3) -> AudioStream:
	return Sfx.step_metal() if listener.is_noisy_floor(point) else super._step_sound_at(point)


func _get_decor() -> Array[Array]:
	return [
		["pallet_rack", 7.5, 1.45, 0.0], ["pallet_rack", 1.45, 3.0, 90.0],
		["factory_machine", 13.0, 1.6, 0.0], ["factory_box", 20.0, 1.8, 0.0],
		["factory_cutting", 30.2, 2.0, 90.0], ["factory_pipe", 24.0, 1.4, 0.0],
		["factory_scanner", 7.0, 18.4, 0.0], ["factory_box", 25.5, 15.5, 0.0],
		["pallet_rack", 12.5, 18.9, 0.0],
		["streetLamp", 19.5, 23.2, 0.0], ["streetLamp", 28.7, 25.0, 0.0],
		["palletStack", 5.2, 24.2, 0.0], ["dumpster", 29.3, 22.7, 0.0],
	]


func _build() -> void:
	super._build()
	var steel := IndustrialGraphics.surface("chipped_paint", 1.4, Color("#7d6b45"))
	var belt := IndustrialGraphics.material(Color("#1f2120"))
	var roller := IndustrialGraphics.surface("chipped_paint", 0.8, Color("#a5a79f"))
	for segment in BELT_SEGMENTS:
		_build_belt(segment, steel, belt, roller)


## The belt is collision geometry inside the navigation region, so the listener
## paths around it through the same gaps as the crew.
func _build_belt(span: Vector2, steel: StandardMaterial3D, belt: StandardMaterial3D,
		roller: StandardMaterial3D) -> void:
	var length := span.y - span.x
	var center_x := (span.x + span.y) * 0.5
	_add_block(Vector3(center_x, BELT_HEIGHT * 0.5 - 0.05, BELT_Z),
		Vector3(length, BELT_HEIGHT - 0.1, BELT_DEPTH), steel)
	var details := Node3D.new()
	_geometry.add_child(details)
	IndustrialGraphics.box(details, Vector3(center_x, BELT_HEIGHT - 0.03, BELT_Z),
		Vector3(length - 0.06, 0.06, BELT_DEPTH - 0.14), belt)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(details, Vector3(center_x, BELT_HEIGHT + 0.01, BELT_Z + side * 0.36),
			Vector3(length, 0.08, 0.07), steel)
	for index in int(length / 0.5):
		var x := span.x + 0.25 + index * 0.5
		IndustrialGraphics.rod(details, Vector3(x, BELT_HEIGHT - 0.07, BELT_Z - 0.33),
			Vector3(x, BELT_HEIGHT - 0.07, BELT_Z + 0.33), 0.045, 0.045, roller, 8)
	# Ribs and legs so the side reads as a machine, not a wall.
	var rib := IndustrialGraphics.surface("chipped_paint", 0.8, Color("#474a48"))
	for index in int(length) + 1:
		var x := span.x + index * length / int(length)
		for side: float in [-1.0, 1.0]:
			var face := BELT_Z + side * BELT_DEPTH * 0.5
			IndustrialGraphics.box(details, Vector3(x, 0.52, face), Vector3(0.09, 1.04, 0.05), rib)
			IndustrialGraphics.box(details, Vector3(x, 0.02, face), Vector3(0.2, 0.04, 0.12), rib)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(details, Vector3(center_x, 0.3, BELT_Z + side * BELT_DEPTH * 0.5),
			Vector3(length, 0.07, 0.035), rib)
	IndustrialGraphics.merge(details)


func _get_survey_blocked() -> Array[Rect2]:
	var blocked := super._get_survey_blocked()
	for segment in BELT_SEGMENTS:
		blocked.append(Rect2(segment.x, BELT_Z - BELT_DEPTH * 0.5, segment.y - segment.x, BELT_DEPTH).grow(0.6))
	blocked.append(Rect2(DEN.x - 2.0, DEN.z - 2.0, 4.0, 4.0))
	return blocked


func _setup_site() -> void:
	_build_floor_markings()
	listener = FloorListener.new()
	listener.name = "FloorListener"
	listener.level = self
	listener.round_manager = get_round()
	listener.metal_zones.assign(METAL_ZONES)
	listener.den = DEN
	if get_variant() == 1:
		listener.wake_scale = GameConfig.LISTENER_EARLY_WAKE_SCALE
	listener.position = DEN
	listener.rotation.y = PI
	add_child(listener)
	if multiplayer.is_server():
		get_work_order().bind_passage(WORK_ORDER_PASSAGE)


func _build_floor_markings() -> void:
	var markings := Node3D.new()
	markings.name = "FloorMarkings"
	add_child(markings)
	var plate := IndustrialGraphics.surface("tread_plate", 1.0, Color(1.7, 1.72, 1.66))
	var hazard := IndustrialGraphics.material(Color("#c9a23e"), 0.18)
	var rubber := IndustrialGraphics.textured_material(Color("#262a28"), IndustrialGraphics.Finish.TEXTILE)
	for zone in METAL_ZONES:
		_draw_plate(markings, zone, plate, hazard)
	for area: Rect2 in [QUIET_GAP, CORRIDOR]:
		IndustrialGraphics.box(markings, Vector3(area.get_center().x, PLATE_HEIGHT, area.get_center().y),
			Vector3(area.size.x - 0.1, 0.008, area.size.y - 0.1), rubber)
	_draw_den(markings, hazard)
	IndustrialGraphics.plaque(markings, Vector3(16.5, 2.29, 13.9), "WORLD_SCRAP_METAL", 1.74, 0.00127)
	IndustrialGraphics.plaque(markings, Vector3(26.5, 2.29, 6.9), "WORLD_SCRAP_METAL", 1.74, 0.00127)
	IndustrialGraphics.plaque(markings, Vector3(30.5, 2.29, 17.9), "WORLD_SCRAP_QUIET", 1.40, 0.00127)
	IndustrialGraphics.plaque(markings, Vector3(2.5, 2.29, 11.9), "WORLD_SCRAP_QUIET", 1.40, 0.00127)
	IndustrialGraphics.plaque(markings, Vector3(3.5, 2.40, 19.9), "WORLD_SCRAP_FIRE_EXIT", 1.40, 0.00127, PI)


func _draw_plate(parent: Node3D, zone: Rect2, plate: StandardMaterial3D, hazard: StandardMaterial3D) -> void:
	var center := zone.get_center()
	IndustrialGraphics.box(parent, Vector3(center.x, PLATE_HEIGHT, center.y),
		Vector3(zone.size.x, 0.008, zone.size.y), plate)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.box(parent, Vector3(center.x, PLATE_HEIGHT + 0.004, center.y + side * (zone.size.y * 0.5 - 0.06)),
			Vector3(zone.size.x, 0.006, 0.1), hazard)
		IndustrialGraphics.box(parent, Vector3(center.x + side * (zone.size.x * 0.5 - 0.06), PLATE_HEIGHT + 0.004, center.y),
			Vector3(0.1, 0.006, zone.size.y), hazard)
	# Seams between plates make the steel readable under a flashlight.
	var seam := IndustrialGraphics.material(Color("#3a3c3a"))
	for index in range(1, int(zone.size.x)):
		IndustrialGraphics.box(parent, Vector3(zone.position.x + index, PLATE_HEIGHT + 0.003, center.y),
			Vector3(0.025, 0.004, zone.size.y - 0.2), seam)


func _draw_den(parent: Node3D, hazard: StandardMaterial3D) -> void:
	var pit := IndustrialGraphics.material(Color("#111312"))
	var grate := IndustrialGraphics.surface("chipped_paint", 0.8, Color("#5c5f5a"))
	IndustrialGraphics.box(parent, Vector3(DEN.x, PLATE_HEIGHT, DEN.z), Vector3(2.2, 0.008, 2.2), pit)
	for index in 6:
		var offset := -0.9 + index * 0.36
		IndustrialGraphics.box(parent, Vector3(DEN.x + offset, PLATE_HEIGHT + 0.004, DEN.z),
			Vector3(0.05, 0.01, 2.1), grate)
	for side: float in [-1.0, 1.0]:
		for index in 8:
			var mark := IndustrialGraphics.box(parent, Vector3(DEN.x - 1.0 + index * 0.29, PLATE_HEIGHT + 0.004,
				DEN.z + side * 1.2), Vector3(0.16, 0.006, 0.08), hazard)
			mark.rotation.y = 0.6
	IndustrialGraphics.plaque(parent, Vector3(DEN.x, 2.29, 1.1), "WORLD_SCRAP_PIT", 1.40, 0.00127)
