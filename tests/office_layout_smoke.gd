extends Node
## Checks every authored combination, then walks the geometry of ten seeded layouts.

const LEVEL: PackedScene = preload("res://levels/greybox_01/greybox_01.tscn")
const SEEDS: int = 100
const WORLD_LAYOUTS: int = 10
const GRID_STEP: float = 0.25
const WALK_HEIGHT: float = 0.92
const PATH_TOLERANCE: float = 0.75
const LOAD_TEST_TIMEOUT_SEC: float = 4.0
const PEER_TIMEOUT_SEC: float = 30.0
const NAV_SYNC_TIMEOUT_SEC: float = 1.5
const SHUTDOWN_FRAMES: int = 30

var _failures: int = 0


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		var runner := Node.new()
		runner.name = "LayoutSmokeRunner"
		runner.set_script(get_script())
		get_tree().root.add_child.call_deferred(runner)
		return
	var role := ""
	var seed_value := 0
	var port := 17801
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--layout-role="):
			role = arg.get_slice("=", 1)
		elif arg.begins_with("--layout-seed="):
			seed_value = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--layout-port="):
			port = arg.get_slice("=", 1).to_int()
	if role.is_empty():
		_check_layouts()
		await _check_worlds()
		await _check_industrial_routes()
		await _check_timeout()
	else:
		await _check_replay_with_peer(role == "host", seed_value, port)
	print("OFFICE LAYOUT SMOKE: %s (%d failed)" % ["OK" if _failures == 0 else "FAILED", _failures])
	Net.leave()
	get_tree().unload_current_scene()
	for _frame in SHUTDOWN_FRAMES:
		await get_tree().process_frame
	get_tree().quit(0 if _failures == 0 else 1)


func _check_layouts() -> void:
	var distinct: Dictionary[String, bool] = {}
	var healthy := true
	for seed_value in range(1, SEEDS + 1):
		var modules := OfficeLayout.choose(seed_value)
		var rows := OfficeLayout.assemble(modules)
		healthy = healthy and not modules.is_empty() and OfficeLayout.is_playable(rows)
		healthy = healthy and OfficeLayout.choose(seed_value) == modules
		healthy = healthy and OfficeLayout.choose(seed_value, modules) != modules
		distinct[OfficeLayout.fingerprint(rows)] = true
	_check(healthy and distinct.size() >= WORLD_LAYOUTS, "%d seeds connect every room and preserve loot counts (%d layouts)" % [SEEDS, distinct.size()])
	var all_combinations := true
	var combinations := 0
	for west in OfficeLayout.DOOR_OPTIONS[0].size():
		for east in OfficeLayout.DOOR_OPTIONS[1].size():
			for reception in OfficeLayout.DOOR_OPTIONS[2].size():
				for shortcut in OfficeLayout.SHORTCUTS.size():
					for opened in 2:
						var plan := PackedInt32Array([west, east, reception, shortcut, opened])
						all_combinations = all_combinations and OfficeLayout.is_playable(OfficeLayout.assemble(plan))
						combinations += 1
	_check(all_combinations, "all %d authored combinations have a graph route back to the truck" % combinations)
	_check(OfficeLayout.assemble(PackedInt32Array([99, 0, 0, 0, 0])).is_empty(), "unknown module IDs are rejected")
	_check(OfficeLayout.is_playable(OfficeLayout.assemble(PackedInt32Array())), "static fallback remains playable")


func _check_worlds() -> void:
	var tested: Dictionary[String, bool] = {}
	Net.players[1] = "Layout tester"
	for seed_value in range(1, SEEDS + 1):
		var plan := OfficeLayout.choose(seed_value)
		var rows := OfficeLayout.assemble(plan)
		var code := OfficeLayout.fingerprint(rows)
		if tested.has(code):
			continue
		tested[code] = true
		Net.layout_rows = rows
		Net._loaded_peers.clear()
		var level := LEVEL.instantiate() as GreyboxLevel
		var started_at := Time.get_ticks_msec()
		add_child(level)
		print("WORLD LAYOUT seed=%d code=%s build_ms=%d" % [seed_value, code.left(12), Time.get_ticks_msec() - started_at])
		await _check_world(level, plan, code)
		level.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		if tested.size() == WORLD_LAYOUTS:
			break
	Net.leave()
	_check(tested.size() == WORLD_LAYOUTS, "built %d distinct office layouts" % WORLD_LAYOUTS)


