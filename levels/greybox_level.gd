class_name GreyboxLevel
extends Node3D
## Builds a blockout level from an ASCII layout: one character = one cell.
## Subclasses override _get_layout() and _get_item_pool().
##
## Legend:
##   #  wall (full height)        .  indoor floor (has ceiling)
##   D/O  closed/open doorway    L  indoor floor + ceiling light
##   i  indoor floor + item spawn ,  outdoor ground (no ceiling)
##   P  outdoor player spawn      V  van / drop-off area (placeholder)
##   M  indoor floor + monster spawn  B  indoor floor + bulky loot spawn

enum RunKind { WALL, INDOOR, OUTDOOR }

const CELL: float = 1.0
const WALL_HEIGHT: float = 3.0
## Thicker than the moon shadow's bias, or moonlight shows along the tops of the walls.
const CEILING_THICKNESS: float = 0.5
const DOOR_HEIGHT: float = 2.2
const BOUNDARY_HEIGHT: float = 6.0
const INDOOR_CHARS: String = ".DLiMBO"
const OUTDOOR_CHARS: String = ",PV"

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const DELIVERED_GEAR: Dictionary[int, ItemData] = {
	ShiftContract.Supply.MALLET: preload("res://features/items/data/resonance_mallet.tres"),
	ShiftContract.Supply.LONG_FLASHLIGHT: preload("res://features/items/data/long_flashlight.tres"),
	ShiftContract.Supply.REFLECTOR: preload("res://features/items/data/reflector.tres"),
}
const DELIVERY_OFFSETS: Dictionary[int, Vector3] = {
	ShiftContract.Supply.MALLET: Vector3(1.72, 0.24, -0.49),
	ShiftContract.Supply.LONG_FLASHLIGHT: Vector3(0.80, 0.20, -0.70),
	ShiftContract.Supply.REFLECTOR: Vector3(-0.70, 0.26, -0.70),
}
const DELIVERY_SLOT_SPACING: float = 0.55
const DOOR_SCENE: PackedScene = preload("res://features/doors/door.tscn")
const ITEM_SCENE: PackedScene = preload("res://features/items/item.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/hud/hud.tscn")
const VAN_SCENE: PackedScene = preload("res://features/round/van.tscn")
const MONSTER_SCENE: PackedScene = preload("res://features/monster/mannequin.tscn")
const TROLLEY_SCENE: PackedScene = preload("res://features/monster/inventory_trolley.tscn")
## Mannequins start slightly above the floor and settle with gravity.
const MONSTER_SPAWN_LIFT: float = 0.1
## Longest the loading screen waits for the host to seat this player.
const SEATING_TIMEOUT_SEC: float = 10.0
const RESTART_FLUSH_FRAMES: int = 2
## Time for in-flight player movement packets to land before despawning.
const RESTART_SYNC_STOP_SEC: float = 0.25
## Navigation mesh sizes: multiples of the 0.25 m voxel; the radius must fit
## a 1-cell doorway.
const NAV_AGENT_RADIUS: float = 0.25
const NAV_AGENT_HEIGHT: float = 2.0
const NAV_MAX_CLIMB: float = 0.25
## Fluorescent fitting under each ceiling light, so the glow has a visible source.
const FITTING_SIZE: Vector3 = Vector3(1.2, 0.04, 0.26)
const TUBE_SIZE: Vector3 = Vector3(1.08, 0.035, 0.09)
const TUBE_GAP: float = 0.06
## The moon only lights the lot; two short cascades keep its shadow cheap and sharp.
const MOON_SHADOW_DISTANCE: float = 45.0
## Bulky loot is tall, so it starts higher above the floor before it settles.
const BULKY_SPAWN_HEIGHT: float = 0.8
## ambientCG textures (CC0) and how many metres one repeat of each covers.
const TEXTURE_DIR: String = "res://assets/textures/ambientcg/"
const PLASTER_TEXTURE: String = "Plaster007"
const PLASTER_TILE_M: float = 2.0
const FLOOR_TEXTURE: String = "Tiles140"
const FLOOR_TILE_M: float = 2.0
const CEILING_TEXTURE: String = "OfficeCeiling001"
const CEILING_TILE_M: float = 2.0
const GROUND_TEXTURE: String = "wet_asphalt"
const GROUND_TILE_M: float = 3.2
const GROUND_TINT: Color = Color(1.15, 1.2, 1.28)
const GROUND_BUMP: float = 0.55
## Indoor floor is a visual layer just above the ground collider.
const FLOOR_LIFT: float = 0.005
const FLOOR_THICKNESS: float = 0.01

## 0 picks new loot every round; any other value repeats the same loot.
@export var item_seed: int = 0
## Seeded site variant; -1 reads it from the layout message (tests may set it).
@export var variant: int = -1
## Each round the real showroom mannequin may secretly take a decoy's place.
## Tests that need it at a known spot turn this off before adding the level.
@export var shuffle_showroom: bool = true

var _rows: PackedStringArray = []
var _player: Player = null
var _hud: Hud = null
var _seating_pending: bool = false
var _round: RoundManager
var _trip: TripController
var _supplies: ShiftSupplies
var _dispatch: ShiftDispatch
var _survey: ShiftSurvey
var _work_order: ShiftWorkOrder
var water_cycle: PumpWaterCycle
var pump_report: PumpRouteReport
var combat: ShiftCombat
var _trolley: InventoryTrolley
var _trolley_site: Marker3D
var _van: Van = null
var _players_root: Node3D
var _player_spawner: MultiplayerSpawner
var _items_root: Node3D
var _item_spawner: MultiplayerSpawner
var _monsters_root: Node3D
var _monster_spawner: MultiplayerSpawner
var _monsters: Array[Mannequin] = []
var _spectator: Spectator = null
var _flicker: LightFlicker
var _acoustics: Acoustics
var _doors: Array[Door] = []
var _items: Array[Item] = []
var _player_spawns: Array[Vector3] = []
var _item_spawns: Array[Vector3] = []
var _van_cells: Array[Vector3] = []
var _monster_spawns: Array[Vector3] = []
var _bulky_spawns: Array[Vector3] = []
## Steps from the nearest outdoor cell, per walkable cell (doors open away from it).
var _depth: Dictionary[Vector2i, int] = {}
## Footprints of placed decor, for placement checks: [{"id": String, "rect": Rect2}].
var _decor_footprints: Array[Dictionary] = []

