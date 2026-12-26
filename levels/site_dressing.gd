class_name SiteDressing
extends Node3D
## Breaks up the bare walls of a site: pipes, columns, roof beams, switch boxes,
## stains, posters and litter. Everything is thin or above head height and has
## no collision, so rules, navigation and layout checks never see it. All picks
## are hashed from the cell, so every peer sees the same building.

const MARK_TEXTURES: Dictionary[SiteStyle.Mark, Texture2D] = {
	SiteStyle.Mark.LEAK: preload("res://assets/textures/generated/decal_leak.png"),
	SiteStyle.Mark.CRACK: preload("res://assets/textures/generated/decal_crack.png"),
	SiteStyle.Mark.MOULD: preload("res://assets/textures/generated/decal_mould.png"),
	SiteStyle.Mark.SCRAPE: preload("res://assets/textures/generated/decal_scrape.png"),
	SiteStyle.Mark.POSTER_VOLT: preload("res://assets/textures/generated/decal_poster_volt.png"),
	SiteStyle.Mark.POSTER_GEAR: preload("res://assets/textures/generated/decal_poster_gear.png"),
}
const OIL_TEXTURE: Texture2D = preload("res://assets/textures/generated/decal_oil.png")
## Width, height and centre height of each mark on the wall.
const MARK_SIZES: Dictionary[SiteStyle.Mark, Vector3] = {
	SiteStyle.Mark.LEAK: Vector3(1.5, 1.9, 1.95),
	SiteStyle.Mark.CRACK: Vector3(1.6, 1.6, 1.5),
	SiteStyle.Mark.MOULD: Vector3(1.6, 1.6, 0.6),
	SiteStyle.Mark.SCRAPE: Vector3(1.7, 1.1, 0.75),
	SiteStyle.Mark.POSTER_VOLT: Vector3(0.75, 0.75, 1.6),
	SiteStyle.Mark.POSTER_GEAR: Vector3(0.75, 0.75, 1.6),
}
const MARK_DEPTH: float = 0.12
const MARK_FADE_M: float = 22.0
const MARK_MIX: float = 0.8
const PIPE_HEIGHTS: Array[float] = [2.86, 2.70]
const PIPE_RADII: Array[float] = [0.065, 0.04]
const PIPE_OFFSET: float = 0.15
const BRACKET_EVERY_M: float = 2.0
const MIN_RUN: int = 4
const COLUMN_EVERY: int = 4
const COLUMN_SIZE: Vector2 = Vector2(0.3, 0.07)
const BEAM_SIZE: Vector2 = Vector2(0.16, 0.24)
const BEAM_GAP: int = 3
const DROP_RUN: int = 6
const LITTER_LIFT: float = 0.024
const OPEN_CHARS: String = ".LiMB"
const DOOR_CHARS: String = "DO"
const HASH_RANGE: float = 65536.0


## A straight stretch of wall seen from inside the room.
class Run:
	var cells: Array[Vector2i] = []
	## Unit steps from the room into the wall, and along it.
	var side: Vector2i
	var along: Vector2i


var rows: PackedStringArray = []
var style: SiteStyle
## Floor areas that keep their wall free (survey posts, site machinery).
var blocked: Array[Rect2] = []

var _pipe: StandardMaterial3D
var _trim: StandardMaterial3D
var _dark: StandardMaterial3D
var _valve: StandardMaterial3D


func _ready() -> void:
	_pipe = IndustrialGraphics.surface("chipped_paint", 0.9, style.pipe_colour)
	_trim = IndustrialGraphics.surface("chipped_paint", 1.2, style.trim_colour)
	_dark = IndustrialGraphics.material(Color("#24282a"))
	_valve = IndustrialGraphics.surface("chipped_paint", 0.6, Color("#a2402f"))
	var fixtures := Node3D.new()
	add_child(fixtures)
	for run in _find_runs():
		if style.pipes > 0 and run.cells.size() >= MIN_RUN:
			_add_pipes(fixtures, run)
			_add_drop(fixtures, run)
			_add_switch_box(fixtures, run)
		if style.columns:
			_add_columns(fixtures, run)
		_add_marks(run)
	IndustrialGraphics.merge(fixtures, false)
	if style.beams:
		_add_beams()
	_add_floor_litter()