func _check_world(level: GreyboxLevel, plan: PackedInt32Array, code: String) -> void:
	var trip := level.get_trip()
	trip.motion_tween.kill()
	trip.van.position = trip.parked_position
	trip.van.rotation.y = 0.0
	var shortcut := OfficeLayout.SHORTCUTS[plan[-2]]
	var door := level.get_node_or_null(NodePath("Door_%d_%d" % [shortcut.x, shortcut.y])) as Door
	_check(level.get_layout_fingerprint() == code and door != null and door.is_open == (plan[-1] == 1),
		"%s builds the exact layout and opening state" % code.left(12))
	for entrance in level.get_doors():
		if not entrance.is_open:
			entrance.open_by_host()
			entrance._tween.custom_step(entrance.swing_time + 0.05)
	for _frame in 3:
		await get_tree().physics_frame
	var truck := trip.van.approach_point()
	var targets: Array[Vector3] = []
	targets.append_array(level.get_item_spawns())
	targets.append_array(level.get_bulky_spawns())
	var monster := level.get_monster()
	if monster != null:
		targets.append(monster.global_position)
	var start := level.get_player_spawns()[0]
	var nav_map := level.get_world_3d().navigation_map
	var deadline := Time.get_ticks_msec() + int(NAV_SYNC_TIMEOUT_SEC * 1000.0)
	while NavigationServer3D.map_get_path(nav_map, start, targets[0], true).is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	_check(_has_navigation(level, start, targets),
		"%s has navmesh routes from the yard to loot and the mannequin" % code.left(12))
	_check(_has_carry_route(level, truck), "%s allows a full-size player capsule through opened doors with bulky loot" % code.left(12))
	_check_survey(level, start, code.left(12))


func _check_industrial_routes() -> void:
	_check_variant_seeds()
	for site: ShiftSites.Site in [ShiftSites.Site.WAREHOUSE, ShiftSites.Site.MILL, ShiftSites.Site.PUMP,
			ShiftSites.Site.SCRAP, ShiftSites.Site.SUBSTATION, ShiftSites.Site.COLD_STORAGE]:
		for variant in ShiftSites.variant_count(site):
			await _check_industrial_site(site, variant)
	Net.leave()


## Every seed maps to a valid variant whose layout differs from the others.
func _check_variant_seeds() -> void:
	var healthy := true
	for site: ShiftSites.Site in ShiftSites.FINAL_SITES:
		var codes: Dictionary[int, String] = {}
		for seed_value in range(1, SEEDS + 1):
			var variant := ShiftSites.variant_for(site, seed_value)
			var rows := ShiftSites.rows_for(site, ShiftSites.variant_modules(site, variant))
			healthy = healthy and not rows.is_empty() and not tr(ShiftSites.variant_key(site, variant)).is_empty()
			codes[variant] = ShiftSites.fingerprint(site, rows)
		healthy = healthy and codes.size() == ShiftSites.variant_count(site) and codes[0] != codes[1]
	healthy = healthy and ShiftSites.rows_for(ShiftSites.Site.PUMP, PackedInt32Array([0])).is_empty()
	healthy = healthy and ShiftSites.rows_for(ShiftSites.Site.PUMP, PackedInt32Array([7])).is_empty()
	_check(healthy, "%d seeds per final site give known variants with distinct fingerprints" % SEEDS)


