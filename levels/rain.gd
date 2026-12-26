class_name Rain
extends MeshInstance3D
## Rain over the outdoor cells of a level. One draw call, moved by its shader; looks
## only, the same amount on every machine, and never inside the building or the truck.

const SHADER: Shader = preload("res://levels/rain.gdshader")
const STREAKS_PER_CELL: float = 4.0
const HEIGHT: float = 7.0
const SPEED_SPREAD: float = 0.25
## Cells past the map's edge, so the rain does not stop at the gate.
const BEYOND_EDGE: int = 7
## Rain stays this many cells away from the walls: the entrance has a canopy.
const WALL_GAP: int = 1
const SEED: int = 7331

## Set before adding to the tree.
var rows: PackedStringArray
var outdoor_chars: String
var van: Van

var _material: ShaderMaterial


func _ready() -> void:
	var cells := _open_cells()
	if cells.is_empty():
		set_process(false)
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("ceiling_height", HEIGHT)
	mesh = _build_mesh(cells)
	mesh.surface_set_material(0, _material)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(van != null)


func _process(_delta: float) -> void:
	_material.set_shader_parameter("shelter", Projection(van.global_transform.affine_inverse()))
	_material.set_shader_parameter("shelter_half", Vector3(van.size.x * 0.5, van.size.y, van.size.z * 0.5))


func _open_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var depth := rows.size()
	var width := rows[0].length()
	for row in depth + BEYOND_EDGE:
		for col in range(-BEYOND_EDGE, width + BEYOND_EDGE):
			if _is_open(Vector2i(col, row), width, depth):
				cells.append(Vector2i(col, row))
	return cells


## Cells outside the map count as open when the nearest map cell is outdoors.
func _is_open(cell: Vector2i, width: int, depth: int) -> bool:
	for down in range(-WALL_GAP, WALL_GAP + 1):
		for right in range(-WALL_GAP, WALL_GAP + 1):
			var row := clampi(cell.y + down, 0, depth - 1)
			var col := clampi(cell.x + right, 0, width - 1)
			if not outdoor_chars.contains(rows[row][col]):
				return false
	return true


func _build_mesh(cells: Array[Vector2i]) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := int(cells.size() * STREAKS_PER_CELL)
	for index in count:
		var cell := cells[rng.randi_range(0, cells.size() - 1)]
		var at := Vector3(cell.x + rng.randf(), 0.0, cell.y + rng.randf())
		var own := Vector2(rng.randf(), rng.randf_range(1.0 - SPEED_SPREAD, 1.0 + SPEED_SPREAD))
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv(corner)
			surface.set_uv2(own)
			surface.add_vertex(at)
	var result := surface.commit()
	# The shader lifts the streaks off the flat mesh, so it must not be culled by it.
	var bounds := result.get_aabb()
	bounds.size.y = HEIGHT + 1.0
	result.custom_aabb = bounds
	return result