func _find_runs() -> Array[Run]:
	var runs: Array[Run] = []
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var along := Vector2i.RIGHT if side.x == 0 else Vector2i.DOWN
		for row in rows.size():
			for col in rows[row].length():
				var cell := Vector2i(col, row)
				if not _backs_wall(cell, side) or _backs_wall(cell - along, side):
					continue
				var run := Run.new()
				run.side = side
				run.along = along
				while _backs_wall(cell, side):
					run.cells.append(cell)
					cell += along
				runs.append(run)
	return runs


## Doorways count as wall: there is still a lintel above them.
func _backs_wall(cell: Vector2i, side: Vector2i) -> bool:
	return _is_open(cell) and ("#" + DOOR_CHARS).contains(_at(cell + side)) and _at(cell + side) != ""


func _add_pipes(parent: Node3D, run: Run) -> void:
	var from := _wall_point(run.cells[0], run, -0.5, PIPE_OFFSET)
	var to := _wall_point(run.cells[-1], run, 0.5, PIPE_OFFSET)
	var steps := maxi(roundi(from.distance_to(to) / BRACKET_EVERY_M), 1)
	for index in style.pipes:
		var lift := Vector3.UP * PIPE_HEIGHTS[index]
		var radius := PIPE_RADII[index]
		IndustrialGraphics.rod(parent, from + lift, to + lift, radius, radius, _pipe, 12)
		for step in steps:
			var at := from.lerp(to, (step + 0.5) / steps) + lift
			var half := Vector3(run.along.x, 0, run.along.y) * 0.025
			IndustrialGraphics.rod(parent, at - half, at + half, radius * 1.5, radius * 1.5, _pipe if step % 2 == 0 else _dark, 12)
			var into := Vector3(run.side.x, 0, run.side.y)
			IndustrialGraphics.rod(parent, at, at + into * PIPE_OFFSET, 0.015, 0.015, _dark, 6)


## One pipe per long wall comes down to the floor through a hand valve.
func _add_drop(parent: Node3D, run: Run) -> void:
	if run.cells.size() < DROP_RUN:
		return
	var cell := _free_cell(run, 1)
	if cell.x < 0:
		return
	var foot := _wall_point(cell, run, 0.25, PIPE_OFFSET)
	var radius := PIPE_RADII[0] * 0.8
	IndustrialGraphics.rod(parent, foot, foot + Vector3.UP * PIPE_HEIGHTS[0], radius, radius, _pipe, 12)
	for height: float in [0.04, 1.0, 1.24, 2.3]:
		IndustrialGraphics.rod(parent, foot + Vector3.UP * (height - 0.02), foot + Vector3.UP * (height + 0.02),
			radius * 1.7, radius * 1.7, _dark, 12)
	var hub := foot + Vector3.UP * 1.12
	var out := -Vector3(run.side.x, 0, run.side.y)
	IndustrialGraphics.rod(parent, hub, hub + out * 0.11, 0.018, 0.018, _dark, 8)
	var wheel := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.075
	torus.outer_radius = 0.1
	torus.rings = 16
	torus.ring_segments = 6
	torus.material = _valve
	wheel.mesh = torus
	wheel.position = hub + out * 0.11
	wheel.quaternion = Quaternion(Vector3.UP, out)
	parent.add_child(wheel)
	for turn: float in [0.0, PI * 0.5]:
		var spoke := (Vector3.UP * cos(turn) + Vector3(run.along.x, 0, run.along.y) * sin(turn)) * 0.085
		IndustrialGraphics.rod(parent, wheel.position - spoke, wheel.position + spoke, 0.009, 0.009, _valve, 6)


