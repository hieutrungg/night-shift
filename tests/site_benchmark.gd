extends Node
## Rendered cost and look of every site, from the player's own camera with the
## torch on. Needs a real window, not --headless.
## godot --path . res://tests/site_benchmark.tscn -- --output-dir=C:/tmp/night-shift [--resolution=1920x1080] [--site=0]

const WARMUP_SEC: float = 0.8
const SAMPLE_SEC: float = 1.2
## Pairs of eye and target shared by the industrial sites (all 33 cells wide).
const INDUSTRIAL_VIEWS: Array[Vector3] = [
	Vector3(16.5, 1.6, 18.5), Vector3(16.0, 1.2, 8.0),
	Vector3(30.5, 1.6, 18.5), Vector3(30.0, 1.0, 6.0),
	Vector3(12.0, 1.6, 31.0), Vector3(18.0, 1.6, 20.0),
	Vector3(5.5, 1.6, 13.4), Vector3(20.0, 1.1, 8.0),
	Vector3(25.4, 1.6, 8.6), Vector3(10.0, 1.1, 12.0),
]
const OFFICE_VIEWS: Array[Vector3] = [
	Vector3(18.5, 1.6, 17.5), Vector3(18.5, 1.2, 4.0),
	Vector3(5.5, 1.6, 17.5), Vector3(3.0, 1.0, 8.0),
	Vector3(18.5, 1.6, 33.0), Vector3(18.5, 1.4, 21.0),
]

var _output_dir: String = "user://site_benchmark"
var _resolution: Vector2i = Vector2i(1920, 1080)
var _only_site: int = -1


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The site benchmark requires a real renderer")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			_output_dir = arg.trim_prefix("--output-dir=")
		elif arg.begins_with("--resolution="):
			var size := arg.trim_prefix("--resolution=").split("x")
			_resolution = Vector2i(size[0].to_int(), size[1].to_int())
		elif arg.begins_with("--site="):
			_only_site = arg.trim_prefix("--site=").to_int()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))
	# Render at a fixed size whatever the desktop allows the window to be.
	AudioServer.set_bus_mute(0, true)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	get_window().content_scale_size = _resolution
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Net.players[1] = "Benchmark"
	print("SITE BENCHMARK GPU: ", RenderingServer.get_video_adapter_name(), " at ", _resolution)
	for site in ShiftSites.SCENES.size():
		if _only_site < 0 or site == _only_site:
			await _measure_site(site)
	print("SITE BENCHMARK: DONE")
	get_tree().quit()


func _measure_site(site: int) -> void:
	var started := Time.get_ticks_msec()
	var level := (load(ShiftSites.SCENES[site]) as PackedScene).instantiate() as GreyboxLevel
	level.item_seed = 1
	Net._loaded_peers.clear()
	level.shuffle_showroom = false
	add_child(level)
	var build_ms := Time.get_ticks_msec() - started
	for _frame in 30:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	for monster in level.get_monsters():
		monster.asleep_for = INF
	level.get_trip().set_process(false)
	var player := level.get_player()
	player.trip = null
	player.seat_index = -1
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	(level.get_node(^"Hud") as CanvasLayer).hide()
	(level.get_node(^"Hud") as CanvasLayer).set_process(false)
	if not player.is_flashlight_on():
		player.toggle_flashlight()
	var camera := player.get_node(^"Head/Camera3D") as Camera3D
	var eye_offset := camera.global_position - player.global_position
	var views := OFFICE_VIEWS if site == ShiftSites.Site.OFFICE else INDUSTRIAL_VIEWS
	print("SITE %d built in %d ms" % [site, build_ms])
	for index in views.size() / 2:
		player.global_position = views[index * 2] - eye_offset
		camera.look_at(views[index * 2 + 1])
		await get_tree().create_timer(WARMUP_SEC).timeout
		await _measure_view(site, index)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_output_dir.path_join("site%d_view%d.png" % [site, index]))
	level.queue_free()
	for _frame in 10:
		await get_tree().process_frame


func _measure_view(site: int, view: int) -> void:
	var viewport := get_viewport().get_viewport_rid()
	var frames := 0
	var gpu := 0.0
	var cpu := 0.0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < SAMPLE_SEC * 1000000.0:
		await get_tree().process_frame
		frames += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var seconds := float(Time.get_ticks_usec() - start) / 1000000.0
	print("SITE %d VIEW %d: %.1f FPS, gpu %.2f ms, render cpu %.2f ms, process %.2f ms, draws %d, vram %.0f MB" % [
		site, view, frames / seconds, gpu / frames, cpu / frames,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
