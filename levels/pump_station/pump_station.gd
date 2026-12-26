class_name PumpStationLevel
extends GreyboxLevel

const BASIN: Rect2 = Rect2(13.0, 7.0, 7.0, 8.0)
const CATWALK: Rect2 = Rect2(5.0, 7.0, 4.0, 8.0)
const DRY_PASSAGE: Rect2 = Rect2(5.36, 7.5, 3.28, 7.0)
const DECK_HEIGHT: float = 0.48
const DECK_DEPTH: float = 0.18
const RAMP_LENGTH: float = 1.45
const PIPE_MOUTH: Vector3 = Vector3(19.12, 0.0, 11.57)
const RESERVE_PANEL_POSITION: Vector3 = Vector3(13.35, 0.0, 5.80)
## Variant 1: low water is short, high water long, same cycle length.
const SHORT_LOW_DURATIONS: Array[float] = [12.0, 6.0, 22.0, 6.0]
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/spare_parts.tres"),
	preload("res://features/items/data/bench_scale.tres"),
	preload("res://features/items/data/sewing_drive.tres"),
]
const VALVES: Array[ItemData] = [preload("res://features/items/data/pump_valve.tres")]

var crawler: PipeCrawler
var reserve_panel: PumpReservePanel


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.PUMP


func _get_layout() -> PackedStringArray:
	return _get_variant_rows()


func _get_sign_key() -> String:
	return "WORLD_PUMP"


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return VALVES


func _step_sound_at(point: Vector3) -> AudioStream:
	var wet := water_cycle.contains(point) and point.y < water_cycle.water_height()
	return Sfx.step_water() if wet else super._step_sound_at(point)


func _create_materials() -> void:
	super._create_materials()
	_wall_material.albedo_color = Color("#708078")
	_ceiling_material.albedo_color = Color("#67716e")
	_floor_material = _make_textured_material(GROUND_TEXTURE, 3.0, Color("#788480"))


func _get_decor() -> Array[Array]:
	return [
		["factory_machine", 14.3, 1.55, 0.0], ["factory_machine", 19.0, 2.3, 90.0],
		["factory_pipe", 19.4, 5.3, 90.0], ["factory_pipe", 21.8, 2.55, 90.0],
		["pallet_rack", 2.0, 2.1, 90.0], ["pallet_rack", 29.2, 3.2, 0.0],
		["factory_box", 2.9, 14.3, 0.0], ["factory_box", 26.4, 16.3, 0.0],
		["streetLamp", 19.4, 23.1, 0.0], ["streetLamp", 28.7, 25.0, 0.0],
	]


func _build() -> void:
	super._build()
	var floor := IndustrialGraphics.textured_material(Color("#4b635a"), IndustrialGraphics.Finish.METAL)
	var steel := IndustrialGraphics.textured_material(Color("#505851"), IndustrialGraphics.Finish.METAL)
	var grip := IndustrialGraphics.material(Color("#313f39"))
	var paint := IndustrialGraphics.material(Color("#a98a4c"), 0.08)
	var center := CATWALK.get_center()
	_add_block(Vector3(center.x, DECK_HEIGHT - DECK_DEPTH * 0.5, center.y),
		Vector3(CATWALK.size.x, DECK_DEPTH, CATWALK.size.y + 0.04), floor)
	_build_ramp(CATWALK.position.y, -1.0, floor)
	_build_ramp(CATWALK.end.y, 1.0, floor)
	for side: float in [-1.0, 1.0]:
		var rail_x := center.x + side * (CATWALK.size.x * 0.5 - 0.10)
		_add_block(Vector3(rail_x, DECK_HEIGHT + 0.52, center.y),
			Vector3(0.09, 0.11, CATWALK.size.y - 0.12), steel)
		for post in 5:
			var z := CATWALK.position.y + 0.20 + post * 1.89
			IndustrialGraphics.box(_geometry, Vector3(rail_x, DECK_HEIGHT + 0.24, z),
				Vector3(0.075, 0.54, 0.085), steel)
		IndustrialGraphics.box(_geometry, Vector3(rail_x - side * 0.15, DECK_HEIGHT + 0.005, center.y),
			Vector3(0.07, 0.009, CATWALK.size.y - 0.10), paint)
	for index in 7:
		var z := CATWALK.position.y + 1.0 + index
		IndustrialGraphics.box(_geometry, Vector3(center.x, DECK_HEIGHT + 0.004, z),
			Vector3(CATWALK.size.x - 0.42, 0.007, 0.024), grip)


