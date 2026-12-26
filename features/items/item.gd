class_name Item
extends RigidBody3D
## A loot object, spawned by the host through the level's MultiplayerSpawner.
## The host decides who holds it and runs its physics; clients keep it frozen
## and copy `synced_transform`. While held it has no collision and every peer
## moves it to the holder's hold point locally (smoother than syncing it).

signal work_order_status_changed

const NO_HOLDER: int = 0
## Caps the drop push a client may ask for.
const MAX_DROP_PUSH: float = 3.0
## Held loot is drawn smaller so big things (radio, speaker) do not cover the view.
const HELD_SCALE: float = 0.7
## Bulky loot stays bigger in hand: it is meant to be in the way.
const BULKY_HELD_SCALE: float = 0.85
## Loot glows faintly so it can be spotted in dark rooms (share of its colour).
const GLOW_ENERGY: float = 0.15
const MALLET_REST: Vector3 = Vector3(-16.0, -11.0, -19.0)
const MALLET_STRIKE: Vector3 = Vector3(-58.0, 38.0, 28.0)

@export var data: ItemData

## Peer id of the player holding this item, or NO_HOLDER.
var holder_id: int = NO_HOLDER
var holder_revision: int = 0
var work_order_target: bool = false
var work_order_verified: bool = false:
	set(value):
		if work_order_verified == value:
			return
		work_order_verified = value
		if is_instance_valid(_work_order_marker):
			_refresh_work_order_tag()
		work_order_status_changed.emit()
var carried_by_monster: bool = false
var was_dropped: bool = false
## Written by the host while the item is loose; the synchronizer copies it.
var synced_transform: Transform3D = Transform3D.IDENTITY:
	set(value):
		synced_transform = value
		if is_inside_tree() and not multiplayer.is_server() and holder_id == NO_HOLDER:
			global_transform = value

var _follow_target: Node3D = null
## Holds the model so it can be shrunk while held without moving its centre.
var _visual: Node3D = null
var _default_layer: int = 1
var _work_order_marker: Node3D
var _work_order_tag: Label3D
var _work_order_badge: StandardMaterial3D
var _swing: Tween

@onready var _mesh_instance: MeshInstance3D = $Mesh
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _interactable: Interactable = $Interactable
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	if data == null:
		data = ItemData.new()
	_default_layer = collision_layer
	process_priority = 1
	_build_shape()
	if work_order_target and DisplayServer.get_name() != "headless":
		_build_work_order_tag()
	_interactable.prompt_subject_key = data.name_key
	_interactable.condition = _can_be_picked_up_by
	_interactable.interacted.connect(_on_interacted)
	if multiplayer.is_server():
		synced_transform = global_transform
	else:
		freeze = true


func _exit_tree() -> void:
	# Runs on every peer when the host frees the item (deposit, new round).
	if holder_id == NO_HOLDER:
		return
	var player := Player.find_by_peer(get_tree(), holder_id)
	if player != null and player.held_item == self:
		player.set_held_item(null)


func _process(_delta: float) -> void:
	# Every drawn frame, after the holder moved its view, so held loot does not shake.
	_follow_holder()


func _physics_process(_delta: float) -> void:
	if holder_id != NO_HOLDER:
		_follow_holder()
		return
	if multiplayer.is_server() and not global_transform.is_equal_approx(synced_transform):
		synced_transform = global_transform


func _follow_holder() -> void:
	if holder_id != NO_HOLDER and is_instance_valid(_follow_target):
		global_transform = _follow_target.global_transform


func is_held() -> bool:
	return holder_id != NO_HOLDER


func play_mallet_swing() -> void:
	if not data.melee or _visual == null:
		return
	_stop_mallet_swing()
	_swing = create_tween()
	_swing.tween_property(_visual, "rotation_degrees", MALLET_STRIKE, 0.11).set_trans(Tween.TRANS_QUAD)
	_swing.tween_property(_visual, "rotation_degrees", MALLET_REST, 0.24)


func hide_work_order_tag() -> void:
	if is_instance_valid(_work_order_marker):
		_work_order_marker.hide()


## Asks the host to give this item to the local player.
func request_pick_up() -> void:
	_request_pick_up.rpc_id(1)


## Asks the host to drop this item, placed at `at` and pushed by `push`.
func request_drop(at: Transform3D, push: Vector3) -> void:
	_request_drop.rpc_id(1, at, push)


## Host only: removes the item from the match; the spawner removes it on clients.
func consume() -> void:
	if not multiplayer.is_server():
		return
	queue_free()


## Host only: drop the item where it is, e.g. when its holder disconnects.
func force_release() -> void:
	if not multiplayer.is_server() or holder_id == NO_HOLDER:
		return
	_release.rpc(global_transform, Vector3.ZERO)


## The host transfers the existing item and clears any player's grip atomically.
func set_monster_carry(carrying: bool, at: Vector3) -> void:
	if not multiplayer.is_server() or is_queued_for_deletion() or carrying == carried_by_monster:
		return
	_set_monster_carry.rpc(carrying, Transform3D(global_basis, at))


@rpc("any_peer", "call_local", "reliable")
func _request_pick_up() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := Player.find_by_peer(get_tree(), sender)
	# First request wins: a second player asking for the same item is refused here.
	if player == null or player.is_dead or player.seat_index >= 0 or is_queued_for_deletion() or not _can_be_picked_up_by(player):
		return
	if player.global_position.distance_to(global_position) > GameConfig.INTERACT_MAX_DISTANCE:
		return
	_set_holder.rpc(sender)


