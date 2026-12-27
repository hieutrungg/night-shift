class_name IndustrialGraphics
extends RefCounted
## Primitive rigs keep collision and monster logic independent of model imports.

enum Finish { METAL, TEXTILE, WOOD, WORKWEAR }

const GRAIN_SIZE: int = 128
const SURFACE_DIR: String = "res://assets/textures/generated/"
static var _grain: Dictionary[Finish, Texture2D] = {}


static func material(colour: Color, glow: float = 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = colour
	surface.roughness = 0.85
	if glow > 0.0:
		surface.emission_enabled = true
		surface.emission = colour
		surface.emission_energy_multiplier = glow
	return surface


static func textured_material(colour: Color, finish: Finish) -> StandardMaterial3D:
	if not _grain.has(finish):
		_grain[finish] = _make_grain(finish)
	var surface := material(colour)
	surface.albedo_texture = _grain[finish]
	return surface


## A generated surface wrapped around the shape itself, so boxes and rods of any
## size keep the same scale. `world` lines it up with the building instead.
static func surface(id: String, metres_per_tile: float, tint: Color = Color.WHITE,
		world: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = tint
	result.albedo_texture = load(SURFACE_DIR + id + "_color.jpg") as Texture2D
	result.normal_enabled = true
	result.normal_texture = load(SURFACE_DIR + id + "_normal.jpg") as Texture2D
	result.roughness_texture = load(SURFACE_DIR + id + "_rough.jpg") as Texture2D
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	result.uv1_triplanar = true
	result.uv1_world_triplanar = world
	result.uv1_scale = Vector3.ONE / metres_per_tile
	return result


## Replaces every still mesh under `root` with one mesh, a surface per material.
static func merge(root: Node3D, shadows: bool = true) -> MeshInstance3D:
	var tools: Dictionary[Material, SurfaceTool] = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var place := ModelBounds.relative_transform(root, part)
		for index in part.mesh.get_surface_count():
			var look := part.get_active_material(index)
			if not tools.has(look):
				tools[look] = SurfaceTool.new()
			tools[look].append_from(part.mesh, index, place)
	for child in root.get_children():
		root.remove_child(child)
		child.free()
	var merged := ArrayMesh.new()
	for look: Material in tools:
		tools[look].commit(merged)
		merged.surface_set_material(merged.get_surface_count() - 1, look)
	var result := _place(root, Vector3.ZERO, merged)
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result


static func _make_grain(finish: Finish) -> Texture2D:
	var image := Image.create_empty(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 201 + int(finish) * 13
	noise.frequency = 0.12
	for y in GRAIN_SIZE:
		for x in GRAIN_SIZE:
			var sample := noise.get_noise_2d(x, y)
			var tint := _grain_value(finish, x, y, sample)
			image.set_pixel(x, y, Color(tint, tint, tint))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _grain_value(finish: Finish, x: int, y: int, sample: float) -> float:
	match finish:
		Finish.METAL:
			var scratch := 0.12 if (x * 13 + y * 3) % 83 < 2 else 0.0
			return clampf(0.81 + sample * 0.23 + scratch, 0.42, 1.0)
		Finish.TEXTILE:
			var thread := float((x % 4 == 0) != (y % 4 == 0)) * 0.075
			return clampf(0.83 + sample * 0.19 + thread, 0.55, 1.0)
		Finish.WORKWEAR:
			var weave := 0.035 if (x + y) % 4 < 2 else -0.025
			return clampf(0.87 + sample * 0.09 + weave, 0.72, 1.0)
		_:
			var streak := sin(y * 0.42 + sample * 2.3 + sin(x * 0.09) * 0.8)
			return clampf(0.86 + streak * 0.09 + sample * 0.12, 0.60, 1.0)


static func box(parent: Node3D, at: Vector3, size: Vector3, surface: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = surface
	return _place(parent, at, mesh)


## An octagonal profile with a raised face. The caller owns any collision.
static func bezel(parent: Node3D, at: Vector3, size: Vector3, corner: float,
		surface: StandardMaterial3D) -> MeshInstance3D:
	var half := Vector2(size.x, size.y) * 0.5
	var cut := minf(corner, minf(half.x, half.y) * 0.6)
	var rim := minf(cut * 0.45, size.z * 0.23)
	var face := _octagonal_profile(half - Vector2.ONE * rim, cut - rim)
	var edge := _octagonal_profile(half, cut)
	var front := size.z * 0.5
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	for index in face.size():
		var next := (index + 1) % face.size()
		_bezel_triangle(mesh, Vector3(0, 0, front), _profile_vertex(face[next], front),
			_profile_vertex(face[index], front), size)
		_bezel_triangle(mesh, Vector3(0, 0, -front), _profile_vertex(face[index], -front),
			_profile_vertex(face[next], -front), size)
		_bezel_strip(mesh, face, front, edge, front - rim, index, next, size)
		_bezel_strip(mesh, edge, front - rim, edge, rim - front, index, next, size)
		_bezel_strip(mesh, edge, rim - front, face, -front, index, next, size)
	mesh.generate_normals()
	# merge() drops shapes without an index as soon as it meets one that has it.
	mesh.index()
	mesh.set_material(surface)
	return _place(parent, at, mesh.commit())


static func _octagonal_profile(half: Vector2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(half.x - cut, half.y), Vector2(cut - half.x, half.y),
		Vector2(-half.x, half.y - cut), Vector2(-half.x, cut - half.y),
		Vector2(cut - half.x, -half.y), Vector2(half.x - cut, -half.y),
		Vector2(half.x, cut - half.y), Vector2(half.x, half.y - cut),
	])


static func _profile_vertex(at: Vector2, depth: float) -> Vector3:
	return Vector3(at.x, at.y, depth)


static func _bezel_strip(mesh: SurfaceTool, front: PackedVector2Array, front_z: float,
		back: PackedVector2Array, back_z: float, index: int, next: int, size: Vector3) -> void:
	var a := _profile_vertex(front[index], front_z)
	var b := _profile_vertex(front[next], front_z)
	var c := _profile_vertex(back[next], back_z)
	var d := _profile_vertex(back[index], back_z)
	_bezel_triangle(mesh, a, b, c, size)
	_bezel_triangle(mesh, a, c, d, size)


static func _bezel_triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, size: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		var uv := Vector2(point.x / size.x + point.z / size.z * 0.20, point.y / size.y) + Vector2(0.5, 0.5)
		_uv_vertex(mesh, point, uv)


static func ellipsoid(parent: Node3D, at: Vector3, size: Vector3, surface: StandardMaterial3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 7
	mesh.material = surface
	var part := _place(parent, at, mesh)
	part.scale = size
	return part


static func rod(parent: Node3D, start: Vector3, end: Vector3, bottom: float, top: float,
		surface: StandardMaterial3D, segments: int = 10) -> MeshInstance3D:
	var direction := end - start
	var mesh := CylinderMesh.new()
	mesh.height = direction.length()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.radial_segments = segments
	mesh.rings = 0
	mesh.material = surface
	var part := _place(parent, (start + end) * 0.5, mesh)
	part.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return part


## A double-sided folded panel made from two edges with matching point counts.
static func cloth_panel(parent: Node3D, left: PackedVector3Array, right: PackedVector3Array,
		surface: StandardMaterial3D) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in left.size() - 1:
		var top := float(index) * 0.28
		var bottom := float(index + 1) * 0.28
		_uv_vertex(mesh, left[index], Vector2(0.0, top))
		_uv_vertex(mesh, right[index], Vector2(0.48, top))
		_uv_vertex(mesh, left[index + 1], Vector2(0.0, bottom))
		_uv_vertex(mesh, right[index], Vector2(0.48, top))
		_uv_vertex(mesh, right[index + 1], Vector2(0.48, bottom))
		_uv_vertex(mesh, left[index + 1], Vector2(0.0, bottom))
	mesh.generate_normals()
	mesh.index()
	mesh.set_material(surface)
	return _place(parent, Vector3.ZERO, mesh.commit())


static func _uv_vertex(mesh: SurfaceTool, vertex: Vector3, uv: Vector2) -> void:
	mesh.set_uv(uv)
	mesh.add_vertex(vertex)


static func _place(parent: Node3D, at: Vector3, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


static func sign(parent: Node3D, at: Vector3, key: String, turn: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = key
	label.font_size = 48
	label.pixel_size = 0.0028
	label.outline_size = 11
	label.modulate = Color(1.0, 0.91, 0.69)
	label.position = at
	label.rotation.y = turn
	parent.add_child(label)
	return label


static func plaque(parent: Node3D, at: Vector3, key: String, width: float, pixel_size: float,
		turn: float = 0.0) -> void:
	var mount := Node3D.new()
	mount.position = at
	mount.rotation.y = turn
	parent.add_child(mount)
	var enamel := material(Color("#26352f"))
	var fastener := material(Color("#8e8e76"))
	bezel(mount, Vector3.ZERO, Vector3(width, 0.154, 0.034), 0.023, enamel)
	for side: float in [-1.0, 1.0]:
		var x := side * (width * 0.5 - 0.028)
		rod(mount, Vector3(x, 0, 0.016), Vector3(x, 0, 0.023), 0.009, 0.008, fastener, 8)
	var lettering := IndustrialGraphics.sign(mount, Vector3(0, 0, 0.021), key)
	lettering.pixel_size = pixel_size
	lettering.outline_size = 5