var _navigation: NavigationRegion3D
var _geometry: Node3D
var _style: SiteStyle
var _wall_material: StandardMaterial3D
var _facade_material: StandardMaterial3D
var _ceiling_material: StandardMaterial3D
var _ground_material: StandardMaterial3D
var _floor_material: StandardMaterial3D


func _ready() -> void:
	_rows = _get_layout()
	if not _is_layout_valid():
		return
	_create_materials()
	_setup_atmosphere()
	# Geometry sits under the navigation region so the host can bake it.
	_navigation = NavigationRegion3D.new()
	_navigation.name = "Navigation"
	add_child(_navigation)
	_geometry = Node3D.new()
	_geometry.name = "Geometry"
	_navigation.add_child(_geometry)
	_build()
	_build_exterior()
	# Decor goes in before the bake so the mannequin paths around furniture.
	_place_decor()
	_register_decor_lights()
	if multiplayer.is_server():
		_bake_navigation()
	_setup_round()
	_setup_site()
	_add_dressing()
	_setup_item_spawning()
	_setup_monster_spawning()
	_setup_player_spawning()
	if multiplayer.is_server():
		Net.all_players_loaded.connect(_on_all_players_loaded, CONNECT_ONE_SHOT)
		Net.player_left.connect(_on_player_left)
	Net.report_level_loaded(get_site(), _rows)


func _exit_tree() -> void:
	# Keep shared material overrides alive while the retiring scene frees its instances.
	var next_frame := get_tree().process_frame
	if not next_frame.is_connected(GreyboxLevel._clear_render_caches):
		next_frame.connect(GreyboxLevel._clear_render_caches, CONNECT_ONE_SHOT)


static func _clear_render_caches() -> void:
	PropFactory.clear_cache()
	LootGlow.clear_cache()


## The player controlled on this machine (null until spawned).
func get_player() -> Player:
	return _player


func get_players() -> Array[Player]:
	var result: Array[Player] = []
	for child in _players_root.get_children():
		var player := child as Player
		if player != null and not player.is_queued_for_deletion():
			result.append(player)
	return result


func get_doors() -> Array[Door]:
	return _doors


func get_items() -> Array[Item]:
	return _items


## Items are named by spawn index, the same on every peer.
func get_item(index: int) -> Item:
	return _items_root.get_node_or_null(NodePath("Item_%d" % index)) as Item


func get_mallet() -> Item:
	return get_supply_item(ShiftContract.Supply.MALLET)


func get_supply_item(supply: int, index: int = 0) -> Item:
	return _items_root.get_node_or_null(_supply_name(supply, index)) as Item


func get_player_spawns() -> Array[Vector3]:
	return _player_spawns


func get_item_spawns() -> Array[Vector3]:
	return _item_spawns


func get_bulky_spawns() -> Array[Vector3]:
	return _bulky_spawns


func get_round() -> RoundManager:
	return _round


func get_trip() -> TripController:
	return _trip


func get_dispatch() -> ShiftDispatch:
	return _dispatch


func get_survey() -> ShiftSurvey:
	return _survey


func get_work_order() -> ShiftWorkOrder:
	return _work_order


func get_trolley() -> InventoryTrolley:
	return _trolley


func get_layout_width() -> int:
	return _rows[0].length()


func get_layout_depth() -> int:
	return _rows.size()


## Null when the layout has no van cells.
func get_van() -> Van:
	return _van


func get_decor_footprints() -> Array[Dictionary]:
	return _decor_footprints


## Cells decor must leave free: both sides of every door (the panel swings
## there), loot spawns, the mannequin start and player spawns.
func get_reserved_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in _rows.size():
		for col in _rows[row].length():
			var cell := _rows[row][col]
			if "iMPB".contains(cell):
				cells.append(Vector2i(col, row))
			elif cell == "D" or cell == "O":
				for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next := Vector2i(col, row) + offset
					if not _is_wall(next.x, next.y) and _is_inside(next):
						cells.append(next)
	return cells


## The layout character at a cell ("" outside the map).
func get_layout_char(cell: Vector2i) -> String:
	return _rows[cell.y][cell.x] if _is_inside(cell) else ""


func get_layout_fingerprint() -> String:
	return ShiftSites.fingerprint(get_site(), _rows)


func get_site() -> ShiftSites.Site:
	return ShiftSites.Site.OFFICE


func get_variant() -> int:
	if variant < 0:
		var current := Net.in_game and Net.level_id == get_site()
		variant = ShiftSites.variant_from(get_site(), Net.layout_modules) if current else 0
	return variant


## Rows of this site's seeded variant (industrial sites).
func _get_variant_rows() -> PackedStringArray:
	return ShiftSites.rows_for(get_site(), ShiftSites.variant_modules(get_site(), get_variant()))


## Steps from the nearest outdoor cell (-1 for walls or unreachable cells).
func get_cell_depth(cell: Vector2i) -> int:
	return _depth.get(cell, -1)


func is_indoors(point: Vector3) -> bool:
	var cell := get_layout_char(Vector2i((Vector2(point.x, point.z) / CELL).floor()))
	return not cell.is_empty() and INDOOR_CHARS.contains(cell)


## True when the cell is a wall (decor must not be inside one).
func is_wall_cell(cell: Vector2i) -> bool:
	return _is_wall(cell.x, cell.y)


func get_light_flicker() -> LightFlicker:
	return _flicker


## The first mannequin (the showroom one); null until spawned.
func get_monster() -> Mannequin:
	var monsters := get_monsters()
	return monsters[0] if not monsters.is_empty() else null


## Every spawned mannequin, in spawn order.
func get_monsters() -> Array[Mannequin]:
	var result: Array[Mannequin] = []
	for monster in _monsters:
		if is_instance_valid(monster) and not monster.is_queued_for_deletion():
			result.append(monster)
	return result