func _add_switch_box(parent: Node3D, run: Run) -> void:
	var cell := _free_cell(run, 2)
	if cell.x < 0:
		return
	var out := -Vector3(run.side.x, 0, run.side.y)
	var along := Vector3(run.along.x, 0, run.along.y).abs()
	var at := _wall_point(cell, run, -0.1, 0.07) + Vector3.UP * 1.5
	IndustrialGraphics.box(parent, at, along * 0.42 + Vector3.UP * 0.58 + out.abs() * 0.14, _trim)
	IndustrialGraphics.box(parent, at + out * 0.072, along * 0.36 + Vector3.UP * 0.52 + out.abs() * 0.012, _trim)
	IndustrialGraphics.box(parent, at + out * 0.09 + along * 0.13, along * 0.025 + Vector3.UP * 0.11 + out.abs() * 0.03, _dark)
	for shift: float in [-0.09, 0.09]:
		var base := at + along * shift
		IndustrialGraphics.rod(parent, base + Vector3.UP * 0.28, Vector3(base.x, GreyboxLevel.WALL_HEIGHT, base.z),
			0.016, 0.016, _dark, 6)


func _add_columns(parent: Node3D, run: Run) -> void:
	for index in range(COLUMN_EVERY, run.cells.size() - 1, COLUMN_EVERY):
		if not _is_free(run.cells[index - 1], run) or not _is_free(run.cells[index], run):
			continue
		var at := _wall_point(run.cells[index], run, -0.5, COLUMN_SIZE.y * 0.5)
		var along := Vector3(run.along.x, 0, run.along.y)
		var into := Vector3(run.side.x, 0, run.side.y).abs()
		var height := GreyboxLevel.WALL_HEIGHT
		IndustrialGraphics.box(parent, at + Vector3.UP * height * 0.5,
			along * COLUMN_SIZE.x + Vector3.UP * height + into * COLUMN_SIZE.y, _trim)
		# Raised edges and a foot plate make it read as rolled steel.
		for edge: float in [-1.0, 1.0]:
			IndustrialGraphics.box(parent, at + along * edge * COLUMN_SIZE.x * 0.45 + Vector3.UP * height * 0.5,
				along * 0.03 + Vector3.UP * height + into * (COLUMN_SIZE.y + 0.05), _trim)
		IndustrialGraphics.box(parent, at + Vector3.UP * 0.02, along * 0.42 + Vector3.UP * 0.04 + into * 0.16, _dark)


func _add_marks(run: Run) -> void:
	for cell in run.cells:
		if _hash(cell, 3) >= 1.0 / style.mark_every or not _is_free(cell, run):
			continue
		var mark := style.marks[int(_hash(cell, 4) * style.marks.size())]
		var size := MARK_SIZES[mark]
		var decal := _decal(MARK_TEXTURES[mark], Vector2(size.x, size.y) * lerpf(0.85, 1.1, _hash(cell, 5)))
		var out := -Vector3(run.side.x, 0, run.side.y)
		decal.basis = Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN)
		decal.position = _wall_point(cell, run, 0.0, 0.0) + Vector3.UP * size.z
		add_child(decal)


func _decal(texture: Texture2D, size: Vector2) -> Decal:
	var decal := Decal.new()
	decal.texture_albedo = texture
	decal.size = Vector3(size.x, MARK_DEPTH, size.y)
	decal.normal_fade = 0.4
	decal.albedo_mix = MARK_MIX
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = MARK_FADE_M
	decal.distance_fade_length = 4.0
	return decal


## Beams cross the rooms north to south, clear of every lamp.
func _add_beams() -> void:
	var beams := Node3D.new()
	add_child(beams)
	var y := GreyboxLevel.WALL_HEIGHT - BEAM_SIZE.y * 0.5
	for row in rows.size():
		var last := -BEAM_GAP
		for col in range(1, rows[row].length()):
			if col - last < BEAM_GAP or not _is_beam(col, row) or _is_beam(col, row - 1):
				continue
			var end := row
			while _is_beam(col, end):
				end += 1
			if end - row < MIN_RUN or _has_lamp(col, row, end):
				continue
			last = col
			var middle := Vector3(col, y, (row + end) * 0.5)
			var length := float(end - row)
			IndustrialGraphics.box(beams, middle, Vector3(BEAM_SIZE.x * 0.35, BEAM_SIZE.y, length), _trim)
			for side: float in [-1.0, 1.0]:
				IndustrialGraphics.box(beams, middle + Vector3.UP * side * (BEAM_SIZE.y * 0.5 - 0.012),
					Vector3(BEAM_SIZE.x, 0.024, length), _trim)
	IndustrialGraphics.merge(beams, false)


