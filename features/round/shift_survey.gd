class_name ShiftSurvey
extends Node3D
## Wall posts the crew use to report where they are. The host validates each
## report; every peer keeps the same surveyed posts and latest report per worker.

signal report_received(post: int, sender: int)

class Report:
	var post: int
	var at_sec: float

const PANEL_HEIGHT: float = 1.32
## The panel's centre sits this far from the cell centre, against the wall.
const PANEL_INSET: float = 0.47
const PILOT_IDLE: Color = Color("#5d6a63")
const PILOT_DONE: Color = Color("#a8e7bd")
const ARROW_COLOUR: Color = Color("#e0a13c")
const BOARD_OFFSET: Vector3 = Vector3(0.86, 1.42, 0.86)

var round_manager: RoundManager
var van: Van
var posts: Array[SurveyLayout.Post] = []
## Layout rows and the handoff point (level space), for the truck's map.
var rows: PackedStringArray = []
var handoff_point: Vector3 = Vector3.ZERO

var surveyed: Array[bool] = []
var reports: Dictionary[int, Report] = {}
var report_count: int = 0
var _next_report_at: Dictionary[int, float] = {}
var _buttons: Array[StaticBody3D] = []
var _pilots: Array[StandardMaterial3D] = []
var _arrows: Array[Node3D] = []
var _board: SurveyBoard
var _shown_second: int = -1


func _ready() -> void:
	for index in posts.size():
		surveyed.append(false)
		_build_post(index)
	if van != null:
		_board = SurveyBoard.new()
		_board.name = "SurveyBoard"
		_board.position = van.to_local(van.approach_point()) + BOARD_OFFSET
		van.add_child(_board)
		_board.build(rows, _post_points(), handoff_point)
	if multiplayer.is_server():
		Net.survey_requested.connect(_on_request)
	Net.survey_report_received.connect(_on_report)
	Net.player_left.connect(_on_player_left)
	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh_board())
	_refresh_board()


func _process(_delta: float) -> void:
	var second := floori(elapsed())
	if second != _shown_second:
		_refresh_board()


func elapsed() -> float:
	return round_manager.duration_sec - round_manager.time_left


func post_position(post: int) -> Vector3:
	return _buttons[post].global_position


func zone_key(post: int) -> String:
	return posts[post].zone_key


func can_use(player: Player, post: int) -> bool:
	if not round_manager.is_playing() or not is_instance_valid(player) or player.is_dead or player.seat_index >= 0:
		return false
	if post < 0 or post >= posts.size():
		return false
	return player.global_position.distance_to(post_position(post)) <= GameConfig.INTERACT_MAX_DISTANCE


func use(_player: Player, post: int) -> void:
	Net.request_survey(post)


func _on_request(peer_id: int, post: int) -> void:
	if not multiplayer.is_server():
		return
	if not can_use(Player.find_by_peer(get_tree(), peer_id), post):
		return
	var now := elapsed()
	if now < _next_report_at.get(peer_id, 0.0):
		return
	_next_report_at[peer_id] = now + GameConfig.SURVEY_REPORT_INTERVAL_SEC
	Net.publish_survey_report(post, peer_id, now)


func _on_report(post: int, sender: int, at_sec: float) -> void:
	if post < 0 or post >= posts.size() or not round_manager.is_playing():
		return
	var report := Report.new()
	report.post = post
	report.at_sec = at_sec
	reports[sender] = report
	report_count += 1
	if not surveyed[post]:
		surveyed[post] = true
		_pilots[post].albedo_color = PILOT_DONE
		_pilots[post].emission = PILOT_DONE
		_pilots[post].emission_energy_multiplier = 0.8
		# Solo has nobody at the truck to call directions, so used posts point the way out.
		_arrows[post].visible = Net.is_solo
	_refresh_board()
	report_received.emit(post, sender)


func _on_player_left(peer_id: int) -> void:
	reports.erase(peer_id)
	_next_report_at.erase(peer_id)
	_refresh_board()


func _refresh_board() -> void:
	_shown_second = floori(elapsed())
	if _board == null:
		return
	var crew: Array[int] = []
	crew.assign(Net.players.keys())
	crew.sort_custom(func(a: int, b: int) -> bool: return Net.get_crew_slot(a) < Net.get_crew_slot(b))
	var lines := PackedStringArray()
	var markers: Dictionary[int, int] = {}
	for peer_id in crew:
		var slot := Net.get_crew_slot(peer_id)
		var number := "%02d" % (slot + 1)
		var report: Report = reports.get(peer_id)
		if report == null:
			lines.append(tr("WORLD_SURVEY_CREW_NONE").format({"number": number}))
			continue
		markers[slot] = report.post
		lines.append(tr("WORLD_SURVEY_CREW").format({
			"number": number, "zone": tr(zone_key(report.post)),
			"seconds": maxi(0, floori(elapsed() - report.at_sec)),
		}))
	var done := surveyed.count(true)
	_board.show_state(surveyed, markers, "\n".join(lines),
		tr("WORLD_SURVEY_COUNT").format({"count": done, "total": posts.size()}))


