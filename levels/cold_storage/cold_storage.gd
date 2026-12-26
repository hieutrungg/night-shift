class_name ColdStorageLevel
extends GreyboxLevel
## Abandoned cold storage plant. The hanging hall is the short way north, but
## its ceiling hook rail carries the rail hanger, which sees anyone standing
## near the rail. The packing corridor on the east side is longer and has no
## rail; the seeded long-rail variant runs the rail on down that corridor too.

const HALL: Rect2 = Rect2(1.0, 6.0, 26.0, 8.0)
const CORRIDOR: Rect2 = Rect2(27.0, 1.0, 5.0, 19.0)
## Rail junctions (floor plan) and the runs between them. Base layout first.
const RAIL_POINTS: PackedVector3Array = [
	Vector3(3.5, 0.03, 8.5), Vector3(12.5, 0.03, 8.5), Vector3(22.5, 0.03, 8.5),
	Vector3(3.5, 0.03, 11.5), Vector3(12.5, 0.03, 11.5), Vector3(22.5, 0.03, 11.5),
	Vector3(22.5, 0.03, 10.5),
]
const RAIL_LINKS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 4), Vector2i(4, 5), Vector2i(0, 3), Vector2i(1, 4),
	Vector2i(2, 6), Vector2i(6, 5),
]
## The long-rail variant leaves the hall through the corridor door and runs
## the length of the packing corridor.
const LONG_RAIL_POINTS: PackedVector3Array = [
	Vector3(29.5, 0.03, 10.5), Vector3(29.5, 0.03, 2.5), Vector3(29.5, 0.03, 17.5),
]
const LONG_RAIL_LINKS: Array[Vector2i] = [Vector2i(6, 7), Vector2i(7, 8), Vector2i(7, 9)]
const PATROL: PackedInt32Array = [0, 1, 2, 5, 4, 1, 4, 3]
const LONG_PATROL: PackedInt32Array = [0, 1, 2, 6, 7, 8, 7, 9, 7, 6, 5, 4, 3]
## It sleeps among the frozen stock, halfway along the north rail.
const DEN: Vector3 = Vector3(8.0, 0.03, 8.5)
## Pallets of frozen cartons: the only cover in the hall that hides an upright worker.
const STACKS: Array[Rect2] = [Rect2(6.5, 9.55, 2.0, 0.9), Rect2(15.5, 9.55, 2.0, 0.9), Rect2(17.6, 12.6, 1.8, 0.9)]
const STACK_HEIGHT: float = 1.9
## Packing benches against the corridor's east wall.
const BENCHES: Array[Rect2] = [Rect2(31.0, 4.0, 0.95, 2.4), Rect2(31.0, 12.5, 0.95, 2.4)]
## Hanging stock is spaced along the rail, kept clear of junctions and the den.
const STOCK_SPACING: float = 1.6
const STOCK_CLEARANCE: float = 0.7
## The work order counts compressors carried north to south down the corridor.
const WORK_ORDER_PASSAGE: Rect2 = Rect2(27.0, 5.0, 5.0, 10.0)
const ITEMS: Array[ItemData] = [
	preload("res://features/items/data/frozen_tuna.tres"),
	preload("res://features/items/data/ammonia_valve.tres"),
	preload("res://features/items/data/temperature_logger.tres"),
]
const COMPRESSORS: Array[ItemData] = [preload("res://features/items/data/compressor_unit.tres")]
const PLAQUE_PIXEL: float = 0.00127
## oparaskos's halved carcass on its own hook (CC BY), tinted to read as beef.
const CARCASS: PackedScene = preload("res://assets/models/pig_carcass/pig_carcass.glb")
const CARCASS_TINT: Color = Color(0.42, 0.36, 0.34)
## The model's hook tip sits this far below its trolley on the rail.
const CARCASS_HANG: float = 0.02

var hanger: RailHanger

## The carcass model's hook top in its own space, measured once from the unskinned hook mesh.
var _carcass_hook_top: Vector3
var _carcass_skin: Material


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.COLD_STORAGE


func get_rail_points() -> PackedVector3Array:
	var points := RAIL_POINTS.duplicate()
	if get_variant() > 0:
		points.append_array(LONG_RAIL_POINTS)
	return points


func get_rail_links() -> Array[Vector2i]:
	var links := RAIL_LINKS.duplicate()
	if get_variant() > 0:
		links.append_array(LONG_RAIL_LINKS)
	return links