func _build_ramp(edge_z: float, direction: float, floor: StandardMaterial3D) -> void:
	var pitch := direction * atan2(DECK_HEIGHT, RAMP_LENGTH)
	var dimensions := Vector3(CATWALK.size.x, DECK_DEPTH, Vector2(DECK_HEIGHT, RAMP_LENGTH).length() + 0.065)
	var at := Vector3(CATWALK.get_center().x, (DECK_HEIGHT - DECK_DEPTH * cos(pitch)) * 0.5,
		edge_z + direction * (RAMP_LENGTH * 0.5 - 0.023))
	var ramp := _add_collider(at, dimensions)
	ramp.rotation.x = pitch
	IndustrialGraphics.box(ramp, Vector3.ZERO, dimensions, floor)


func _get_survey_blocked() -> Array[Rect2]:
	var blocked := super._get_survey_blocked()
	blocked.append(BASIN.grow(1.0))
	blocked.append(CATWALK.grow(1.0))
	blocked.append(Rect2(RESERVE_PANEL_POSITION.x - 1.5, RESERVE_PANEL_POSITION.z - 1.5, 3.0, 3.0))
	blocked.append(Rect2(PIPE_MOUTH.x - 1.5, PIPE_MOUTH.z - 1.5, 3.0, 3.0))
	return blocked


func _setup_site() -> void:
	_build_pump_hardware()
	water_cycle = PumpWaterCycle.new()
	water_cycle.name = "WaterCycle"
	water_cycle.round_manager = get_round()
	water_cycle.basin = BASIN
	if get_variant() == 1:
		water_cycle.durations.assign(SHORT_LOW_DURATIONS)
	add_child(water_cycle)
	reserve_panel = PumpReservePanel.new()
	reserve_panel.name = "ReservePanel"
	reserve_panel.water = water_cycle
	reserve_panel.position = RESERVE_PANEL_POSITION
	reserve_panel.rotation.y = PI
	add_child(reserve_panel)
	pump_report = PumpRouteReport.new()
	pump_report.name = "RouteReport"
	pump_report.round_manager = get_round()
	pump_report.water = water_cycle
	pump_report.deck_passage = DRY_PASSAGE
	pump_report.deck_height = DECK_HEIGHT
	add_child(pump_report)
	crawler = PipeCrawler.new()
	crawler.name = "PipeCrawler"
	crawler.level = self
	crawler.round_manager = get_round()
	crawler.water = water_cycle
	crawler.position = PIPE_MOUTH
	crawler.pipe_mouth = to_global(PIPE_MOUTH)
	add_child(crawler)
	if multiplayer.is_server():
		get_work_order().bind_dry_path(DRY_PASSAGE, DECK_HEIGHT)


func _build_pump_hardware() -> void:
	var rust := IndustrialGraphics.textured_material(Color("#51483c"), IndustrialGraphics.Finish.METAL)
	var pipe := IndustrialGraphics.material(Color("#615747"))
	var open_end := IndustrialGraphics.material(Color("#121d1b"))
	var hazard := IndustrialGraphics.material(Color("#c29148"), 0.16)
	var bore := PIPE_MOUTH + Vector3(0.18, 0.60, 0)
	IndustrialGraphics.rod(self, bore + Vector3.RIGHT * 0.88, bore, 0.62, 0.62, rust, 18)
	IndustrialGraphics.rod(self, bore + Vector3.RIGHT * 0.10, bore - Vector3.RIGHT * 0.05, 0.68, 0.68, pipe, 18)
	IndustrialGraphics.rod(self, bore - Vector3.RIGHT * 0.052, bore - Vector3.RIGHT * 0.063,
		0.55, 0.55, open_end, 18)
	for level: int in 5:
		var y := 0.20 + level * 0.12
		var length := 0.34 if level == 2 else 0.19
		IndustrialGraphics.box(self, Vector3(BASIN.end.x - 0.011, y, 13.78),
			Vector3(0.016, 0.037, length), hazard)
	for side: float in [-1.0, 1.0]:
		var handoff_z := BASIN.get_center().y + side * (BASIN.size.y * 0.5 + 0.08)
		for index in 10:
			var x := BASIN.position.x + 0.38 + index * 0.69
			var mark := IndustrialGraphics.box(self, Vector3(x, 0.016, handoff_z), Vector3(0.39, 0.008, 0.12), hazard)
			mark.rotation.y = -0.40
		var walk_z := CATWALK.get_center().y + side * (CATWALK.size.y * 0.5 + 0.50)
		IndustrialGraphics.plaque(self, Vector3(CATWALK.get_center().x, 2.54, walk_z),
			"WORLD_PUMP_CATWALK", 1.74, 0.00155, 0.0 if side > 0.0 else PI)
	IndustrialGraphics.plaque(self, Vector3(16.6, 2.24, 16.8), "WORLD_PUMP_BASIN", 1.47, 0.00155)