func _is_beam(col: int, row: int) -> bool:
	return _is_open(Vector2i(col - 1, row)) and _is_open(Vector2i(col, row))


func _has_lamp(col: int, from: int, to: int) -> bool:
	for row in range(from, to):
		if _at(Vector2i(col, row)) == "L" or _at(Vector2i(col - 1, row)) == "L":
			return true
	return false


func _add_floor_litter() -> void:
	var cells: Array[Vector2i] = []
	for row in rows.size():
		for col in rows[row].length():
			var cell := Vector2i(col, row)
			if not _is_open(cell):
				continue
			cells.append(cell)
			if style.oil_every > 0 and _hash(cell, 7) < 1.0 / style.oil_every:
				var stain := _decal(OIL_TEXTURE, Vector2.ONE * lerpf(1.2, 2.2, _hash(cell, 8)))
				stain.position = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)
				stain.rotation.y = _hash(cell, 9) * TAU
				add_child(stain)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(0.21, 0.297)
	sheet.material = IndustrialGraphics.material(Color("#8f8a78"))
	_scatter(sheet, style.papers, cells, 20, false)
	var chunk := BoxMesh.new()
	chunk.size = Vector3(0.07, 0.035, 0.05)
	chunk.material = IndustrialGraphics.surface("concrete_floor", 0.5, Color(0.7, 0.67, 0.62))
	_scatter(chunk, style.rubble, cells, 40, true)


## Rubble gathers along the walls; papers drift anywhere.
func _scatter(mesh: Mesh, count: int, cells: Array[Vector2i], salt: int, at_walls: bool) -> void:
	var spots: Array[Transform3D] = []
	for index in count:
		var key := Vector2i(index, salt)
		var cell := cells[int(_hash(key, 1) * cells.size())]
		var at := Vector3(cell.x + _hash(key, 2), LITTER_LIFT, cell.y + _hash(key, 3))
		if at_walls:
			for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if _at(cell + side) == "#":
					var near := 0.06 + 0.3 * _hash(key, 4) * _hash(key, 5)
					at += Vector3(side.x, 0, side.y) * (0.5 - near) \
						+ Vector3(absf(side.x) * (cell.x + 0.5 - at.x), 0, absf(side.y) * (cell.y + 0.5 - at.z))
					break
		var turn := Basis(Vector3.UP, _hash(key, 6) * TAU)
		spots.append(Transform3D(turn.scaled(Vector3.ONE * lerpf(0.45, 1.3, _hash(key, 7))) if at_walls else turn, at))
	if spots.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = spots.size()
	for index in spots.size():
		instances.set_instance_transform(index, spots[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The point on the wall surface beside `cell`, moved `shift` cells along the
## wall and `out` metres into the room.
func _wall_point(cell: Vector2i, run: Run, shift: float, out: float) -> Vector3:
	var at := Vector2(cell) + Vector2(0.5, 0.5) + Vector2(run.side) * (0.5 - out) + Vector2(run.along) * shift
	return Vector3(at.x, 0.0, at.y)


## A free wall cell picked by the run's own hash, or (-1, -1).
func _free_cell(run: Run, salt: int) -> Vector2i:
	var start := int(_hash(run.cells[0] * 3 + run.side, salt) * run.cells.size())
	for step in run.cells.size():
		var cell := run.cells[(start + step) % run.cells.size()]
		if _is_free(cell, run):
			return cell
	return Vector2i(-1, -1)


## Solid wall behind it, no door beside it, nothing else mounted there.
func _is_free(cell: Vector2i, run: Run) -> bool:
	for step: Vector2i in [Vector2i.ZERO, run.along, -run.along]:
		if _at(cell + step + run.side) != "#":
			return false
	for area in blocked:
		if area.intersects(Rect2(Vector2(cell), Vector2.ONE)):
			return false
	return true


func _is_open(cell: Vector2i) -> bool:
	var tile := _at(cell)
	return tile != "" and OPEN_CHARS.contains(tile)


func _at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return ""
	return rows[cell.y][cell.x]


func _hash(cell: Vector2i, salt: int) -> float:
	return float(hash(Vector3i(cell.x, cell.y, salt)) & 0xFFFF) / HASH_RANGE
