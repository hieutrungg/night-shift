class_name CargoJaw
extends IndustrialThreat
## Only handled loot draws the jaw into the marked warehouse lane.

signal cargo_delivered(item: Item)

enum State { DORMANT, WATCHING, WARNING, LUNGING, HAULING, RECOVERING }

const WARNING_SEC: float = 1.2
const SOLO_WARNING_SEC: float = 1.75
const LUNGE_SPEED: float = 7.8
const LUNGE_LIMIT: float = 2.3
const HAUL_SPEED: float = 3.6
const HAUL_LIMIT: float = 6.0
const RECOVERY_SEC: float = 3.5
const GRAB_REACH: float = 0.85
const BITE_REACH: float = 0.95
const CARRY_HEIGHT: float = 0.6
const ARMORED_HITS: int = 4
## Its own ribs, torn open to both sides, are the jaws. Points of the right one.
const JAW_HINGE: Vector3 = Vector3(0.10, 0.58, -0.20)
const JAW_CURVE: Array[Vector3] = [
	Vector3.ZERO, Vector3(0.10, 0.03, -0.14), Vector3(0.15, 0.03, -0.32),
	Vector3(0.12, 0.0, -0.50), Vector3(0.03, -0.05, -0.68),
]
const JAW_THICKNESS: PackedFloat32Array = [0.085, 0.074, 0.058, 0.036, 0.004]
## A jaw is a peeled-back side of the chest: tall and thin, not a round tentacle.
const JAW_SECTION: Vector2 = Vector2(0.55, 1.25)
const JAW_SMOOTHING: int = 4
const MOUTH_CENTRE: Vector3 = Vector3(0.0, 0.58, -0.30)
const MOUTH_RADIUS: Vector2 = Vector2(0.135, 0.165)
## What joins the chest to the mouth.
const NECK_PATH: Array[Vector3] = [Vector3(0.0, 0.57, 0.02), Vector3(0.0, 0.58, -0.10), Vector3(0.0, 0.58, -0.20), Vector3(0.0, 0.58, -0.29)]
const NECK_THICKNESS: PackedFloat32Array = [0.10, 0.145, 0.15, 0.15]
const LIP_POINTS: int = 72
const LIP_THICKNESS: float = 0.021
const LIP_SECTION: Vector2 = Vector2(1.7, 0.75)
## Strips of skin hanging off the lip.
const SHREDS: int = 23
const SHRED_LENGTH: float = 0.15
const SHRED_POINTS: int = 6
const FLESH_SIDES: int = 12
## Metres of flesh per picture.
const FLESH_TILE: float = 0.35
const RIBS_PER_JAW: int = 9
const RIB_LENGTH: float = 0.24
const RIB_SEGMENTS: int = 4
const HAND_PLACE: Vector3 = Vector3(0.50, 0.06, -0.34)
const FOOT_PLACE: Vector3 = Vector3(0.44, 0.08, 0.72)
const STEP_LENGTH: float = 0.42
const STEP_LIFT: float = 0.12

var lane: Rect2
var den: Vector3
var _target: Item
var _strike_at: Vector3
var _slots_used: int = 0
var _left_jaw: Node3D
var _right_jaw: Node3D
var _body: FleshFigure
var _flesh: StandardMaterial3D
var _bone: StandardMaterial3D


func begin_hunt() -> void:
	publish(State.WATCHING)


func hunt(delta: float) -> void:
	match phase:
		State.WATCHING: _watch_lane()
		State.WARNING: _warn()
		State.LUNGING: _lunge(delta)
		State.HAULING: _haul(delta)
		State.RECOVERING:
			if move_towards(den, HAUL_SPEED, delta) and elapsed >= RECOVERY_SEC:
				publish(State.WATCHING)


func end_hunt() -> void:
	_drop_cargo()
	_target = null
	super.end_hunt()


func melee_hit_count() -> int:
	return ARMORED_HITS


func release_on_defeat() -> void:
	if not multiplayer.is_server():
		return
	if _has_target() and _target.carried_by_monster:
		_target.set_monster_carry(false, _carry_point())
	_target = null


func _watch_lane() -> void:
	var closest := INF
	for item in level.get_items():
		if item.is_queued_for_deletion() or item.carried_by_monster or not item.data.is_loot():
			continue
		if not (item.is_held() or item.was_dropped) or not _in_lane(item.global_position):
			continue
		var distance := global_position.distance_squared_to(item.global_position)
		if distance < closest and clear_to(item.global_position):
			closest = distance
			_target = item
	if is_instance_valid(_target):
		_strike_at = _target.global_position
		face(_strike_at)
		publish(State.WARNING, true)