func _check_industrial_site(site: ShiftSites.Site, variant: int) -> void:
	var label := "site %d variant %d" % [site, variant]
	var scene := load(ShiftSites.SCENES[site]) as PackedScene
	var level := scene.instantiate() as GreyboxLevel
	level.variant = variant
	Net.players[1] = "Route tester"
	Net._loaded_peers.clear()
	add_child(level)
	var trip := level.get_trip()
	trip.motion_tween.kill()
	trip.van.position = trip.parked_position
	trip.van.rotation.y = 0.0
	var entrance := level.get_node(^"Door_16_20") as Door
	entrance.open_by_host()
	entrance._tween.custom_step(entrance.swing_time + 0.1)
	var targets: Array[Vector3] = []
	targets.append_array(level.get_item_spawns())
	targets.append_array(level.get_bulky_spawns())
	var counts := ShiftSites.loot_counts(ShiftSites.rows_for(site, ShiftSites.variant_modules(site, variant)))
	# The moved truck and the opened door reach the physics world a frame later.
	for _frame in 3:
		await get_tree().physics_frame
	var truck := trip.van.approach_point()
	var deadline := Time.get_ticks_msec() + int(NAV_SYNC_TIMEOUT_SEC * 1000.0)
	while NavigationServer3D.map_get_path(level.get_world_3d().navigation_map, truck, targets[0], true).is_empty() 			and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	_check(targets.size() == counts.x + counts.y and targets.size() >= 17 and _has_navigation(level, truck, targets),
		"%s connects the van to all %d loot points" % [label, targets.size()])
	_check(_has_carry_route(level, truck), "%s has a full-size carry route with shortcut gates closed" % label)
	_check_survey(level, truck, label)
	if level is ScrapYardLevel:
		var plate := ScrapYardLevel.METAL_ZONES[0].get_center()
		_check(level._step_sound_at(Vector3(plate.x, 0, plate.y)) == Sfx.step_metal()
			and level._step_sound_at(truck) == Sfx.footstep(), "%s: steel plates ring under a step, the yard does not" % label)
	level.queue_free()
	# The next site bakes into the same world, so wait until these bodies are gone.
	await level.tree_exited
	await get_tree().physics_frame
	await get_tree().physics_frame


## Posts hang on a wall beside reachable floor, clear of decor, with the exit arrow along the way out.
func _check_survey(level: GreyboxLevel, start: Vector3, label: String) -> void:
	var survey := level.get_survey()
	var posts := survey.posts
	var placed := posts.size() == SurveyLayout.BAND_KEYS.size()
	var reachable: Array[Vector3] = []
	var keys: Dictionary[String, bool] = {}
	for post in posts:
		var cell := post.cell
		keys[post.zone_key] = true
		reachable.append(Vector3(cell.x + 0.5, 0.0, cell.y + 0.5))
		placed = placed and SurveyLayout.POST_CHARS.contains(level.get_layout_char(cell))
		placed = placed and level.get_layout_char(cell + post.wall) == "#"
		for footprint in level.get_decor_footprints():
			var rect: Rect2 = footprint["rect"]
			placed = placed and not rect.intersects(Rect2(Vector2(cell), Vector2.ONE))
		var outward := false
		for side in SurveyLayout.WALL_SIDES:
			var depth := level.get_cell_depth(cell + side)
			outward = outward or (depth >= 0 and depth < level.get_cell_depth(cell) and Vector2(side).dot(post.exit_direction) > 0.0)
		placed = placed and outward
		print("  SURVEY %s %s cell=%s wall=%s depth=%d exit=%s" % [label, post.zone_key, cell, post.wall,
			level.get_cell_depth(cell), post.exit_direction])
	_check(placed and keys.size() == posts.size(), "%s has three wall-mounted survey posts with exit arrows" % label)
	_check(_has_navigation(level, start, reachable), "%s survey posts are reachable on foot" % label)


func _has_navigation(level: GreyboxLevel, start: Vector3, targets: Array[Vector3]) -> bool:
	var map := level.get_world_3d().navigation_map
	for target in targets:
		var path := NavigationServer3D.map_get_path(map, start, target, true)
		if path.is_empty() or Vector2(path[-1].x - target.x, path[-1].z - target.z).length() > PATH_TOLERANCE:
			print("  NAV BLOCKED ", target, " path_end=", path[-1] if not path.is_empty() else Vector3.INF,
				" projected=", NavigationServer3D.map_get_closest_point(map, target))
			return false
	return true


func _has_carry_route(level: GreyboxLevel, truck: Vector3) -> bool:
	var start := _grid_cell(truck)
	var goals: Array[Vector2i] = []
	for spot in level.get_bulky_spawns():
		goals.append(_grid_cell(spot))
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS
	var space := level.get_world_3d().direct_space_state
	query.transform = _grid_pose(start)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var limit := Vector2i(roundi(level.get_layout_width() / GRID_STEP), roundi(level.get_layout_depth() / GRID_STEP))
	var queue: Array[Vector2i] = [start]
	var visited: Dictionary[Vector2i, bool] = {start: true}
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		goals.erase(cell)
		if goals.is_empty():
			return true
		_add_open_steps(query, space, cell, limit, visited, queue)
	print("  CARRY BLOCKED ", goals)
	return false