func _get_layout() -> PackedStringArray:
	return _get_variant_rows()


func _get_sign_key() -> String:
	return "WORLD_COLD_STORAGE"


func _get_item_pool() -> Array[ItemData]:
	return ITEMS


func _get_bulky_pool() -> Array[ItemData]:
	return COMPRESSORS


func _create_materials() -> void:
	super._create_materials()
	_wall_material.albedo_color = Color("#aebcc2")
	_ceiling_material.albedo_color = Color("#8f999c")
	_floor_material = _make_textured_material(GROUND_TEXTURE, 3.0, Color("#8c9799"))


func _get_decor() -> Array[Array]:
	return [
		["factory_box", 3.0, 18.3, 0.0], ["factory_scanner", 9.0, 18.6, 0.0],
		["streetLamp", 19.5, 23.2, 0.0], ["streetLamp", 28.7, 25.0, 0.0],
		["palletStack", 5.2, 24.2, 0.0], ["dumpster", 29.3, 22.7, 0.0],
	]


func _build() -> void:
	super._build()
	var carton := IndustrialGraphics.textured_material(Color("#b9a88a"), IndustrialGraphics.Finish.WOOD)
	for rect in STACKS:
		_build_stack(rect, carton)
	var steel := IndustrialGraphics.textured_material(Color("#9aa2a4"), IndustrialGraphics.Finish.METAL)
	for rect in BENCHES:
		var center := rect.get_center()
		_add_block(Vector3(center.x, 0.45, center.y), Vector3(rect.size.x, 0.9, rect.size.y), steel)
	_build_rail()
	_build_compressor_bank(steel)


## A pallet of frozen cartons: collision, so it hides workers behind it.
func _build_stack(rect: Rect2, carton: StandardMaterial3D) -> void:
	var center := rect.get_center()
	var pallet := IndustrialGraphics.textured_material(Color("#6b5a42"), IndustrialGraphics.Finish.WOOD)
	IndustrialGraphics.box(_geometry, Vector3(center.x, 0.07, center.y), Vector3(rect.size.x, 0.14, rect.size.y), pallet)
	_add_block(Vector3(center.x, (STACK_HEIGHT + 0.14) * 0.5, center.y),
		Vector3(rect.size.x - 0.08, STACK_HEIGHT - 0.14, rect.size.y - 0.06), carton)
	var frost := IndustrialGraphics.material(Color("#e3ecef"))
	frost.roughness = 0.9
	IndustrialGraphics.box(_geometry, Vector3(center.x, STACK_HEIGHT + 0.005, center.y),
		Vector3(rect.size.x - 0.1, 0.012, rect.size.y - 0.08), frost)
	var label := IndustrialGraphics.material(Color("#2c4f74"))
	for side: float in [-1.0, 1.0]:
		for row in 3:
			IndustrialGraphics.box(_geometry, Vector3(center.x - 0.4 + row * 0.4, 0.55 + row * 0.45,
				center.y + side * (rect.size.y * 0.5 - 0.025)), Vector3(0.2, 0.08, 0.01), label)


## Overhead I-beam with hangers to the ceiling, a painted strip under it and
## frozen stock hooked along it. Only the hanger moves on it.
func _build_rail() -> void:
	var steel := IndustrialGraphics.textured_material(Color("#6e7477"), IndustrialGraphics.Finish.METAL)
	var paint := IndustrialGraphics.material(Color("#c9a227"), 0.05)
	var points := get_rail_points()
	var links := get_rail_links()
	for link in links:
		var a := points[link.x]
		var b := points[link.y]
		var length := a.distance_to(b)
		var along := (b - a).normalized()
		var mid := (a + b) * 0.5
		var beam := IndustrialGraphics.box(_geometry, Vector3(mid.x, HangerBody.RAIL_HEIGHT + 0.02, mid.z),
			Vector3(0.09, 0.12, length + 0.09), steel)
		beam.rotation.y = atan2(along.x, along.z)
		var strip := IndustrialGraphics.box(_geometry, Vector3(mid.x, FLOOR_LIFT + 0.012, mid.z),
			Vector3(0.12, 0.004, length), paint)
		strip.rotation.y = beam.rotation.y
		var steps := int(length / 2.0)
		for step in steps + 1:
			var at := a.lerp(b, float(step) / maxf(steps, 1))
			IndustrialGraphics.rod(_geometry, Vector3(at.x, HangerBody.RAIL_HEIGHT + 0.08, at.z),
				Vector3(at.x, WALL_HEIGHT, at.z), 0.02, 0.02, steel, 6)
		_hang_stock(a, b, points)


