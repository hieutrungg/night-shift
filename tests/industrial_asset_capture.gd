extends Node3D
## Windowed Forward+ capture of the models actually used by the two industrial sites.
## godot --path . --resolution 1280x900 res://tests/industrial_asset_capture.tscn -- --out=C:/path

const KIT: String = "res://assets/models/kenney_factory_kit/"
const POLY: String = "res://assets/models/poly_google_sewing/sewing-machine.glb"
const IMPORTS: PackedStringArray = [
	"box-small", "box-wide", "box-large", "box-long", "scanner-low", "conveyor-bars-stripe-high",
	"screen-panel-small", "machine-bed", "machine-window", "cog-b", "pipe-large-valve",
]
const LOOT: PackedStringArray = [
	"barcode_reader", "bench_scale", "spare_parts", "freight_crate",
	"sewing_guide", "sewing_drive", "bobbin_case", "fabric_carton",
]

var _out: String = ""
var _dispatch_only: bool = false
var _pump_only: bool = false
var _scrap_only: bool = false
var _substation_only: bool = false
var _cold_only: bool = false
var _crew_only: bool = false
var _studio: Node3D
var _camera: Camera3D
var _failures: int = 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--dispatch":
			_dispatch_only = true
		elif arg == "--pump":
			_pump_only = true
		elif arg == "--scrap":
			_scrap_only = true
		elif arg == "--substation":
			_substation_only = true
		elif arg == "--cold":
			_cold_only = true
		elif arg == "--crew":
			_crew_only = true
	if _out.is_empty() or DirAccess.make_dir_recursive_absolute(_out) != OK:
		push_error("Provide a writable --out directory.")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	TranslationServer.set_locale("vi")
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if _crew_only:
		await _capture_crew()
	elif _pump_only:
		await _capture_pump()
	elif _scrap_only:
		await _capture_scrap()
	elif _substation_only:
		await _capture_substation()
	elif _cold_only:
		await _capture_cold_storage()
	elif _dispatch_only:
		await _capture_dispatch()
	else:
		await _capture()
	get_tree().quit(0 if _failures == 0 else 1)


func _capture_crew() -> void:
	_build_studio()
	var lineup := Node3D.new()
	_studio.add_child(lineup)
	for index in WorkerBody.CREW_COLORS.size():
		var worker := WorkerBody.new()
		worker.position.x = (1.5 - float(index)) * 0.93
		worker.rotation.y = (1.5 - float(index)) * -0.09
		lineup.add_child(worker)
		worker.set_crew(index)
		worker.pose(1.0, 0.0, false, false, false, false, 0.0)
	_camera.position = Vector3(0, 1.48, -6)
	_camera.look_at(Vector3(0, 0.92, 0))
	_camera.size = 2.72
	await _save_when_drawn("doi_thu_don")
	lineup.queue_free()
	await get_tree().process_frame
	await _shoot(WorkerBody.new(), "nhan_vien_mat_truoc", true)
	await _shoot(WorkerBody.new(), "nhan_vien_mat_sau")
	await _shoot(WorkerBody.new(), "mat_na_va_radio", true, true)
	_studio.queue_free()
	await get_tree().process_frame
	await _capture_crew_on_site()


func _capture_crew_on_site() -> void:
	var site := (load(ShiftSites.SCENES[ShiftSites.Site.PUMP]) as PackedScene).instantiate() as PumpStationLevel
	add_child(site)
	(site.get_node(^"Ambience") as AudioStreamPlayer).stop()
	var worker := WorkerBody.new()
	worker.position = Vector3(14.50, 0.0, 5.82)
	worker.rotation.y = -0.64
	site.add_child(worker)
	worker.set_crew(1)
	worker.pose(0.2, 1.50, false, false, false, false, -0.07)
	await _shoot_inside(site, Vector3(15.9, 1.44, 3.59), Vector3(14.05, 0.87, 6.13), "nhan_vien_trong_tram_bom")
	site.queue_free()
	for _frame in 3:
		await get_tree().process_frame