@rpc("any_peer", "call_local", "reliable")
func _request_drop(at: Transform3D, push: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if holder_id != sender:
		return
	var player := Player.find_by_peer(get_tree(), sender)
	if player != null and player.global_position.distance_to(at.origin) > GameConfig.INTERACT_MAX_DISTANCE:
		at.origin = player.get_hold_point().global_position
	_release.rpc(at, push.limit_length(MAX_DROP_PUSH))


@rpc("authority", "call_local", "reliable")
func _set_holder(peer_id: int) -> void:
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null:
		return
	holder_id = peer_id
	holder_revision += 1
	was_dropped = false
	_follow_target = player.get_hold_point(data.bulky)
	freeze = true
	collision_layer = 0
	_interactable.enabled = false
	player.set_held_item(self)
	_set_visual_scale(BULKY_HELD_SCALE if data.bulky else HELD_SCALE)
	if data.melee and _visual != null:
		_visual.rotation_degrees = MALLET_REST
	_refresh_tag_visibility()
	_sound.stream = Sfx.pickup()
	_sound.play()


@rpc("authority", "call_local", "reliable")
func _release(at: Transform3D, push: Vector3) -> void:
	var player := Player.find_by_peer(get_tree(), holder_id)
	holder_id = NO_HOLDER
	was_dropped = true
	_follow_target = null
	global_transform = at
	collision_layer = _default_layer
	_interactable.enabled = true
	if player != null and player.held_item == self:
		player.set_held_item(null)
	_sound.stream = Sfx.item_drop()
	_set_visual_scale(1.0)
	_stop_mallet_swing()
	if data.melee and _visual != null:
		_visual.rotation = Vector3.ZERO
	_refresh_tag_visibility()
	_sound.play()
	if not multiplayer.is_server():
		return
	synced_transform = at
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	apply_central_impulse(push * mass)


@rpc("authority", "call_local", "reliable")
func _set_monster_carry(carrying: bool, at: Transform3D) -> void:
	if holder_id != NO_HOLDER:
		var player := Player.find_by_peer(get_tree(), holder_id)
		if player != null and player.held_item == self:
			player.set_held_item(null)
	holder_id = NO_HOLDER
	_follow_target = null
	carried_by_monster = carrying
	was_dropped = false
	freeze = carrying or not multiplayer.is_server()
	collision_layer = 0 if carrying else _default_layer
	_interactable.enabled = not carrying
	global_transform = at
	_set_visual_scale(1.0)
	_refresh_tag_visibility()
	if multiplayer.is_server():
		synced_transform = at
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if not carrying:
			sleeping = false


func _build_shape() -> void:
	mass = data.mass
	# Each instance gets its own shape so sizes don't leak between items.
	var shape := BoxShape3D.new()
	_collision.shape = shape
	if data.has_model():
		shape.size = _add_model()
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = data.color
	material.roughness = 0.7
	var mesh := BoxMesh.new()
	mesh.size = data.size
	mesh.material = material
	_mesh_instance.mesh = mesh
	shape.size = data.size


## Adds the loot model centred on the body (so it spins and is held around its
## middle) and returns the size of its box.
func _add_model() -> Vector3:
	var model := data.instantiate_model()
	var box := ModelBounds.local_aabb(model)
	var scaled := AABB(box.position * model.scale, box.size * model.scale)
	model.position = -scaled.get_center()
	LootGlow.apply(model, GLOW_ENERGY)
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.add_child(model)
	add_child(_visual)
	return scaled.size


func _build_work_order_tag() -> void:
	var shape := _collision.shape as BoxShape3D
	var mount: Node3D = _visual if _visual != null else _mesh_instance
	_work_order_marker = Node3D.new()
	_work_order_marker.name = "WorkOrderMark"
	mount.add_child(_work_order_marker)
	_work_order_badge = IndustrialGraphics.material(Color.WHITE, 0.08)
	var backing := IndustrialGraphics.material(Color("#253030"))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * shape.size.x * 0.24, -shape.size.y * 0.07, side * (shape.size.z * 0.5 + 0.005))
		IndustrialGraphics.bezel(_work_order_marker, at, Vector3(0.132, 0.078, 0.013), 0.014, backing)
		IndustrialGraphics.bezel(_work_order_marker, at + Vector3(0, 0, side * 0.007),
			Vector3(0.111, 0.060, 0.009), 0.010, _work_order_badge)
		for offset: float in [-0.025, -0.007, 0.015]:
			IndustrialGraphics.box(_work_order_marker, at + Vector3(offset, 0, side * 0.012),
				Vector3(0.008, 0.032, 0.003), backing)
	_work_order_tag = IndustrialGraphics.sign(_work_order_marker, Vector3.UP * (shape.size.y * 0.5 + 0.14), "")
	_work_order_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_work_order_tag.pixel_size = 0.00096
	_work_order_tag.outline_size = 12
	_refresh_work_order_tag()


func _refresh_work_order_tag() -> void:
	_work_order_tag.text = "WORLD_WORK_ORDER_READY" if work_order_verified else "WORLD_WORK_ORDER_TAG"
	_work_order_tag.modulate = Color("#b8ebcf") if work_order_verified else Color("#f3d484")
	_work_order_badge.albedo_color = Color("#6cb18d") if work_order_verified else Color("#c08a3b")
	_work_order_badge.emission = _work_order_badge.albedo_color


func _refresh_tag_visibility() -> void:
	if is_instance_valid(_work_order_tag):
		_work_order_tag.visible = holder_id != multiplayer.get_unique_id()


func _can_be_picked_up_by(player: Player) -> bool:
	return holder_id == NO_HOLDER and not carried_by_monster and player.held_item == null


func _on_interacted(_player: Player) -> void:
	request_pick_up()


func _set_visual_scale(factor: float) -> void:
	if _visual != null:
		_visual.scale = Vector3.ONE * factor


func _stop_mallet_swing() -> void:
	if _swing != null:
		_swing.kill()
		_swing = null