func _post_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for post in posts:
		points.append(_cell_centre(post.cell) + Vector3(post.wall.x, 0, post.wall.y) * PANEL_INSET)
	return points


func _cell_centre(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) * GreyboxLevel.CELL


func _build_post(index: int) -> void:
	var post := posts[index]
	var mount := Node3D.new()
	mount.name = "SurveyPost%d" % index
	mount.position = _cell_centre(post.cell) + Vector3(post.wall.x, 0, post.wall.y) * PANEL_INSET + Vector3.UP * PANEL_HEIGHT
	mount.rotation.y = atan2(-float(post.wall.x), -float(post.wall.y))
	add_child(mount)
	var steel := IndustrialGraphics.textured_material(Color("#45514c"), IndustrialGraphics.Finish.METAL)
	var dark := IndustrialGraphics.material(Color("#1c2422"))
	var amber := IndustrialGraphics.material(Color("#a6722c"), 0.14)
	IndustrialGraphics.bezel(mount, Vector3.ZERO, Vector3(0.46, 0.62, 0.05), 0.04, steel)
	IndustrialGraphics.bezel(mount, Vector3(0, 0.17, 0.022), Vector3(0.40, 0.20, 0.012), 0.02, dark)
	var header := IndustrialGraphics.sign(mount, Vector3(0, 0.215, 0.031), "WORLD_SURVEY_POST")
	header.pixel_size = 0.0009
	header.outline_size = 5
	var zone := IndustrialGraphics.sign(mount, Vector3(0, 0.135, 0.031), post.zone_key)
	zone.pixel_size = 0.0008
	zone.outline_size = 5
	zone.modulate = Color("#b3d1c4")
	var pilot := IndustrialGraphics.material(PILOT_IDLE, 0.25)
	IndustrialGraphics.rod(mount, Vector3(0.16, 0.0, 0.025), Vector3(0.16, 0.0, 0.04), 0.022, 0.02, pilot, 12)
	_pilots.append(pilot)
	var button := _button(mount, index)
	IndustrialGraphics.bezel(button, Vector3.ZERO, Vector3(0.24, 0.17, 0.05), 0.03, amber)
	var caption := IndustrialGraphics.sign(button, Vector3(0, 0, 0.028), "WORLD_SURVEY_REPORT")
	caption.pixel_size = 0.0007
	caption.outline_size = 4
	_arrows.append(_build_arrow(index, post))


func _button(mount: Node3D, index: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = Vector3(0, -0.12, 0.04)
	body.collision_layer = GameConfig.LAYER_WORLD
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 0.19, 0.07)
	hit.shape = shape
	body.add_child(hit)
	var interact := Interactable.new()
	interact.name = "Interactable"
	interact.prompt_subject_key = posts[index].zone_key
	interact.prompt_key = "HUD_SURVEY_USE"
	interact.condition = can_use.bind(index)
	interact.interacted.connect(use.bind(index))
	body.add_child(interact)
	mount.add_child(body)
	_buttons.append(body)
	return body


## A floor chevron towards the exit, flat so it never blocks a path.
func _build_arrow(index: int, post: SurveyLayout.Post) -> Node3D:
	var arrow := Node3D.new()
	arrow.name = "ExitArrow%d" % index
	arrow.position = _cell_centre(post.cell) + Vector3.UP * 0.012
	arrow.rotation.y = atan2(post.exit_direction.x, post.exit_direction.y)
	arrow.visible = false
	add_child(arrow)
	var paint := IndustrialGraphics.material(ARROW_COLOUR, 0.45)
	IndustrialGraphics.box(arrow, Vector3(0, 0, -0.12), Vector3(0.09, 0.006, 0.42), paint)
	for side: float in [-1.0, 1.0]:
		var wing := IndustrialGraphics.box(arrow, Vector3(side * 0.085, 0, 0.13), Vector3(0.07, 0.006, 0.26), paint)
		wing.rotation.y = -side * 0.72
	var label := IndustrialGraphics.sign(arrow, Vector3(0, 0.004, -0.42), "WORLD_SURVEY_EXIT")
	label.rotation = Vector3(-PI * 0.5, PI, 0)
	label.pixel_size = 0.0011
	label.outline_size = 5
	label.modulate = ARROW_COLOUR
	return arrow