func _add_open_steps(query: PhysicsShapeQueryParameters3D, space: PhysicsDirectSpaceState3D,
		cell: Vector2i, limit: Vector2i, visited: Dictionary[Vector2i, bool], queue: Array[Vector2i]) -> void:
	query.transform = _grid_pose(cell)
	for direction in OfficeLayout.NEIGHBORS:
		var next := cell + direction
		if visited.has(next) or next.x <= 0 or next.y <= 0 or next.x >= limit.x or next.y >= limit.y:
			continue
		query.motion = Vector3(direction.x, 0, direction.y) * GRID_STEP
		var result := space.cast_motion(query)
		if result[0] >= 1.0:
			visited[next] = true
			queue.append(next)


func _grid_cell(spot: Vector3) -> Vector2i:
	return Vector2i(roundi(spot.x / GRID_STEP), roundi(spot.z / GRID_STEP))


func _grid_pose(cell: Vector2i) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(cell.x * GRID_STEP, WALK_HEIGHT, cell.y * GRID_STEP))


func _check_timeout() -> void:
	Net.start_solo("Timeout tester")
	Net._mark_loaded(1, Net.layout_revision - 1, Net.layout_code)
	_check(Net._loaded_peers.is_empty() and Net._loading_level, "a stale load acknowledgement cannot begin the round")
	Net._on_level_load_timeout()
	var deadline := Time.get_ticks_msec() + int(LOAD_TEST_TIMEOUT_SEC * 1000.0)
	while Net.in_game and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await get_tree().process_frame
	var scene := get_tree().current_scene
	_check(not Net.in_game and scene != null and scene.scene_file_path == Net.MENU_SCENE_PATH,
		"timed-out load returns to the menu with no live round")


func _check_replay_with_peer(hosting: bool, seed_value: int, port: int) -> void:
	var error := Net.host("Layout Host", port) if hosting else Net.join("127.0.0.1", "Layout Client", port)
	_check(error == OK, "opens the replay connection")
	if error != OK:
		return
	if hosting:
		var ready := await _wait_for(Net.can_start_game)
		_check(ready, "exactly one client joined the host")
		if not ready:
			return
		Net._broadcast_begin_game(seed_value)
	var arrived := await _wait_for(func() -> bool:
		var level := get_tree().current_scene as GreyboxLevel
		return level != null and level.get_round().is_playing())
	_check(arrived and Net.players.size() == GameConfig.MIN_PLAYERS, "both players loaded and left the truck")
	if not arrived:
		return
	var map := get_tree().current_scene as GreyboxLevel
	var plan := OfficeLayout.choose(seed_value)
	var code := OfficeLayout.fingerprint(OfficeLayout.assemble(plan))
	var shortcut := OfficeLayout.SHORTCUTS[plan[-2]]
	var door := map.get_node_or_null(NodePath("Door_%d_%d" % [shortcut.x, shortcut.y])) as Door
	_check(Net.layout_seed == seed_value and map.get_layout_fingerprint() == code and door != null
		and door.is_open == (plan[-1] == 1) and map.get_items().size() == OfficeLayout.REGULAR_COUNT + OfficeLayout.BULKY_COUNT,
		"seed %d reproduces %s with the same door and loot" % [seed_value, code.left(12)])
	var round_manager := map.get_round()
	if hosting:
		await get_tree().create_timer(0.75).timeout
		round_manager.add_collected(round_manager.quota)
		round_manager.finish(RoundManager.EndReason.TIME_UP, 1)
	var ended := await _wait_for(func() -> bool: return round_manager.phase == RoundManager.Phase.ENDED)
	_check(ended and round_manager.success and Net.contract.banked == round_manager.quota, "both peers receive the same successful result")
	if hosting:
		await get_tree().create_timer(1.0).timeout
		Net.return_to_menu()
	var at_menu := await _wait_for(func() -> bool:
		var scene := get_tree().current_scene
		return not Net.is_online() and scene != null and scene.scene_file_path == Net.MENU_SCENE_PATH)
	_check(at_menu, "host closing returns both peers to the menu")


func _wait_for(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + int(PEER_TIMEOUT_SEC * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var done: bool = condition.call()
		if done:
			return true
		await get_tree().process_frame
	return false


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		print("  FAIL  ", label)