func _capture_pump() -> void:
	_build_studio()
	var valve_data := preload("res://features/items/data/pump_valve.tres")
	await _shoot(valve_data.instantiate_model(), "cum_van_tram_bom")
	_studio.queue_free()
	await get_tree().process_frame
	var scene := load(ShiftSites.SCENES[ShiftSites.Site.PUMP]) as PackedScene
	var pump := scene.instantiate() as PumpStationLevel
	add_child(pump)
	(pump.get_node(^"Ambience") as AudioStreamPlayer).stop()
	var manager := pump.get_round()
	manager.time_left = manager.duration_sec
	manager.phase = RoundManager.Phase.PLAYING
	pump.water_cycle.set_physics_process(false)
	pump.crawler.set_physics_process(false)
	var eye := Vector3(16.58, 1.66, 17.5)
	var view := Vector3(16.63, 1.37, 10.15)
	await _shoot_inside(pump, eye, view, "tram_bom_nuoc_thap")
	pump.water_cycle._set_phase(PumpWaterCycle.Phase.HIGH)
	pump.crawler.global_position = Vector3(16.7, 0.0, 11.2)
	pump.crawler.rotation.y = PI
	pump.crawler._set_phase(PipeCrawler.State.HUNTING, pump.crawler.transform, false)
	await _shoot_inside(pump, eye, view, "tram_bom_nuoc_cao")
	await _shoot_inside(pump, Vector3(16.0, 1.61, 13.17), Vector3(16.7, 0.42, 11.2), "bo_am_ong")
	await _shoot_inside(pump, Vector3(7.13, 1.71, 17.64), Vector3(7.0, 1.28, 10.2), "san_bao_tri")
	pump.queue_free()
	for _frame in 3:
		await get_tree().process_frame


func _capture_scrap() -> void:
	_build_studio()
	await _shoot(FloorListener.new(), "ke_nghe_san", true)
	var alert := FloorListener.new()
	alert.ready.connect(func() -> void:
		alert.phase = FloorListener.State.TURNING
		alert.phase_changed())
	await _shoot(alert, "ke_nghe_san_quay_dau", true)
	for loot: String in ["gear_cluster", "control_board", "copper_coil", "compactor_bale"]:
		var data := load("res://features/items/data/%s.tres" % loot) as ItemData
		await _shoot(data.instantiate_model(), loot)
	_studio.queue_free()
	await get_tree().process_frame
	var scene := load(ShiftSites.SCENES[ShiftSites.Site.SCRAP]) as PackedScene
	var scrap := scene.instantiate() as ScrapYardLevel
	add_child(scrap)
	(scrap.get_node(^"Ambience") as AudioStreamPlayer).stop()
	var manager := scrap.get_round()
	manager.time_left = manager.duration_sec
	manager.phase = RoundManager.Phase.PLAYING
	scrap.listener.set_physics_process(false)
	await _shoot_inside(scrap, Vector3(16.5, 1.66, 18.6), Vector3(16.0, 0.9, 9.0), "tram_phe_lieu_sanh")
	await _shoot_inside(scrap, Vector3(2.5, 1.66, 17.0), Vector3(2.6, 0.6, 8.0), "khe_cao_su_tay")
	await _shoot_inside(scrap, Vector3(30.5, 1.66, 18.4), Vector3(30.5, 1.0, 8.0), "hanh_lang_kiem_dinh")
	scrap.listener.global_position = Vector3(15.8, 0.03, 8.4)
	scrap.listener.rotation.y = PI
	scrap.listener._set_phase(FloorListener.State.TURNING, scrap.listener.transform, false)
	await _shoot_inside(scrap, Vector3(15.5, 1.6, 13.2), Vector3(15.8, 0.4, 8.4), "ke_nghe_san_trong_man")
	scrap.queue_free()
	for _frame in 3:
		await get_tree().process_frame