func _warn() -> void:
	if not _has_target():
		_recover()
		return
	if _in_lane(_target.global_position):
		_strike_at = _target.global_position
		face(_strike_at)
	if elapsed >= (SOLO_WARNING_SEC if Net.is_solo else WARNING_SEC):
		publish(State.LUNGING, true)


func _lunge(delta: float) -> void:
	var reached := move_towards(_strike_at, LUNGE_SPEED, delta)
	if _can_grab_target():
		_target.set_monster_carry(true, _carry_point())
		publish(State.HAULING)
		_check_bite()
	elif reached or elapsed >= LUNGE_LIMIT:
		_check_bite()
		_recover()


func _can_grab_target() -> bool:
	if not _has_target() or not _in_lane(_target.global_position):
		return false
	var offset := _target.global_position - global_position
	return Vector2(offset.x, offset.z).length_squared() <= GRAB_REACH * GRAB_REACH and clear_to(_target.global_position)


func _haul(delta: float) -> void:
	if not _has_target() or not _target.carried_by_monster:
		_recover()
		return
	var at_den := move_towards(den, HAUL_SPEED, delta)
	_target.global_position = _carry_point()
	if at_den or elapsed >= HAUL_LIMIT:
		_drop_cargo()
		if at_den:
			cargo_delivered.emit(_target)
		_recover()


func _check_bite() -> void:
	for player in level.get_players():
		if _in_lane(player.global_position) and can_catch(player, BITE_REACH):
			level.kill_player(player.get_peer_id())


func _drop_cargo() -> void:
	if _has_target() and _target.carried_by_monster:
		var slot := Vector3(0.5, CARRY_HEIGHT, (float(_slots_used % 4) - 1.5) * 0.65)
		_target.set_monster_carry(false, den + slot)
		_slots_used += 1


func _recover() -> void:
	_target = null
	publish(State.RECOVERING)


func _has_target() -> bool:
	return is_instance_valid(_target) and not _target.is_queued_for_deletion()


func _in_lane(point: Vector3) -> bool:
	return point.y < 2.0 and lane.has_point(Vector2(point.x, point.z))


func _carry_point() -> Vector3:
	return global_position + Vector3.UP * CARRY_HEIGHT - global_basis.z * 0.64


## A headless body on all fours; its ribs open like jaws where the head was.
func build_rig() -> void:
	_body = FleshFigure.new()
	_body.skin = "bound_flesh"
	_body.tint = Color(0.52, 0.46, 0.44)
	_body.roughness = 0.5
	_body.size = 1.08
	_body.arm_stretch = 1.25
	_body.finger_stretch = 1.45
	_body.headless = true
	_rig.add_child(_body)
	_flesh = IndustrialGraphics.surface("bound_flesh", 1.0, Color(0.50, 0.33, 0.30))
	_flesh.uv1_triplanar = false
	_bone = IndustrialGraphics.surface("scarred_skin", 0.4, Color(0.62, 0.55, 0.42))
	_build_throat()
	_left_jaw = _make_jaw(-1.0)
	_right_jaw = _make_jaw(1.0)


## The pit the ribs close over, where the neck was.
func _build_throat() -> void:
	_add_flesh(_rig, PackedVector3Array(NECK_PATH), NECK_THICKNESS, Vector3.UP, Vector2.ONE)
	var picture := StandardMaterial3D.new()
	picture.albedo_texture = load(IndustrialGraphics.SURFACE_DIR + "face_maw.png") as Texture2D
	picture.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	picture.albedo_color = Color(0.34, 0.27, 0.26)
	picture.roughness = 0.9
	picture.metallic_specular = 0.1
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.31, 0.31)
	mesh.material = picture
	var throat := MeshInstance3D.new()
	throat.mesh = mesh
	throat.position = MOUTH_CENTRE + Vector3.FORWARD * 0.01
	throat.rotation.y = PI
	_rig.add_child(throat)
	_build_lips()


