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

var lane: Rect2
var den: Vector3
var _target: Item
var _strike_at: Vector3
var _slots_used: int = 0
var _left_jaw: Node3D
var _right_jaw: Node3D
var _feet: Array[Node3D] = []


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


func build_rig() -> void:
	var hide := IndustrialGraphics.textured_material(Color(0.34, 0.26, 0.15), IndustrialGraphics.Finish.TEXTILE)
	var strap := IndustrialGraphics.textured_material(Color(0.71, 0.46, 0.18), IndustrialGraphics.Finish.TEXTILE)
	var iron := IndustrialGraphics.textured_material(Color(0.38, 0.33, 0.27), IndustrialGraphics.Finish.METAL)
	iron.metallic = 0.44
	iron.roughness = 0.68
	var soot := IndustrialGraphics.material(Color(0.073, 0.067, 0.054))
	var eye := IndustrialGraphics.material(Color(1.0, 0.55, 0.13), 1.04)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0.0, 0.64, 0.17), Vector3(0.91, 0.64, 1.25), hide)
	IndustrialGraphics.ellipsoid(_rig, Vector3(0.0, 0.44, -0.11), Vector3(0.71, 0.32, 0.87), soot)
	for z: float in [-0.16, 0.15, 0.46]:
		IndustrialGraphics.rod(_rig, Vector3(0.0, 0.65, z - 0.028), Vector3(0.0, 0.65, z + 0.028),
			0.48, 0.46, strap, 14).scale.z = 0.66
		IndustrialGraphics.box(_rig, Vector3(0.25, 0.86, z), Vector3(0.086, 0.09, 0.085), iron)
	var shield := IndustrialGraphics.box(_rig, Vector3(0.0, 0.60, -0.45), Vector3(0.62, 0.29, 0.11), iron)
	shield.rotation.x = -0.24
	IndustrialGraphics.box(_rig, Vector3(0.0, 0.54, -0.519), Vector3(0.45, 0.095, 0.045), soot)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.3, 0.45]:
			_feet.append(_make_leg(side, z, iron, soot))
		IndustrialGraphics.ellipsoid(_rig, Vector3(side * 0.19, 0.665, -0.515), Vector3(0.135, 0.100, 0.060), soot)
		IndustrialGraphics.ellipsoid(_rig, Vector3(side * 0.19, 0.665, -0.544), Vector3(0.088, 0.044, 0.026), eye)
		IndustrialGraphics.rod(_rig, Vector3(side * 0.32, 0.87, 0.39),
			Vector3(side * 0.45, 0.57, -0.34), 0.03, 0.019, soot)
	_left_jaw = _make_jaw(-1.0, iron, soot)
	_right_jaw = _make_jaw(1.0, iron, soot)


func _make_leg(side: float, z: float, iron: StandardMaterial3D, soot: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.35, 0.56, z)
	_rig.add_child(pivot)
	var knee := Vector3(side * 0.24, -0.22, 0.1 if z > 0.0 else -0.13)
	var ankle := Vector3(side * 0.16, -0.47, -0.08)
	IndustrialGraphics.ellipsoid(pivot, Vector3.ZERO, Vector3(0.25, 0.24, 0.24), soot)
	IndustrialGraphics.rod(pivot, Vector3.ZERO, knee, 0.103, 0.074, iron, 8)
	IndustrialGraphics.ellipsoid(pivot, knee, Vector3(0.18, 0.18, 0.16), soot)
	IndustrialGraphics.rod(pivot, knee, ankle, 0.066, 0.091, iron, 8)
	IndustrialGraphics.box(pivot, ankle + Vector3(0.0, -0.045, -0.04), Vector3(0.23, 0.085, 0.34), soot)
	return pivot


func _make_jaw(side: float, iron: StandardMaterial3D, soot: StandardMaterial3D) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "JawLeft" if side < 0.0 else "JawRight"
	hinge.position = Vector3(side * 0.34, 0.4, -0.37)
	_rig.add_child(hinge)
	IndustrialGraphics.rod(hinge, Vector3(0.0, -0.095, 0.0), Vector3(0.0, 0.11, 0.0), 0.14, 0.14, soot)
	IndustrialGraphics.box(hinge, Vector3(0.0, 0.0, -0.34), Vector3(0.21, 0.13, 0.70), iron)
	var tip := IndustrialGraphics.box(hinge, Vector3(-side * 0.12, -0.025, -0.71), Vector3(0.37, 0.10, 0.19), iron)
	tip.rotation.y = side * 0.31
	for index in 3:
		IndustrialGraphics.box(hinge, Vector3(-side * 0.103, -0.015, -0.29 - index * 0.124),
			Vector3(0.084, 0.098, 0.046), soot).rotation.y = side * 0.4
	IndustrialGraphics.rod(hinge, Vector3(0.04 * side, 0.075, -0.10), Vector3(0.04 * side, 0.075, -0.56), 0.029, 0.022, soot)
	return hinge


func update_pose() -> void:
	var spread := 0.1
	if phase == State.WARNING:
		spread = 0.42 + sin(elapsed * 16.0) * 0.13
	elif phase == State.LUNGING:
		spread = 0.48
	var stepping := phase in [State.LUNGING, State.HAULING, State.RECOVERING]
	_left_jaw.rotation.y = spread
	_right_jaw.rotation.y = -spread
	var strike := sin(elapsed * 16.0) * 0.10 if phase == State.WARNING else 0.0
	_left_jaw.rotation.x = strike
	_right_jaw.rotation.x = strike
	_rig.position.y = sin(elapsed * 13.0) * 0.065 if stepping else 0.0
	for index in _feet.size():
		_feet[index].rotation.x = sin(elapsed * 13.0 + float(index % 2) * PI) * 0.26 if stepping else 0.0


func phase_changed() -> void:
	if phase == State.WARNING:
		Sfx.play_at(self, Sfx.cargo_knock(), global_position, 1.0)
	elif phase == State.HAULING:
		Sfx.play_at(self, Sfx.thud(), global_position)