func _capture_substation() -> void:
	_build_studio()
	await _shoot(_posed_moth(LampMoth.State.DRIFTING), "thieu_than", true)
	await _shoot(_posed_moth(LampMoth.State.NOTICING), "thieu_than_canh_bao", true)
	await _shoot(_posed_moth(LampMoth.State.DORMANT), "thieu_than_ngu", true)
	for loot: String in ["ceramic_fuse", "panel_meter", "insulator_string", "capacitor_bank"]:
		var data := load("res://features/items/data/%s.tres" % loot) as ItemData
		await _shoot(data.instantiate_model(), loot)
	_studio.queue_free()
	await get_tree().process_frame
	for variant in 2:
		var scene := load(ShiftSites.SCENES[ShiftSites.Site.SUBSTATION]) as PackedScene
		var site := scene.instantiate() as SubstationLevel
		site.variant = variant
		add_child(site)
		(site.get_node(^"Ambience") as AudioStreamPlayer).stop()
		var manager := site.get_round()
		manager.time_left = manager.duration_sec
		manager.phase = RoundManager.Phase.PLAYING
		site.moth.set_physics_process(false)
		var suffix := "" if variant == 0 else "_mat_dien"
		await _shoot_inside(site, Vector3(12.0, 1.66, 16.5), Vector3(14.0, 1.0, 7.0), "tram_bien_ap_sanh" + suffix)
		if variant == 0:
			await _shoot_inside(site, Vector3(2.5, 1.66, 17.5), Vector3(2.5, 0.8, 6.0), "hanh_lang_cap")
			site.moth.global_position = Vector3(19.5, 0.03, 6.8)
			site.moth.rotation.y = PI
			site.moth._set_phase(LampMoth.State.NOTICING, site.moth.transform, false)
			for _frame in 40:
				site.moth.elapsed += 0.03
				site.moth.update_pose()
			await _shoot_inside(site, Vector3(21.0, 1.6, 13.0), Vector3(19.5, 1.8, 6.8), "thieu_than_trong_man")
		site.queue_free()
		for _frame in 3:
			await get_tree().process_frame


func _capture_cold_storage() -> void:
	_build_studio()
	await _shoot(_posed_hanger(RailHanger.State.DORMANT), "treo_moc_ngu", true)
	await _shoot(_posed_hanger(RailHanger.State.NOTICING), "treo_moc_canh_bao", true)
	for loot: String in ["frozen_tuna", "ammonia_valve", "temperature_logger", "compressor_unit"]:
		var data := load("res://features/items/data/%s.tres" % loot) as ItemData
		await _shoot(data.instantiate_model(), loot)
	_studio.queue_free()
	await get_tree().process_frame
	for variant in 2:
		var scene := load(ShiftSites.SCENES[ShiftSites.Site.COLD_STORAGE]) as PackedScene
		var site := scene.instantiate() as ColdStorageLevel
		site.variant = variant
		add_child(site)
		(site.get_node(^"Ambience") as AudioStreamPlayer).stop()
		var manager := site.get_round()
		manager.time_left = manager.duration_sec
		manager.phase = RoundManager.Phase.PLAYING
		site.hanger.set_physics_process(false)
		var suffix := "" if variant == 0 else "_ray_dai"
		await _shoot_inside(site, Vector3(11.5, 1.66, 16.5), Vector3(12.5, 1.4, 7.0), "kho_lanh_sanh" + suffix)
		if variant == 1:
			await _shoot_inside(site, Vector3(29.5, 1.66, 18.5), Vector3(29.5, 1.2, 4.0), "kho_lanh_hanh_lang" + suffix)
		else:
			await _shoot_inside(site, Vector3(29.5, 1.66, 18.5), Vector3(29.5, 1.2, 4.0), "kho_lanh_hanh_lang")
			site.hanger.global_position = Vector3(12.5, 0.03, 11.5)
			site.hanger.rotation.y = 0.0
			site.hanger._set_phase(RailHanger.State.NOTICING, site.hanger.transform, false)
			for _frame in 60:
				site.hanger.elapsed += 0.03
				site.hanger.update_pose()
			await _shoot_inside(site, Vector3(12.5, 1.5, 14.2), Vector3(12.5, 1.5, 11.5), "treo_moc_trong_man")
		site.queue_free()
		for _frame in 3:
			await get_tree().process_frame


func _posed_hanger(state: RailHanger.State) -> RailHanger:
	var hanger := RailHanger.new()
	hanger.ready.connect(func() -> void:
		hanger.phase = state
		for _step in 80:
			hanger.elapsed += 0.03
			hanger.update_pose())
	return hanger


func _posed_moth(state: LampMoth.State) -> LampMoth:
	var moth := LampMoth.new()
	moth.ready.connect(func() -> void:
		moth.phase = state
		for _step in 60:
			moth.elapsed += 0.03
			moth.update_pose())
	return moth