## The torn edge of the neck: no two parts of it are equally wide, thick or far out.
func _build_lips() -> void:
	var lips := Node3D.new()
	_rig.add_child(lips)
	var path := PackedVector3Array()
	var girths := PackedFloat32Array()
	for index in LIP_POINTS + 1:
		var angle := TAU * index / LIP_POINTS
		path.append(_lip_point(angle))
		girths.append(LIP_THICKNESS * (1.0 + 0.30 * sin(angle * 5.0 + 2.0) + 0.25 * sin(angle * 13.0) + 0.16 * sin(angle * 23.0)))
	_add_flesh(lips, path, girths, Vector3.BACK, LIP_SECTION)
	for index in SHREDS:
		_add_shred(lips, TAU * (index + 0.35 * sin(index * 2.3)) / SHREDS, SHRED_LENGTH * (0.75 + 0.45 * sin(index * 4.1)))
	IndustrialGraphics.merge(lips)


func _lip_point(angle: float) -> Vector3:
	var reach := 1.0 + 0.09 * sin(angle * 3.0 + 0.6) + 0.05 * sin(angle * 7.0) + 0.03 * sin(angle * 17.0)
	return MOUTH_CENTRE + Vector3(cos(angle) * MOUTH_RADIUS.x * reach, sin(angle) * MOUTH_RADIUS.y * reach,
		0.03 * sin(angle * 2.0 + 1.0) + 0.014 * sin(angle * 9.0))


## Starts out of the lip and then gives in to gravity.
func _add_shred(parent: Node3D, angle: float, length: float) -> void:
	var path := PackedVector3Array([_lip_point(angle)])
	var girths := PackedFloat32Array([LIP_THICKNESS * 0.8])
	var outwards := Vector3(cos(angle), sin(angle), -0.9).normalized()
	for index in range(1, SHRED_POINTS):
		var share := float(index) / (SHRED_POINTS - 1)
		var heading := outwards.slerp(Vector3(outwards.x * 0.2, -1.0, -0.15).normalized(), share)
		path.append(path[-1] + heading * length / (SHRED_POINTS - 1))
		girths.append(LIP_THICKNESS * 0.8 * (1.0 - share) + 0.001)
	_add_flesh(parent, path, girths, Vector3.BACK, Vector2(1.0, 0.45))


## Uneven meat along `path`; `up` is the direction its section is measured from.
## The strands of the picture run around it, across the pull.
func _add_flesh(parent: Node3D, path: PackedVector3Array, girths: PackedFloat32Array, up: Vector3, section: Vector2) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var closed := path[0].is_equal_approx(path[-1])
	var length := 0.0
	for index in path.size():
		var before := path[maxi(index - 1, 0)]
		var after := path[mini(index + 1, path.size() - 1)]
		if closed and (index == 0 or index == path.size() - 1):
			before = path[-2]
			after = path[1]
		length += path[index].distance_to(path[maxi(index - 1, 0)])
		var across := (after - before).cross(up).normalized()
		var rise := across.cross(after - before).normalized()
		for side in FLESH_SIDES + 1:
			var angle := TAU * side / FLESH_SIDES
			var lump := 1.0 + 0.13 * sin(angle * 3.0 + path[index].x * 41.0 + path[index].z * 27.0) \
				+ 0.08 * sin(angle * 5.0 - path[index].y * 53.0 - path[index].z * 61.0)
			mesh.set_uv(Vector2(length / FLESH_TILE, float(side) / FLESH_SIDES))
			mesh.add_vertex(path[index] + (across * cos(angle) * section.x + rise * sin(angle) * section.y) * girths[index] * lump)
	var row := FLESH_SIDES + 1
	for index in path.size() - 1:
		for side in FLESH_SIDES:
			var at := index * row + side
			for corner: int in [at, at + 1, at + row, at + 1, at + row + 1, at + row]:
				mesh.add_index(corner)
	mesh.deindex()
	mesh.generate_normals()
	mesh.generate_tangents()
	mesh.set_material(_flesh)
	var part := MeshInstance3D.new()
	part.mesh = mesh.commit()
	parent.add_child(part)


