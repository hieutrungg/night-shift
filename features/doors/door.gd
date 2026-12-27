class_name Door
extends Node3D
## Hinged door. The root sits at the hinge on the floor; the panel extends
## along local +X. Rotates the Hinge node to open.
## The host decides: players ask with request_set_open(), the host checks
## distance and tells every peer the result.

signal toggled(is_open: bool)

const GROUP: StringName = &"doors"
const WEDGE_SIZE: Vector3 = Vector3(0.18, 0.055, 0.22)
const WEDGE_POSITION: Vector3 = Vector3(0.82, 0.03, 0.11)

@export var open_angle_deg: float = 95.0
@export var swing_time: float = 0.45
@export var starts_open: bool = false

var is_open: bool = false
## Looks, set by the level before the door enters the tree (see SiteStyle).
var leaf: String = "door_office"
var leaf_tint: Color = Color.WHITE
var frame_colour: Color = Color("#4a3627")
## Optional guard for a door managed by the active site's controller.
var host_request_filter: Callable

var _tween: Tween
var _wedge: MeshInstance3D = null

@onready var _hinge: Node3D = $Hinge
@onready var _panel: Node3D = $Hinge/Panel
@onready var _interactable: Interactable = $Hinge/Panel/Interactable
@onready var _sound: AudioStreamPlayer3D = $Hinge/Panel/Sound
@onready var _frame_mesh: MeshInstance3D = $Frame
@onready var _panel_mesh: MeshInstance3D = $Hinge/PanelMesh


func _ready() -> void:
	add_to_group(GROUP)
	_frame_mesh.mesh = DoorModel.frame_mesh()
	_frame_mesh.material_override = DoorModel.frame_material(frame_colour)
	_panel_mesh.mesh = DoorModel.panel_mesh(leaf, leaf_tint)
	if starts_open:
		is_open = true
		_hinge.rotation.y = deg_to_rad(open_angle_deg)
	_interactable.interacted.connect(_on_interacted)
	_update_prompt()


## Asks the host to open or close the door for the local player.
func request_set_open(open: bool) -> void:
	_request_set_open.rpc_id(1, open)


## Host only: opens the door without a player request (the monster pushes it).
func open_by_host() -> void:
	if multiplayer.is_server() and not is_open:
		_apply_open.rpc(true)


func close_by_host() -> void:
	if multiplayer.is_server() and is_open and not is_instance_valid(_wedge):
		_apply_open.rpc(false)


## Centre of the panel (in the doorway while closed).
func get_panel_position() -> Vector3:
	return _panel.global_position


func get_swing_angle_deg() -> float:
	return rad_to_deg(_hinge.rotation.y)


func can_wedge() -> bool:
	return is_open and not is_instance_valid(_wedge)


func hold_open_by_host() -> void:
	if not multiplayer.is_server() or not can_wedge():
		return
	_set_wedged.rpc(true)
	get_tree().create_timer(GameConfig.WEDGE_DURATION_SEC, false).timeout.connect(_expire_wedge)


func _expire_wedge() -> void:
	if not multiplayer.is_server():
		return
	_set_wedged.rpc(false)


@rpc("authority", "call_local", "reliable")
func _set_wedged(wedged: bool) -> void:
	if wedged:
		_wedge = MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = WEDGE_SIZE
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.96, 0.59, 0.14)
		mesh.material = material
		_wedge.mesh = mesh
		_wedge.position = WEDGE_POSITION
		_hinge.add_child(_wedge)
	elif is_instance_valid(_wedge):
		_wedge.queue_free()
		_wedge = null
	_update_prompt()


# The wanted state (not "toggle") is sent so two players pressing at once
# don't cancel each other out.
@rpc("any_peer", "call_local", "reliable")
func _request_set_open(open: bool) -> void:
	if not multiplayer.is_server():
		return
	if open == is_open or is_instance_valid(_wedge):
		return
	var player := Player.find_by_peer(get_tree(), multiplayer.get_remote_sender_id())
	if player == null or player.is_dead:
		return
	if player.global_position.distance_to(_panel.global_position) > GameConfig.INTERACT_MAX_DISTANCE:
		return
	if host_request_filter.is_valid() and host_request_filter.call(player, open) != true:
		return
	_apply_open.rpc(open)


@rpc("authority", "call_local", "reliable")
func _apply_open(open: bool) -> void:
	_set_open(open)


func _set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	# Physics process mode keeps the AnimatableBody3D in sync with collisions.
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var target_angle := deg_to_rad(open_angle_deg) if is_open else 0.0
	_tween.tween_property(_hinge, "rotation:y", target_angle, swing_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_sound.stream = Sfx.door_open() if is_open else Sfx.door_close()
	_sound.play()
	_update_prompt()
	toggled.emit(is_open)


func _on_interacted(_player: Player) -> void:
	request_set_open(not is_open)


func _update_prompt() -> void:
	if is_instance_valid(_wedge):
		_interactable.prompt_key = "HUD_DOOR_WEDGED"
	else:
		_interactable.prompt_key = "HUD_CLOSE_DOOR" if is_open else "HUD_OPEN_DOOR"