func _capture() -> void:
	_build_studio()
	var jaw := CargoJaw.new()
	jaw.phase = CargoJaw.State.WARNING
	await _shoot(jaw, "01_ham_can", true)
	await _shoot(_seam_model(SeamStalker.State.LATCHED), "02_ao_lon_mat", true)
	await _shoot(IndustrialFurniture.create("pallet_rack"), "03_ke_pallet")
	await _shoot(IndustrialFurniture.create("sewing_station"), "04_ban_may")
	await _shoot(IndustrialFurniture.create("fabric_rack"), "05_ke_vai")
	for index in IMPORTS.size():
		var id := IMPORTS[index]
		var model := _load_model(KIT + id + ".glb")
		await _shoot(model, "%02d_kenney_%s" % [index + 6, id])
	await _shoot(_load_model(POLY), "17_poly_may_may")
	for index in LOOT.size():
		var id := LOOT[index]
		var data := load("res://features/items/data/%s.tres" % id) as ItemData
		var item := data.instantiate_model()
		LootGlow.apply(item, Item.GLOW_ENERGY)
		await _shoot(item, "%02d_%s" % [index + 18, id])
	await _shoot(_seam_model(SeamStalker.State.CHASING), "pose_ao_lon_mat_bung_tay", true)
	_studio.queue_free()
	await get_tree().process_frame
	await _capture_sites()


func _capture_dispatch() -> void:
	_build_studio()
	await _shoot(WorkerBody.new(), "nhan_vien_bao_ho_mat_truoc", true)
	await _shoot(WorkerBody.new(), "nhan_vien_bao_ho_mat_sau")
	await _shoot(WorkerBody.new(), "chi_tiet_mat_na", true, true)
	await _shoot(_marked_cargo("freight_crate", false), "kien_co_tem_phieu")
	await _shoot(_marked_cargo("fabric_carton", true), "thung_vai_san_sang_giao")
	_studio.queue_free()
	await get_tree().process_frame
	await _capture_dispatch_hardware()
	Net.is_solo = false
	await _capture_sites(true)


func _marked_cargo(id: String, verified: bool) -> Item:
	var item := preload("res://features/items/item.tscn").instantiate() as Item
	item.data = load("res://features/items/data/%s.tres" % id) as ItemData
	item.freeze = true
	item.work_order_target = true
	item.work_order_verified = verified
	return item


func _capture_dispatch_hardware() -> void:
	Net.is_solo = true
	var office := (load(ShiftSites.SCENES[ShiftSites.Site.OFFICE]) as PackedScene).instantiate() as GreyboxLevel
	add_child(office)
	var round_manager := office.get_round()
	var ambience := office.get_node(^"Ambience") as AudioStreamPlayer
	ambience.stop()
	round_manager.time_left = round_manager.duration_sec
	round_manager.quota = 40
	round_manager.phase = RoundManager.Phase.PLAYING
	var dispatch := office.get_dispatch()
	dispatch._on_state(0, true, GameConfig.DISPATCH_LIGHT_SEC,
		GameConfig.DISPATCH_LIGHT_SEC + GameConfig.DISPATCH_COOLDOWN_SEC)
	var console := office.get_van().get_node(^"DispatchConsole") as DispatchConsole
	var panel := console.global_position
	await _shoot_inside(office, panel + Vector3(0.12, 0.10, -1.59), panel, "bang_dieu_phoi")
	var timer := dispatch.control_position(ShiftDispatch.Action.FIELD_SWITCH)
	await _shoot_inside(office, Vector3(18.46, 1.53, 19.79), timer + Vector3(0.0, -0.045, 0.0),
		"cong_tac_hen_gio")
	await _shoot_inside(office, Vector3(18.55, 1.60, 19.82), Vector3(18.5, 2.05, 18.87), "den_ban_giao")
	office.queue_free()
	await get_tree().process_frame


func _seam_model(state: SeamStalker.State) -> SeamStalker:
	var figure := SeamStalker.new()
	figure.phase = state
	return figure


func _load_model(path: String) -> Node3D:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	PropFactory.weather(model)
	return model