func _make_jaw(side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "JawLeft" if side < 0.0 else "JawRight"
	hinge.position = JAW_HINGE * Vector3(side, 1.0, 1.0)
	_rig.add_child(hinge)
	var parts := Node3D.new()
	hinge.add_child(parts)
	var mirror := Vector3(side, 1.0, 1.0)
	var path := PackedVector3Array()
	var girths := PackedFloat32Array()
	var last := JAW_CURVE.size() - 1
	for index in last * JAW_SMOOTHING + 1:
		var along := float(index) / JAW_SMOOTHING
		var from := mini(int(along), last - 1)
		var share := along - from
		path.append(mirror * JAW_CURVE[from].cubic_interpolate(JAW_CURVE[from + 1],
			JAW_CURVE[maxi(from - 1, 0)], JAW_CURVE[mini(from + 2, last)], share))
		girths.append(lerpf(JAW_THICKNESS[from], JAW_THICKNESS[from + 1], share))
	_add_flesh(parts, path, girths, Vector3.UP, JAW_SECTION)
	for index in RIBS_PER_JAW:
		_add_rib(parts, side, index)
	IndustrialGraphics.merge(parts)
	return hinge


## Ribs alternate up and down and curl over the gap towards the other jaw.
func _add_rib(parts: Node3D, side: float, index: int) -> void:
	var along := (0.5 + index) / (RIBS_PER_JAW + 0.5) * (JAW_CURVE.size() - 1)
	var segment := int(along)
	var at := JAW_CURVE[segment].lerp(JAW_CURVE[segment + 1], along - segment)
	var up := 1.0 if index % 2 == 0 else -1.0
	var length := RIB_LENGTH * (1.0 - 0.45 * absf(along / JAW_CURVE.size() - 0.35)) * (0.9 + 0.1 * sin(index * 2.7))
	var piece := length / RIB_SEGMENTS
	var girth := 0.015
	for step in RIB_SEGMENTS:
		# From straight out of the flesh to pointing across the mouth.
		var bend := lerpf(0.15, 1.9, float(step) / (RIB_SEGMENTS - 1))
		var next := at + Vector3(-sin(bend), cos(bend) * up, -0.25).normalized() * piece
		var end_girth := girth * 0.68
		IndustrialGraphics.rod(parts, at * Vector3(side, 1.0, 1.0), next * Vector3(side, 1.0, 1.0), girth, end_girth, _bone, 6)
		at = next
		girth = end_girth


func update_pose() -> void:
	var spread := 0.10 + sin(elapsed * 1.6) * 0.03
	if phase == State.WARNING:
		spread = 0.62 + sin(elapsed * 31.0) * 0.05
	elif phase == State.LUNGING:
		spread = 0.85
	elif phase == State.HAULING:
		spread = 0.26
	_left_jaw.rotation.y = lerpf(_left_jaw.rotation.y, spread, 0.3)
	_right_jaw.rotation.y = -_left_jaw.rotation.y
	# It hammers the floor with both jaws before it lunges.
	var strike := -absf(sin(elapsed * 8.0)) * 0.24 if phase == State.WARNING else 0.0
	_left_jaw.rotation.x = strike
	_right_jaw.rotation.x = strike
	_pose_crawl()


func _pose_crawl() -> void:
	var moving := phase in [State.LUNGING, State.HAULING, State.RECOVERING]
	var pace := elapsed * (2.4 if phase == State.LUNGING else 1.5)
	var sway := sin(pace * TAU) * 0.09 if moving else sin(elapsed * 1.6) * 0.015
	var crouch := 0.07 if phase == State.WARNING else 0.0
	_body.stand(Vector3(sway * 0.3, 0.56 - crouch, 0.42), Basis(Vector3.UP, sway) * Basis(Vector3.RIGHT, -1.48))
	for side: float in [FleshFigure.LEFT, FleshFigure.RIGHT]:
		var offset := 0.0 if side < 0.0 else 0.5
		_place_limb(FleshFigure.arm(side), side, HAND_PLACE, pace + offset, moving, Vector3(side, 1.1, 0.4))
		_place_limb(FleshFigure.leg(side), side, FOOT_PLACE, pace + offset + 0.5, moving, Vector3(side, 0.8, -0.6))


func _place_limb(limb: PackedStringArray, side: float, place: Vector3, cycle: float, moving: bool, bend: Vector3) -> void:
	var step := FleshFigure.step(cycle, STEP_LENGTH, STEP_LIFT) if moving else Vector2.ZERO
	_body.plant(limb, Vector3(place.x * side, place.y + step.y, place.z - step.x), bend)
	_body.aim(limb[2], limb[3], Vector3(side * 0.4, -0.12 - step.y, -1.0))


func phase_changed() -> void:
	if phase == State.WARNING:
		Sfx.play_at(self, Sfx.cargo_knock(), global_position, 1.0)
	elif phase == State.HAULING:
		Sfx.play_at(self, Sfx.thud(), global_position)
