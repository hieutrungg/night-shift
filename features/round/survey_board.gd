class_name SurveyBoard
extends Node3D
## Map beside the truck's dispatch console: building walls, survey posts, the
## handoff point and the post each worker last reported from. Display only.

## Map area on the face, in metres; deeper into the building is up.
const MAP_CENTRE: Vector2 = Vector2(-0.30, -0.04)
const MAP_SIZE: Vector2 = Vector2(1.10, 0.70)
const LIST_LEFT: float = 0.30
const LIST_WIDTH: float = 0.60
const DOT_SIZE: float = 0.05
const POST_IDLE: Color = Color("#56605a")
const POST_DONE: Color = Color("#a8e7bd")
const WALL_COLOUR: Color = Color("#8fa79b")
const HANDOFF_COLOUR: Color = Color("#f5ce82")
## Keeps up to four crew numbers on one post readable.
const MARKER_OFFSETS: Array[Vector2] = [
	Vector2(-0.045, 0.045), Vector2(0.045, 0.045), Vector2(-0.045, -0.045), Vector2(0.045, -0.045),
]

var _face: Node3D
var _scale: float = 1.0
var _origin: Vector2 = Vector2.ZERO
var _post_points: Array[Vector2] = []
var _post_materials: Array[StandardMaterial3D] = []
var _markers: Array[Label3D] = []
var _crew_label: Label3D
var _count_label: Label3D


func build(rows: PackedStringArray, posts: Array[Vector3], handoff: Vector3) -> void:
	var shell := IndustrialGraphics.material(Color("#202827"))
	var casing := IndustrialGraphics.textured_material(Color("#3e4744"), IndustrialGraphics.Finish.METAL)
	var display := IndustrialGraphics.material(Color("#10251f"), 0.21)
	display.roughness = 0.91
	IndustrialGraphics.bezel(self, Vector3.ZERO, Vector3(1.90, 1.0, 0.12), 0.06, shell)
	IndustrialGraphics.bezel(self, Vector3(0, 0, -0.05), Vector3(1.86, 0.96, 0.04), 0.05, casing)
	IndustrialGraphics.bezel(self, Vector3(0, -0.02, -0.074), Vector3(1.78, 0.84, 0.012), 0.03, display)
	# Labels and map read from the side facing the building, like the console.
	_face = Node3D.new()
	_face.name = "Face"
	_face.position = Vector3(0, 0, -0.082)
	_face.rotation.y = PI
	add_child(_face)
	var title := _label(Vector3(0, 0.43, 0.0), 0.0011, "WORLD_SURVEY_MAP")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	title.modulate = Color("#f0deab")
	_fit_map(rows)
	_draw_walls(rows)
	for post in posts:
		_add_post(Vector2(post.x, post.z))
	var handoff_mark := _label(_to_face(Vector2(handoff.x, handoff.z)), 0.0016, "◆")
	handoff_mark.modulate = HANDOFF_COLOUR
	for slot in WorkerBody.CREW_COLORS.size():
		var marker := _label(Vector3.ZERO, 0.0009, "%02d" % (slot + 1))
		marker.modulate = WorkerBody.CREW_COLORS[slot]
		marker.visible = false
		_markers.append(marker)
	_count_label = _list_label(0.31, 0.00095)
	_count_label.modulate = POST_DONE
	_crew_label = _list_label(0.24, 0.0008)
	_crew_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_crew_label.modulate = Color("#bfdfcf")
	var legend := _list_label(-0.36, 0.0008)
	legend.text = "WORLD_SURVEY_HANDOFF"
	legend.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	legend.modulate = HANDOFF_COLOUR


## `markers` maps a crew slot to the post it last reported from.
func show_state(surveyed: Array[bool], markers: Dictionary[int, int], crew_text: String, count_text: String) -> void:
	for post in mini(surveyed.size(), _post_materials.size()):
		var colour := POST_DONE if surveyed[post] else POST_IDLE
		_post_materials[post].albedo_color = colour
		_post_materials[post].emission = colour
	for slot in _markers.size():
		var post: int = markers.get(slot, -1)
		_markers[slot].visible = post >= 0 and post < _post_points.size()
		if _markers[slot].visible:
			var at := _post_points[post] + MARKER_OFFSETS[slot]
			_markers[slot].position = Vector3(at.x, at.y, 0.004)
	_crew_label.text = crew_text
	_count_label.text = count_text


func _fit_map(rows: PackedStringArray) -> void:
	var lowest := Vector2(INF, INF)
	var highest := Vector2(-INF, -INF)
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] == "#":
				lowest = lowest.min(Vector2(col, row))
				highest = highest.max(Vector2(col + 1, row + 1))
	if lowest.x > highest.x:
		return
	var extent := (highest - lowest) * GreyboxLevel.CELL
	_scale = minf(MAP_SIZE.x / extent.x, MAP_SIZE.y / extent.y)
	_origin = (lowest + highest) * 0.5 * GreyboxLevel.CELL


## Deeper into the building (smaller z) is up and east stays on the right,
## the way the crew sees it walking in from the truck.
func _to_face(world: Vector2) -> Vector3:
	var flat := MAP_CENTRE + Vector2(world.x - _origin.x, _origin.y - world.y) * _scale
	return Vector3(flat.x, flat.y, 0.0)


func _draw_walls(rows: PackedStringArray) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_normal(Vector3.BACK)
	for row in rows.size():
		var start := -1
		for col in rows[row].length() + 1:
			var wall := col < rows[row].length() and rows[row][col] == "#"
			if wall and start < 0:
				start = col
			elif not wall and start >= 0:
				_quad(mesh, Vector2(start, row) * GreyboxLevel.CELL, Vector2(col, row + 1) * GreyboxLevel.CELL)
				start = -1
	var walls := MeshInstance3D.new()
	walls.name = "Walls"
	walls.mesh = mesh.commit()
	var paint := IndustrialGraphics.material(WALL_COLOUR, 0.35)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	walls.material_override = paint
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.add_child(walls)


func _quad(mesh: SurfaceTool, low: Vector2, high: Vector2) -> void:
	var a := _to_face(Vector2(low.x, low.y))
	var b := _to_face(Vector2(high.x, low.y))
	var c := _to_face(Vector2(high.x, high.y))
	var d := _to_face(Vector2(low.x, high.y))
	for vertex: Vector3 in [a, c, b, a, d, c]:
		mesh.add_vertex(vertex)


func _add_post(world: Vector2) -> void:
	var at := _to_face(world)
	_post_points.append(Vector2(at.x, at.y))
	var surface := IndustrialGraphics.material(POST_IDLE, 0.6)
	_post_materials.append(surface)
	var dot := IndustrialGraphics.box(_face, at + Vector3(0, 0, 0.002), Vector3(DOT_SIZE, DOT_SIZE, 0.004), surface)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _label(at: Vector3, pixel_size: float, text: String) -> Label3D:
	var label := IndustrialGraphics.sign(_face, at + Vector3(0, 0, 0.006), text)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.pixel_size = pixel_size
	label.outline_size = 5
	return label


## Left-aligned text that wraps inside the list column, so Vietnamese fits too.
func _list_label(top: float, pixel_size: float) -> Label3D:
	# A left-aligned Label3D starts its lines at its origin.
	var label := _label(Vector3(LIST_LEFT, top, 0.0), pixel_size, "")
	label.width = LIST_WIDTH / pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label