func _build_studio() -> void:
	_studio = Node3D.new()
	add_child(_studio)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(0.09, 0.115, 0.135)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color(0.89, 0.93, 1.0)
	sky.ambient_light_energy = 0.46
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = sky
	_studio.add_child(world)
	var floor_surface := IndustrialGraphics.material(Color(0.065, 0.084, 0.106))
	IndustrialGraphics.box(_studio, Vector3(0.0, -0.055, 0.0), Vector3(200.0, 0.08, 200.0), floor_surface)
	_add_light(Vector3(-53.0, -34.0, 0.0), Color(1.0, 0.91, 0.80), 1.35, true)
	_add_light(Vector3(-24.0, 142.0, 0.0), Color(0.60, 0.76, 1.0), 0.94, false)
	_add_light(Vector3(-27.0, -128.0, 0.0), Color(0.82, 0.91, 1.0), 0.32, false)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.01
	_studio.add_child(_camera)
	_camera.current = true


func _add_light(angles: Vector3, colour: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = colour
	light.light_energy = energy
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 12.0
	_studio.add_child(light)


func _shoot(model: Node3D, filename: String, faces_negative_z: bool = false, closeup: bool = false) -> void:
	var mount := Node3D.new()
	_studio.add_child(mount)
	mount.add_child(model)
	if model is IndustrialThreat:
		var threat := model as IndustrialThreat
		threat.set_physics_process(false)
		threat.elapsed = 0.145
		threat.update_pose()
		threat.set_process(false)
	var bounds := ModelBounds.local_aabb(mount)
	var extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var target := Vector3(0.0, bounds.size.y * (0.83 if closeup else 0.48), 0.0)
	var angle := Vector3(0.92, 0.46 if not closeup else 0.16, -1.47 if faces_negative_z else 1.47).normalized()
	_camera.position = target + angle * maxf(extent * 3.1, 1.15)
	_camera.look_at(target)
	_camera.size = maxf(extent * (0.66 if closeup else 1.36), 0.28)
	await _save_when_drawn(filename)
	mount.queue_free()
	await get_tree().process_frame


func _capture_sites(details: bool = false) -> void:
	var warehouse := (load(ShiftSites.SCENES[ShiftSites.Site.WAREHOUSE]) as PackedScene).instantiate() as WarehouseLevel
	add_child(warehouse)
	(warehouse.get_node(^"Ambience") as AudioStreamPlayer).stop()
	warehouse.cargo_jaw.phase = CargoJaw.State.WARNING
	if details:
		await _shoot_inside(warehouse, Vector3(20.4, 1.68, 14.28), Vector3(21.68, 0.82, 11.5), "o_hang_giu")
	else:
		await _shoot_inside(warehouse, Vector3(17.5, 1.65, 14.0), Vector3(21.15, 0.55, 11.5), "canh_kho")
	warehouse.queue_free()
	await get_tree().process_frame
	var mill := (load(ShiftSites.SCENES[ShiftSites.Site.MILL]) as PackedScene).instantiate() as SewingMillLevel
	add_child(mill)
	(mill.get_node(^"Ambience") as AudioStreamPlayer).stop()
	mill.seam_stalker.phase = SeamStalker.State.LATCHED
	if details:
		await _shoot_inside(mill, Vector3(12.66, 1.62, 13.54), Vector3(11.52, 1.35, 10.73), "cua_chuyen_hang_a")
	else:
		await _shoot_inside(mill, Vector3(13.9, 1.62, 14.6), Vector3(11.5, 1.17, 11.2), "canh_xuong")
	mill.queue_free()
	for _frame in 3:
		await get_tree().process_frame


func _shoot_inside(level: GreyboxLevel, eye: Vector3, at: Vector3, filename: String) -> void:
	var observer := Camera3D.new()
	observer.fov = 66.0
	level.add_child(observer)
	observer.position = eye
	observer.look_at(at)
	observer.current = true
	var light := SpotLight3D.new()
	light.light_energy = 3.8
	light.spot_range = 16.0
	light.spot_angle = 33.0
	observer.add_child(light)
	await _save_when_drawn(filename)
	observer.queue_free()


func _save_when_drawn(filename: String) -> void:
	for _index in 8:
		await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(_out.path_join(filename + ".png"))
	if result != OK:
		_failures += 1
	print("ASSET CAPTURE %s %d" % [filename, result])