## Sides of beef hung by the hind leg, like the hanger itself.
func _hang_stock(a: Vector3, b: Vector3, points: PackedVector3Array) -> void:
	var count := int(a.distance_to(b) / STOCK_SPACING)
	for index in count:
		var at := a.lerp(b, (index + 0.5) / count)
		if _near_any(at, points) or at.distance_to(DEN) < STOCK_CLEARANCE * 2.0:
			continue
		var carcass := _new_carcass()
		carcass.rotation.y = float(index % 3) * 0.7
		_geometry.add_child(carcass)
		carcass.position = Vector3(at.x, HangerBody.RAIL_HEIGHT - CARCASS_HANG, at.z) - carcass.basis * _carcass_hook_top


func _new_carcass() -> Node3D:
	var carcass := CARCASS.instantiate() as Node3D
	for node in carcass.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.skin == null and mesh_node.skeleton == NodePath(""):
			continue
		if _carcass_skin == null:
			var tinted := mesh_node.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			tinted.albedo_color = CARCASS_TINT
			tinted.roughness = 0.85
			_carcass_skin = tinted
		mesh_node.set_surface_override_material(0, _carcass_skin)
	if _carcass_skin != null and _carcass_hook_top == Vector3.ZERO:
		var hook := carcass.find_child("Object_4", true, false) as MeshInstance3D
		var box := ModelBounds.relative_transform(carcass, hook) * hook.get_aabb()
		_carcass_hook_top = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	return carcass


func _near_any(at: Vector3, points: PackedVector3Array) -> bool:
	for point in points:
		if at.distance_to(point) < STOCK_CLEARANCE:
			return true
	return false


## A row of compressors along the machine room's north wall.
func _build_compressor_bank(steel: StandardMaterial3D) -> void:
	var casing := IndustrialGraphics.textured_material(Color("#3d6f8c"), IndustrialGraphics.Finish.METAL)
	_add_block(Vector3(24.0, 0.6, 1.45), Vector3(3.6, 1.2, 0.9), casing)
	for index in 3:
		var x := 22.8 + index * 1.2
		IndustrialGraphics.rod(_geometry, Vector3(x, 1.2, 1.4), Vector3(x, WALL_HEIGHT, 1.4), 0.07, 0.07, steel, 10)
	IndustrialGraphics.plaque(_geometry, Vector3(24.0, 0.85, 1.9), "WORLD_COLD_STORAGE_AMMONIA", 1.2, 0.0009)


func _get_survey_blocked() -> Array[Rect2]:
	var blocked := super._get_survey_blocked()
	for rect in STACKS + BENCHES:
		blocked.append(rect.grow(0.6))
	blocked.append(Rect2(22.0, 1.0, 4.0, 1.5))
	return blocked


func _setup_site() -> void:
	_build_signs()
	hanger = RailHanger.new()
	hanger.name = "RailHanger"
	hanger.level = self
	hanger.round_manager = get_round()
	hanger.rail_points = get_rail_points()
	hanger.rail_links.assign(get_rail_links())
	hanger.patrol = LONG_PATROL if get_variant() > 0 else PATROL
	hanger.den = DEN
	hanger.position = DEN
	add_child(hanger)
	get_light_flicker().restless.append(hanger)
	if multiplayer.is_server():
		get_work_order().bind_passage(WORK_ORDER_PASSAGE)


func _build_signs() -> void:
	var signs := Node3D.new()
	signs.name = "Signs"
	add_child(signs)
	IndustrialGraphics.plaque(signs, Vector3(15.5, 2.45, 13.94), "WORLD_COLD_STORAGE_HALL", 1.9, PLAQUE_PIXEL, PI)
	IndustrialGraphics.plaque(signs, Vector3(15.5, 2.45, 15.06), "WORLD_COLD_STORAGE_HALL", 1.9, PLAQUE_PIXEL)
	IndustrialGraphics.plaque(signs, Vector3(29.5, 2.35, 19.94), "WORLD_COLD_STORAGE_CORRIDOR", 1.6, PLAQUE_PIXEL, PI)
	IndustrialGraphics.plaque(signs, Vector3(29.5, 2.35, 1.06), "WORLD_COLD_STORAGE_CORRIDOR", 1.6, PLAQUE_PIXEL)