## Host only: kills a player (monster touch). Ends the round when nobody is left.
func kill_player(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null or player.is_dead or player.seat_index >= 0:
		return
	if player.held_item != null:
		player.held_item.force_release()
	_set_player_dead.rpc(peer_id)
	_end_round_if_all_dead()


## Host only: clears players and items on every peer, then reloads the level.
func restart_round() -> void:
	if not multiplayer.is_server():
		return
	if _round.phase != RoundManager.Phase.ENDED or not Net.lock_next_shift():
		return
	_stop_player_sync.rpc()
	get_tree().create_timer(RESTART_SYNC_STOP_SEC).timeout.connect(_despawn_before_restart)


func _despawn_before_restart() -> void:
	if not multiplayer.is_server() or not Net.in_game:
		return
	if not Net.has_shift_crew():
		Net.return_to_menu("ROUND_REASON_CREW_SHORT")
		return
	for root: Node in [_items_root, _players_root, _monsters_root]:
		for child in root.get_children():
			child.queue_free()
	# Despawn messages must reach clients while they still have this level,
	# otherwise they arrive for nodes the client already unloaded.
	get_tree().process_frame.connect(_flush_restart.bind(RESTART_FLUSH_FRAMES), CONNECT_ONE_SHOT)


func _flush_restart(frames_left: int) -> void:
	if not multiplayer.is_server() or not Net.in_game:
		return
	if frames_left > 1:
		get_tree().process_frame.connect(_flush_restart.bind(frames_left - 1), CONNECT_ONE_SHOT)
	elif not Net.restart_match():
		Net.return_to_menu("ROUND_REASON_CREW_SHORT")


@rpc("authority", "call_local", "reliable")
func _stop_player_sync() -> void:
	if _player != null:
		_player.stop_syncing()


@rpc("authority", "call_local", "reliable")
func _set_player_dead(peer_id: int) -> void:
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null:
		return
	player.die()
	if player == _player:
		if _hud != null:
			_hud.play_death_sting()
	else:
		Sfx.play_at(self, Sfx.thud(), player.global_position)
	if player == _player and _spectator == null:
		_spectator = Spectator.new()
		_spectator.name = "Spectator"
		add_child(_spectator)
		if _hud != null:
			_hud.bind_spectator(_spectator)


func _end_round_if_all_dead() -> void:
	if not _round.is_playing():
		return
	for player in get_players():
		if not player.is_dead:
			return
	_round.finish(RoundManager.EndReason.ALL_DEAD)


## Override: the ASCII rows of the level, all the same length.
func _get_layout() -> PackedStringArray:
	return PackedStringArray()


## Override: what a step sounds like on the floor at `point`.
func _step_sound_at(_point: Vector3) -> AudioStream:
	return Sfx.footstep()


## The scene-specific controllers need a round and the generated doors.
func _setup_site() -> void:
	pass


## Override: translation key for the sign over outside doors ("" for none).
func _get_sign_key() -> String:
	return ""


## Override: decor entries, see Greybox01Decor for the format.
func _get_decor() -> Array[Array]:
	return []


## Override: kinds of bulky loot that can appear at B spawns.
func _get_bulky_pool() -> Array[ItemData]:
	return []


## Override: kinds of loot that can appear at item spawns.
func _get_item_pool() -> Array[ItemData]:
	return []


func _is_layout_valid() -> bool:
	if _rows.is_empty():
		push_error("Greybox layout is empty.")
		return false
	var width := _rows[0].length()
	for row in _rows.size():
		if _rows[row].length() != width:
			push_error("Layout row %d has length %d, expected %d." % [row, _rows[row].length(), width])
			return false
	return true


func _create_materials() -> void:
	_style = SiteStyle.for_site(get_site())
	_wall_material = IndustrialGraphics.surface(_style.wall, SiteStyle.WALL_TILE_M, _style.wall_tint, true)
	if _style.floor.is_empty():
		_floor_material = _make_textured_material(FLOOR_TEXTURE, FLOOR_TILE_M, Color.WHITE)
	else:
		_floor_material = IndustrialGraphics.surface(_style.floor, _style.floor_tile_m, _style.floor_tint, true)
	if _style.ceiling.is_empty():
		_ceiling_material = _make_textured_material(CEILING_TEXTURE, CEILING_TILE_M, Color(0.8, 0.8, 0.8))
	else:
		_ceiling_material = IndustrialGraphics.surface(_style.ceiling, SiteStyle.WALL_TILE_M, _style.ceiling_tint, true)
	if _style.facade.is_empty():
		_facade_material = _make_textured_material(PLASTER_TEXTURE, PLASTER_TILE_M, Color(0.85, 0.84, 0.78))
	else:
		_facade_material = IndustrialGraphics.surface(_style.facade, SiteStyle.WALL_TILE_M, _style.facade_tint, true)
		# One image covers the taller outside face, from the ground to the roof edge.
		_facade_material.uv1_scale.y = 1.0 / (WALL_HEIGHT + CEILING_THICKNESS)
	_ground_material = IndustrialGraphics.surface(GROUND_TEXTURE, GROUND_TILE_M, GROUND_TINT, true)
	_ground_material.normal_scale = GROUND_BUMP


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material


## World-space triplanar mapping: merged boxes of any size get the same texture
## scale, with no stretched UVs.
func _make_textured_material(asset_id: String, metres_per_tile: float, tint: Color) -> StandardMaterial3D:
	var base := TEXTURE_DIR + asset_id + "/" + asset_id + "_1K-JPG_"
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(base + "Color.jpg") as Texture2D
	material.normal_enabled = true
	material.normal_texture = load(base + "NormalGL.jpg") as Texture2D
	material.roughness_texture = load(base + "Roughness.jpg") as Texture2D
	# Floors and ceilings are mostly seen at a shallow angle.
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / metres_per_tile
	return material


func _build() -> void:
	var width := _rows[0].length()
	var depth := _rows.size()
	_depth = _compute_depth()
	var size := Vector3(width * CELL, 0.2, depth * CELL)
	_add_block(Vector3(size.x * 0.5, -0.1, size.z * 0.5), size, _ground_material)
	_add_boundary(width, depth)
	_add_moon()
	_build_slabs()
	for row in depth:
		for col in width:
			_build_cell(col, row, _rows[row][col])
	_build_van()


## Merges cells of the same kind into rectangles: along the row first, then down
## while whole rows match. Fewer boxes means fewer draw calls and shadow passes.
func _build_slabs() -> void:
	var covered: Dictionary[Vector2i, bool] = {}
	for row in _rows.size():
		for col in _rows[row].length():
			if covered.has(Vector2i(col, row)):
				continue
			var kind := _run_kind(_rows[row][col])
			var size := Vector2i.ONE
			while _is_slab_row(kind, Rect2i(col + size.x, row, 1, 1), covered):
				size.x += 1
			while _is_slab_row(kind, Rect2i(col, row + size.y, size.x, 1), covered):
				size.y += 1
			for z in size.y:
				for x in size.x:
					covered[Vector2i(col + x, row + z)] = true
			_add_slab(kind, Rect2(col, row, size.x, size.y))


func _is_slab_row(kind: RunKind, cells: Rect2i, covered: Dictionary[Vector2i, bool]) -> bool:
	for col in range(cells.position.x, cells.end.x):
		var cell := Vector2i(col, cells.position.y)
		if not _is_inside(cell) or covered.has(cell) or _run_kind(_rows[cell.y][cell.x]) != kind:
			return false
	return true


func _run_kind(cell: String) -> RunKind:
	if cell == "#":
		return RunKind.WALL
	if INDOOR_CHARS.contains(cell):
		return RunKind.INDOOR
	return RunKind.OUTDOOR


func _add_slab(kind: RunKind, cells: Rect2) -> void:
	var center := cells.get_center() * CELL
	var size := cells.size * CELL
	match kind:
		RunKind.WALL:
			# Up past the ceiling slab, or moonlight leaks in along the joint.
			_add_block(Vector3(center.x, (WALL_HEIGHT + CEILING_THICKNESS) * 0.5, center.y),
				Vector3(size.x, WALL_HEIGHT + CEILING_THICKNESS, size.y), _wall_material)
		RunKind.INDOOR:
			_add_block(Vector3(center.x, WALL_HEIGHT + CEILING_THICKNESS * 0.5, center.y),
				Vector3(size.x, CEILING_THICKNESS, size.y), _ceiling_material)
			_add_visual(Vector3(center.x, FLOOR_LIFT, center.y),
				Vector3(size.x, FLOOR_THICKNESS, size.y), _floor_material)
		RunKind.OUTDOOR:
			pass


func _build_cell(col: int, row: int, cell: String) -> void:
	var center := _cell_center(col, row)
	match cell:
		"D", "O":
			_add_door(col, row, cell == "O")
		"L":
			_add_ceiling_light(center)
		"i":
			_item_spawns.append(center + Vector3.UP * 0.5)
		"P":
			_player_spawns.append(center + Vector3.UP * 0.1)
		"V":
			_van_cells.append(center)
		"M":
			_monster_spawns.append(center + Vector3.UP * MONSTER_SPAWN_LIFT)
		"B":
			_bulky_spawns.append(center + Vector3.UP * BULKY_SPAWN_HEIGHT)


func _cell_center(col: int, row: int) -> Vector3:
	return Vector3((col + 0.5) * CELL, 0.0, (row + 0.5) * CELL)


func _is_wall(col: int, row: int) -> bool:
	if row < 0 or row >= _rows.size() or col < 0 or col >= _rows[row].length():
		return false
	return _rows[row][col] == "#"


func _add_door(col: int, row: int, starts_open: bool) -> void:
	var door := DOOR_SCENE.instantiate() as Door
	# Stable names give every peer the same node path for door RPCs.
	door.name = "Door_%d_%d" % [col, row]
	var x0 := col * CELL
	var z0 := row * CELL
	# A positive swing opens towards `ahead`; `behind` is the other side.
	var ahead: Vector2i
	var behind: Vector2i
	if _is_wall(col - 1, row) and _is_wall(col + 1, row):
		# Walls left and right: the panel lies along X and swings north.
		door.position = Vector3(x0 + 0.05, 0.0, z0 + 0.5 * CELL)
		ahead = Vector2i(col, row - 1)
		behind = Vector2i(col, row + 1)
	else:
		# Walls above and below: turn the panel to lie along Z; it swings east.
		door.position = Vector3(x0 + 0.5 * CELL, 0.0, z0 + 0.05)
		door.rotation.y = -PI * 0.5
		ahead = Vector2i(col + 1, row)
		behind = Vector2i(col - 1, row)
	# Doors open inwards: into the side deeper inside the building.
	var opens_ahead := get_cell_depth(ahead) >= get_cell_depth(behind)
	door.open_angle_deg = absf(door.open_angle_deg) * (1.0 if opens_ahead else -1.0)
	door.starts_open = starts_open
	door.leaf = _style.door
	door.leaf_tint = _style.door_tint
	door.frame_colour = _style.door_frame
	add_child(door)
	_doors.append(door)
	var lintel_height := WALL_HEIGHT + CEILING_THICKNESS - DOOR_HEIGHT
	_add_block(_cell_center(col, row) + Vector3.UP * (DOOR_HEIGHT + lintel_height * 0.5),
		Vector3(CELL, lintel_height, CELL), _wall_material)


func _add_ceiling_light(center: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = center + Vector3.UP * (WALL_HEIGHT - 0.3)
	light.light_color = _style.lamp
	light.light_energy = 0.6
	light.omni_range = 6.0
	light.shadow_enabled = true
	add_child(light)
	light.add_to_group(MannequinSight.LIGHT_GROUP)
	_flicker.add_light(light, _add_fitting(center))


## Returns the tubes' material: one per fitting, so it dims with its own light.
func _add_fitting(center: Vector3) -> StandardMaterial3D:
	var tube := IndustrialGraphics.material(_style.lamp, LightFlicker.FITTING_GLOW)
	var under := center + Vector3.UP * (WALL_HEIGHT - FITTING_SIZE.y)
	var parts: Array[MeshInstance3D] = [IndustrialGraphics.box(self, under + Vector3.UP * FITTING_SIZE.y * 0.5,
		FITTING_SIZE, IndustrialGraphics.material(Color(0.5, 0.5, 0.47)))]
	for side: float in [-1.0, 1.0]:
		parts.append(IndustrialGraphics.box(self, under + Vector3(0.0, -TUBE_SIZE.y * 0.5, side * TUBE_GAP), TUBE_SIZE, tube))
	for part in parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tube


func _add_moon() -> void:
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	moon.light_color = Color(0.60, 0.67, 0.80)
	moon.light_energy = 0.24
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = MOON_SHADOW_DISTANCE
	add_child(moon)


func _build_van() -> void:
	if _van_cells.is_empty():
		return
	var center := Vector3.ZERO
	for cell in _van_cells:
		center += cell
	center /= _van_cells.size()
	_van = VAN_SCENE.instantiate() as Van
	_van.name = "Van"
	# The truck model stands on the ground at the centre of the V cells.
	_van.position = center
	# Inside Geometry so the navigation mesh routes around it.
	_geometry.add_child(_van)


func _add_boundary(width: int, depth: int) -> void:
	var size_x := width * CELL
	var size_z := depth * CELL
	var half_height := BOUNDARY_HEIGHT * 0.5
	_add_collider(Vector3(size_x * 0.5, half_height, -0.5), Vector3(size_x, BOUNDARY_HEIGHT, 1.0))
	_add_collider(Vector3(size_x * 0.5, half_height, size_z + 0.5), Vector3(size_x, BOUNDARY_HEIGHT, 1.0))
	_add_collider(Vector3(-0.5, half_height, size_z * 0.5), Vector3(1.0, BOUNDARY_HEIGHT, size_z))
	_add_collider(Vector3(size_x + 0.5, half_height, size_z * 0.5), Vector3(1.0, BOUNDARY_HEIGHT, size_z))


func _add_block(center: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var body := _add_collider(center, size)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)


## Mesh only, no collision (e.g. the indoor floor layer).
func _add_visual(center: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.position = center
	# Nothing lies below the floor to receive its shadow.
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geometry.add_child(mesh_instance)


func _add_collider(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	_geometry.add_child(body)
	return body


## The round node exists on every peer with the same path, so its RPCs reach
## everyone. The van follows the round: it only accepts loot while it runs.
func _setup_round() -> void:
	_round = RoundManager.new()
	_round.name = "Round"
	add_child(_round)
	_round.round_started.connect(_on_round_started)
	_round.round_ended.connect(_on_round_ended)
	_round.collected_changed.connect(_on_collected_changed)
	_round.work_order_fulfilled.connect(_on_work_order_fulfilled)
	_trip = TripController.new()
	_trip.name = "Trip"
	add_child(_trip)
	_trip.setup(self, _van, _round)
	_supplies = ShiftSupplies.new()
	_supplies.name = "Supplies"
	_supplies.round_manager = _round
	add_child(_supplies)
	combat = ShiftCombat.new()
	combat.name = "Combat"
	combat.round_manager = _round
	add_child(combat)
	_work_order = ShiftWorkOrder.new()
	_work_order.name = "WorkOrder"
	_work_order.site = get_site()
	_work_order.round_manager = _round
	add_child(_work_order)
	var recorder := ShiftRecorder.new()
	recorder.name = "Recorder"
	recorder.site = get_site()
	recorder.round_manager = _round
	add_child(recorder)
	if _van != null:
		_dispatch = ShiftDispatch.new()
		_dispatch.name = "Dispatch"
		_dispatch.van = _van
		_dispatch.round_manager = _round
		_dispatch.site = get_site()
		add_child(_dispatch)
		_setup_survey()
	_trolley_site = get_node_or_null(^"TrolleySite") as Marker3D
	_flicker.round_manager = _round
	_acoustics.round_manager = _round
	if _van != null and multiplayer.is_server():
		_van.item_deposited.connect(_on_item_deposited)


func _setup_survey() -> void:
	var decor: Array[Rect2] = []
	for footprint in _decor_footprints:
		decor.append(footprint["rect"])
	_survey = ShiftSurvey.new()
	_survey.name = "Survey"
	_survey.round_manager = _round
	_survey.van = _van
	_survey.rows = _rows
	_survey.handoff_point = _dispatch.handoff_point()
	_survey.posts = SurveyLayout.find(_rows, _depth, get_reserved_cells(), decor, _get_survey_blocked())
	add_child(_survey)


## Floor areas (x, z) survey posts must keep clear of, such as moving machinery.
func _get_survey_blocked() -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	var trolley := get_node_or_null(^"TrolleySite") as Marker3D
	if trolley != null:
		# The trolley runs the length of the central corridor.
		blocked.append(Rect2(trolley.position.x - 2.0, 0.0, 4.0, float(_rows.size())))
	return blocked


## Items live under "Items". The host spawns them; the spawner builds the same
## item on every client from a small dictionary (index, kind, position).
func _setup_item_spawning() -> void:
	_items_root = Node3D.new()
	_items_root.name = "Items"
	add_child(_items_root)
	_item_spawner = MultiplayerSpawner.new()
	_item_spawner.name = "ItemSpawner"
	add_child(_item_spawner)
	_item_spawner.spawn_path = _item_spawner.get_path_to(_items_root)
	_item_spawner.spawn_function = _create_item
	_items_root.child_entered_tree.connect(_on_item_entered)
	_items_root.child_exiting_tree.connect(_on_item_exiting)


## Put each player's identity and spawn point in the spawn message before sync.
func _setup_player_spawning() -> void:
	_players_root = Node3D.new()
	_players_root.name = "Players"
	add_child(_players_root)
	_player_spawner = MultiplayerSpawner.new()
	_player_spawner.name = "PlayerSpawner"
	add_child(_player_spawner)
	_player_spawner.spawn_path = _player_spawner.get_path_to(_players_root)
	_player_spawner.spawn_function = _create_player
	_players_root.child_entered_tree.connect(_on_player_entered)


func _on_all_players_loaded() -> void:
	if not multiplayer.is_server():
		return
	if Net.in_game and not Net.has_shift_crew():
		Net.return_to_menu.call_deferred("ROUND_REASON_CREW_SHORT")
		return
	var total_value := _spawn_all_items()
	var daily_quota := _quota_for(total_value)
	Net.begin_contract_shift(daily_quota)
	if Net.contract.is_active():
		daily_quota = mini(daily_quota, Net.contract.target - Net.contract.banked)
		daily_quota = maxi(daily_quota, 0)
	_spawn_supply_delivery()
	_spawn_all_players()
	_spawn_monsters()
	_round.start(daily_quota)
	_trip.begin_arrival()


func _spawn_supply_delivery() -> void:
	if not multiplayer.is_server() or _van == null or Net.contract.available.is_empty():
		return
	var delivery := _van.approach_point()
	_supplies.show_delivery.rpc(_supplies.to_local(delivery))
	for supply: int in DELIVERED_GEAR:
		for index in Net.contract.available_count(supply):
			var offset := DELIVERY_OFFSETS[supply] + Vector3.RIGHT * (DELIVERY_SLOT_SPACING * index)
			_item_spawner.spawn({"supply": supply, "slot": index, "position": to_local(delivery + offset)})


func _supply_name(supply: int, index: int) -> NodePath:
	return NodePath("Supply_%d_%d" % [supply, index])


func _quota_for(total_value: int) -> int:
	var ratio := GameConfig.SOLO_QUOTA_RATIO if Net.is_solo else GameConfig.QUOTA_RATIO
	var steps := roundi(total_value * ratio / GameConfig.QUOTA_STEP)
	return maxi(steps, 1) * GameConfig.QUOTA_STEP


## Host only. Returns the total value of the spawned loot.
func _spawn_all_items() -> int:
	if not multiplayer.is_server():
		return 0
	var pool := _get_item_pool()
	if pool.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	var spawn_seed := item_seed if item_seed != 0 else Net.layout_seed
	if spawn_seed == 0:
		rng.randomize()
	else:
		rng.seed = spawn_seed
	var total_value := 0
	for index in _item_spawns.size():
		var kind := rng.randi_range(0, pool.size() - 1)
		total_value += pool[kind].value
		_item_spawner.spawn({
			"index": index,
			"kind": kind,
			"position": _item_spawns[index],
		})
	total_value += _spawn_bulky_items(rng)
	return total_value


## Bulky loot comes after the normal loot, so item names stay the same on every peer.
func _spawn_bulky_items(rng: RandomNumberGenerator) -> int:
	var pool := _get_bulky_pool()
	if pool.is_empty():
		return 0
	var total_value := 0
	for offset in _bulky_spawns.size():
		var kind := rng.randi_range(0, pool.size() - 1)
		total_value += pool[kind].value
		_item_spawner.spawn({
			"index": _item_spawns.size() + offset,
			"kind": kind,
			"bulky": true,
			"position": _bulky_spawns[offset],
		})
	return total_value


func _create_item(spawn_data: Variant) -> Node:
	var info: Dictionary = spawn_data
	var item := ITEM_SCENE.instantiate() as Item
	item.position = info["position"]
	var supply: int = info.get("supply", ShiftContract.Supply.NONE)
	if DELIVERED_GEAR.has(supply):
		var slot: int = info["slot"]
		item.name = String(_supply_name(supply, slot))
		item.data = DELIVERED_GEAR[supply]
		if item.data.melee:
			item.rotation.z = PI * 0.5
		return item
	var index: int = info["index"]
	var kind: int = info["kind"]
	var bulky: bool = info.get("bulky", false)
	var pool := _get_bulky_pool() if bulky else _get_item_pool()
	item.name = "Item_%d" % index
	item.data = pool[clampi(kind, 0, pool.size() - 1)]
	item.work_order_target = Net.in_game and ShiftWorkOrder.accepts(get_site(), item.data)
	return item


func _on_item_entered(node: Node) -> void:
	var item := node as Item
	if item != null:
		_items.append(item)


func _on_item_exiting(node: Node) -> void:
	var item := node as Item
	if item != null:
		_items.erase(item)


func _on_item_deposited(item: Item, _peer_id: int) -> void:
	if (not multiplayer.is_server() or not _round.is_playing() or item.is_queued_for_deletion()
			or item.carried_by_monster or not item.data.is_loot()):
		return
	_round.add_collected(item.data.value)
	_work_order.record_deposit(item)
	if _dispatch != null:
		_dispatch.note_deposit()
	if pump_report != null:
		pump_report.note_deposit(item)
	item.consume()


func _on_work_order_fulfilled() -> void:
	for item in _items:
		item.hide_work_order_tag()


func deposit_for_boarding(player: Player) -> void:
	if not multiplayer.is_server() or player.held_item == null:
		return
	_on_item_deposited(player.held_item, player.get_peer_id())


func _on_round_started(_duration_sec: float, _quota: int) -> void:
	if _van != null:
		_van.accepting = true
		_van.play_horn()
	for monster in get_monsters():
		monster.hunting = true
	if _trolley != null:
		_trolley.activate()


func _on_round_ended(_success: bool, _collected: int, _quota: int) -> void:
	if _van != null:
		_van.accepting = false
		_van.play_horn()
	for monster in get_monsters():
		monster.hunting = false
	if _trolley != null:
		_trolley.deactivate()


func _spawn_all_players() -> void:
	if not multiplayer.is_server():
		return
	if _player_spawns.size() < GameConfig.MAX_PLAYERS:
		push_error("Layout needs %d player spawns (P)." % GameConfig.MAX_PLAYERS)
		return
	var peer_ids: Array[int] = []
	peer_ids.assign(Net.players.keys())
	peer_ids.sort()
	for index in peer_ids.size():
		var peer_id := peer_ids[index]
		_player_spawner.spawn({
			"peer_id": peer_id, "position": _player_spawns[index], "crew_slot": Net.get_crew_slot(peer_id),
			"mark": Net.marks.get(peer_id, 0),
		})


func _create_player(spawn_data: Variant) -> Node:
	var info: Dictionary = spawn_data
	var player := PLAYER_SCENE.instantiate() as Player
	var peer_id: int = info["peer_id"]
	player.name = str(peer_id)
	player.position = info["position"]
	player.crew_slot = info["crew_slot"]
	player.mark = info.get("mark", 0)
	player.set_multiplayer_authority(peer_id)
	return player


func _on_player_left(peer_id: int) -> void:
	_trip.remove_player(peer_id)
	for item in _items:
		if is_instance_valid(item) and item.holder_id == peer_id:
			item.force_release()
	var player := _players_root.get_node_or_null(str(peer_id))
	if player != null:
		player.queue_free()
	if Net.in_game and not Net.has_shift_crew():
		_round.finish(RoundManager.EndReason.CREW_SHORT)
		return
	if _round.is_playing():
		_end_round_if_all_dead()


func _on_player_entered(node: Node) -> void:
	var player := node as Player
	if player == null:
		return
	player.trip = _trip
	player.pump_water = water_cycle
	player.step_sound = _step_sound_at
	# The seat list may arrive before this player node does (on clients).
	if _trip != null:
		player.seat_index = _trip.seats.find(player.get_peer_id())
	if player.get_peer_id() != multiplayer.get_unique_id():
		return
	player.supply_use_requested.connect(_supplies.request_use)
	_player = player
	if _hud == null:
		_hud = HUD_SCENE.instantiate() as Hud
		add_child(_hud)
		_hud.play_again_requested.connect(restart_round)
	if player.is_node_ready():
		_bind_local_player(player)
	else:
		player.ready.connect(_bind_local_player.bind(player), CONNECT_ONE_SHOT)


func _bind_local_player(player: Player) -> void:
	_hud.bind_player(player)
	_hud.bind_round(_round)
	combat.swing_resolved.connect(_hud.show_mallet_result)
	if _dispatch != null:
		_hud.bind_dispatch(_dispatch)
	if _survey != null:
		_hud.bind_survey(_survey)
	if water_cycle != null:
		_hud.bind_pump_water(water_cycle)
	if pump_report != null:
		_hud.bind_pump_report(pump_report)
	_seating_pending = Net.is_loading_screen_shown()
	if not _seating_pending:
		return
	if player.seat_index >= 0 or _round.phase != RoundManager.Phase.WAITING:
		_hide_loading_on_next_physics_frame()
	else:
		get_tree().create_timer(SEATING_TIMEOUT_SEC).timeout.connect(_finish_seating)


func _hide_loading_on_next_physics_frame() -> void:
	# Signal connections are removed if the player leaves before this scene settles.
	if _seating_pending and not get_tree().physics_frame.is_connected(_finish_seating):
		get_tree().physics_frame.connect(_finish_seating, CONNECT_ONE_SHOT)


func _finish_seating() -> void:
	if _seating_pending:
		_seating_pending = false
		Net.hide_loading_screen()


## Host only: walkable areas for the monster, baked from the static geometry.
func _bake_navigation() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = NAV_AGENT_RADIUS
	mesh.agent_height = NAV_AGENT_HEIGHT
	mesh.agent_max_climb = NAV_MAX_CLIMB
	_navigation.navigation_mesh = mesh
	_navigation.bake_navigation_mesh(false)


func _setup_monster_spawning() -> void:
	_monsters_root = Node3D.new()
	_monsters_root.name = "Monsters"
	add_child(_monsters_root)
	_monster_spawner = MultiplayerSpawner.new()
	_monster_spawner.name = "MonsterSpawner"
	add_child(_monster_spawner)
	_monster_spawner.spawn_path = _monster_spawner.get_path_to(_monsters_root)
	_monster_spawner.spawn_function = _create_monster
	_monsters_root.child_entered_tree.connect(_on_monster_entered)


## Host only. One mannequin per M cell up to GameConfig.mannequin_count();
## bigger groups get more because one watcher can freeze a single mannequin.
## The spawner sends each one's spawn data so every peer builds it the same way.
func _spawn_monsters() -> void:
	if not multiplayer.is_server():
		return
	var players := 1 if Net.is_solo else Net.players.size()
	var count := mini(GameConfig.mannequin_count(players), _monster_spawns.size())
	for index in count:
		_monster_spawner.spawn(_monster_spawn_data(index))


## Where mannequin `index` starts. The first one may take a random decoy's
## place in the showroom (swap >= 0), so players cannot learn which is real.
func _monster_spawn_data(index: int) -> Dictionary:
	var data := {"index": index, "position": _monster_spawns[index], "turn": 0.0, "pose": 0, "swap": -1}
	var decoys := _decoys()
	if index > 0 or not shuffle_showroom or decoys.is_empty():
		return data
	var swap := randi_range(-1, decoys.size() - 1)
	if swap < 0:
		return data
	var decoy := decoys[swap]
	data["position"] = decoy.global_position + Vector3.UP * MONSTER_SPAWN_LIFT
	data["turn"] = decoy.rotation.y
	data["pose"] = (decoy.get_node(^"Figure") as MannequinBody).start_pose
	data["swap"] = swap
	return data


func _create_monster(spawn_data: Variant) -> Node:
	var info: Dictionary = spawn_data
	var index: int = info["index"]
	var swap: int = info["swap"]
	var start: Vector3 = info["position"]
	var turn: float = info["turn"]
	var pose: int = info["pose"]
	var monster := MONSTER_SCENE.instantiate() as Mannequin
	monster.name = "Mannequin_%d" % index
	monster.position = start
	monster.rotation.y = turn
	monster.pose_index = pose
	monster.asleep_for = GameConfig.mannequin_wake_delay(index, Net.is_solo)
	if Net.is_solo:
		monster.move_speed *= GameConfig.SOLO_MONSTER_SPEED_SCALE
	if multiplayer.is_server():
		monster.player_caught.connect(kill_player)
	if swap >= 0:
		_put_decoy_at_spawn(swap)
	return monster


## The swapped decoy stands where the real mannequin usually starts, in the
## real one's starting pose, so the showroom looks the same every round.
func _put_decoy_at_spawn(swap: int) -> void:
	var decoys := _decoys()
	if swap >= decoys.size():
		return
	var decoy := decoys[swap]
	var spot := _monster_spawns[0]
	decoy.global_position = Vector3(spot.x, decoy.global_position.y, spot.z)
	decoy.rotation.y = 0.0
	(decoy.get_node(^"Figure") as MannequinBody).set_pose(0)


## Showroom decoys in decor order (the same on every peer).
func _decoys() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(PropFactory.DECOY_GROUP):
		var decoy := node as Node3D
		if decoy != null and is_ancestor_of(decoy):
			result.append(decoy)
	return result


func _on_monster_entered(node: Node) -> void:
	var monster := node as Mannequin
	if monster != null:
		_monsters.append(monster)
		_flicker.monsters.append(monster)


func _setup_atmosphere() -> void:
	_flicker = LightFlicker.new()
	_flicker.name = "LightFlicker"
	add_child(_flicker)
	# Before anything that makes a sound: it tunes each 3D sound as it enters the tree.
	_acoustics = Acoustics.new()
	_acoustics.name = "Acoustics"
	_acoustics.level = self
	add_child(_acoustics)


func _on_collected_changed(collected: int, _quota: int) -> void:
	if _round.phase == RoundManager.Phase.ARRIVING:
		_setup_trolley_for_shift()
		_hide_loading_on_next_physics_frame()
	if collected > 0 and _van != null:
		_van.play_deposit()


func _setup_trolley_for_shift() -> void:
	if _trolley_site == null or _trolley != null or not Net.contract.is_active():
		return
	# Create the same path on all peers during arrival, before any active state can arrive.
	_trolley = TROLLEY_SCENE.instantiate() as InventoryTrolley
	_trolley.name = "InventoryTrolley"
	_trolley.position = _trolley_site.position
	_trolley.round_manager = _round
	_trolley.player_hit.connect(kill_player)
	add_child(_trolley)
	if multiplayer.is_server():
		_work_order.bind_trolley(_trolley)


func _is_inside(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < _rows.size() and cell.x >= 0 and cell.x < _rows[cell.y].length()


func _place_decor() -> void:
	var decor_root := Node3D.new()
	decor_root.name = "Decor"
	_geometry.add_child(decor_root)
	for entry: Array in _get_decor() + _style.lot:
		var id: String = entry[0]
		var x: float = entry[1]
		var z: float = entry[2]
		var turn: float = entry[3]
		var lift: float = entry[4] if entry.size() > 4 else 0.0
		var pose: int = entry[5] if entry.size() > 5 else 0
		var prop := PropFactory.create(id, pose)
		prop.position = Vector3(x, lift, z)
		prop.rotation.y = deg_to_rad(turn)
		decor_root.add_child(prop)
		if is_zero_approx(lift):
			_decor_footprints.append({"id": id, "rect": _footprint(id, Vector2(x, z), turn)})


## Floor area covered by a prop after turning it.
func _footprint(id: String, centre: Vector2, turn_deg: float) -> Rect2:
	var size := PropFactory.size_of(id)
	var angle := deg_to_rad(turn_deg)
	var width := absf(size.x * cos(angle)) + absf(size.z * sin(angle))
	var depth := absf(size.x * sin(angle)) + absf(size.z * cos(angle))
	return Rect2(centre - Vector2(width, depth) * 0.5, Vector2(width, depth))


## Breadth-first walk from every outdoor cell through floors and doorways.
func _compute_depth() -> Dictionary[Vector2i, int]:
	var depth: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for row in _rows.size():
		for col in _rows[row].length():
			if OUTDOOR_CHARS.contains(_rows[row][col]):
				var cell := Vector2i(col, row)
				depth[cell] = 0
				queue.append(cell)
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + offset
			if depth.has(next) or not _is_inside(next) or _is_wall(next.x, next.y):
				continue
			depth[next] = depth[cell] + 1
			queue.append(next)
	return depth


## Facade, sidewalk, entrance canopy and the fence around the lot.
func _build_exterior() -> void:
	var plaster := _make_textured_material(PLASTER_TEXTURE, PLASTER_TILE_M, Color.WHITE)
	var exterior := ExteriorBuilder.new(_rows, _geometry, WALL_HEIGHT + CEILING_THICKNESS, OUTDOOR_CHARS, plaster, _facade_material)
	exterior.build(_get_sign_key())
	for light in exterior.lights:
		_register_light(light)
	var rain := Rain.new()
	rain.name = "Rain"
	rain.rows = _rows
	rain.outdoor_chars = OUTDOOR_CHARS
	rain.van = _van
	add_child(rain)


## Last, so it can keep clear of whatever the site hung on its walls.
func _add_dressing() -> void:
	var dressing := SiteDressing.new()
	dressing.name = "Dressing"
	dressing.rows = _rows
	dressing.style = _style
	dressing.blocked = _get_survey_blocked()
	if _survey != null:
		for post in _survey.posts:
			dressing.blocked.append(Rect2(Vector2(post.cell), Vector2.ONE))
	add_child(dressing)
	var world := get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if world != null:
		world.environment = world.environment.duplicate() as Environment
		world.environment.volumetric_fog_albedo = _style.haze
		world.environment.ambient_light_energy = _style.ambient


## Lamps among the decor (street lamps) flicker and freeze the mannequin like ceiling lights.
func _register_decor_lights() -> void:
	var decor := _geometry.get_node_or_null(^"Decor")
	if decor == null:
		return
	for node in decor.find_children("*", "Light3D", true, false):
		_register_light(node as Light3D)


func _register_light(light: Light3D) -> void:
	light.add_to_group(MannequinSight.LIGHT_GROUP)
	_flicker.add_light(light)
