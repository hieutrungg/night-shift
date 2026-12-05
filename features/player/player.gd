class_name Player
extends CharacterBody3D
## First-person controller: movement, mouse look, crouch, flashlight,
## interaction and carrying one item.
## The node is named after its peer id; that peer owns its movement and the
## MultiplayerSynchronizer copies it to everyone else.

signal held_item_changed(item: Item)
signal interact_prompt_changed(text: String)
signal died
signal supply_use_requested(supply: int, target: NodePath)

const GROUP: StringName = &"players"

@export var walk_speed: float = 3.5
@export var sprint_speed: float = 6.0
@export var crouch_speed: float = 1.8
@export var jump_velocity: float = 4.2
@export var acceleration: float = 12.0
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.1
@export var max_look_pitch_deg: float = 85.0
@export var drop_distance: float = 0.6
@export var drop_push: float = 1.5
## Walking speed while carrying bulky loot with both hands (no sprint, no jump).
@export var bulky_carry_speed: float = 1.1

var held_item: Item = null
## Assigned by the host in the player spawn payload.
var crew_slot: int = 0
## Logbook mark on the sleeve (Profile.Mark), from the spawn payload.
var mark: int = 0
## Set on every peer by the host (see GreyboxLevel.kill_player).
var is_dead: bool = false
var seat_index: int = -1:
	set(value):
		seat_index = value
		if is_node_ready():
			_footsteps.set_boarded(value >= 0)
var trip: TripController = null
var pump_water: PumpWaterCycle
## -1 before a long-range flashlight is equipped. Updated by the host.
var long_flashlight_seconds: int = -1
## Replicated so other players see us crouch.
var crouching: bool = false:
	set(value):
		crouching = value
		if is_node_ready():
			_apply_crouch_shape()

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _head_stand_y: float = 0.0
var _capsule: CapsuleShape3D
var _current_prompt: String = ""
var _held_interaction: Interactable = null
## Forces the prompt to be sent again, e.g. after the language changed.
var _prompt_dirty: bool = false
## The first motion event after capturing the mouse is a large warp jump.
var _skip_next_mouse_motion: bool = true
var _last_body_position: Vector3
var _body_speed: float = 0.0
var _standard_flashlight_range: float
var _standard_flashlight_angle: float

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _body: WorkerBody = $Body
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var _interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var _hold_point: Marker3D = $Head/Camera3D/HoldPoint
@onready var _bulky_hold_point: Marker3D = $Head/Camera3D/BulkyHoldPoint
@onready var _nameplate: Label3D = $Nameplate
@onready var _sync: MultiplayerSynchronizer = $Sync
@onready var _footsteps: Footsteps = $Footsteps


func _enter_tree() -> void:
	add_to_group(GROUP)
	var peer_id := get_peer_id()
	if peer_id > 0:
		set_multiplayer_authority(peer_id)


func _ready() -> void:
	_footsteps.set_boarded(seat_index >= 0)
	_flashlight.add_to_group(MannequinSight.LIGHT_GROUP)
	_standard_flashlight_range = _flashlight.spot_range
	_standard_flashlight_angle = _flashlight.spot_angle
	_capsule = _collision.shape as CapsuleShape3D
	_head_stand_y = _head.position.y
	_interact_ray.add_exception(self)
	_nameplate.text = Net.players.get(get_peer_id(), "")
	_body.set_crew(crew_slot)
	_body.set_mark(mark)
	_last_body_position = global_position
	_apply_crouch_shape()
	if is_multiplayer_authority():
		_setup_local()
	else:
		_setup_remote()


func _process(delta: float) -> void:
	var step := global_position - _last_body_position
	_last_body_position = global_position
	if not _body.visible:
		return
	var distance := Vector2(step.x, step.z).length()
	# Remote positions arrive in batches. Smooth their average without animating teleports.
	var speed := distance / maxf(delta, 0.001) if distance < 0.65 else 0.0
	_body_speed = minf(5.5, lerpf(_body_speed, speed, 1.0 - exp(-12.0 * delta)))
	_body.pose(delta, _body_speed, crouching, seat_index >= 0, is_instance_valid(held_item),
		is_carrying_bulky(), _head.rotation.x)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released(InputActions.INTERACT):
		_release_interaction()
	var mouse_motion := event as InputEventMouseMotion
	if mouse_motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if is_dead:
			return
		if _skip_next_mouse_motion:
			_skip_next_mouse_motion = false
		else:
			_look(mouse_motion.relative)
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button and mouse_button.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_mouse()
	elif event.is_action_pressed(InputActions.PAUSE):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif is_dead:
		return
	elif trip != null and trip.round_manager.phase == RoundManager.Phase.ARRIVING:
		if event.is_action_pressed(InputActions.BOARD):
			trip.request_board_toggle()
		return
	elif trip != null and trip.round_manager.phase == RoundManager.Phase.DEPARTING:
		return
	elif event.is_action_pressed(InputActions.FLASHLIGHT):
		toggle_flashlight()
	elif event.is_action_pressed(InputActions.USE_HELD_GEAR) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_use_held_gear()
	elif event.is_action_pressed(InputActions.INTERACT):
		_try_interact()
	elif event.is_action_pressed(InputActions.USE_WEDGE):
		_request_wedge()
	elif event.is_action_pressed(InputActions.PLACE_WORK_LIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		supply_use_requested.emit(ShiftContract.Supply.WORK_LIGHT, NodePath())
	elif event.is_action_pressed(InputActions.BOARD) and trip != null:
		trip.request_board_toggle()
	elif event.is_action_pressed(InputActions.DROP):
		if seat_index >= 0 and trip != null:
			trip.request_driver_hold(true)
		else:
			drop_held_item()
	elif event.is_action_released(InputActions.DROP) and trip != null and seat_index >= 0:
		trip.request_driver_hold(false)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority() or is_dead:
		return
	if is_instance_valid(_held_interaction) and (not Input.is_action_pressed(InputActions.INTERACT)
			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or seat_index >= 0):
		_release_interaction()
	if seat_index >= 0 and trip != null:
		velocity = Vector3.ZERO
		global_position = trip.seat_position(seat_index)
		if not _current_prompt.is_empty():
			_current_prompt = ""
			interact_prompt_changed.emit("")
		return
	_update_crouch()
	_apply_movement(delta)
	_update_interact_prompt()


## Finds the player node of a peer, or null (left, not spawned yet).
static func find_by_peer(tree: SceneTree, peer_id: int) -> Player:
	for node in tree.get_nodes_in_group(GROUP):
		var player := node as Player
		if player != null and player.get_peer_id() == peer_id and not player.is_queued_for_deletion():
			return player
	return null


func get_peer_id() -> int:
	return String(name).to_int()


func is_local() -> bool:
	return is_multiplayer_authority()


func toggle_flashlight() -> void:
	_flashlight.visible = not _flashlight.visible


func is_flashlight_on() -> bool:
	return _flashlight.visible


func apply_flashlight_charge(seconds: int) -> void:
	long_flashlight_seconds = seconds
	_flashlight.spot_range = GameConfig.LONG_FLASHLIGHT_RANGE if seconds > 0 else _standard_flashlight_range
	_flashlight.spot_angle = GameConfig.LONG_FLASHLIGHT_ANGLE if seconds > 0 else _standard_flashlight_angle


## Stops sending our movement so nothing arrives for this node after the host
## despawns it (used before a new round).
func stop_syncing() -> void:
	_sync.public_visibility = false


## Where this player looks from; the host uses it for the monster's sight check.
func get_view_transform() -> Transform3D:
	return _camera.global_transform


## Runs on every peer when the host says this player died.
func die() -> void:
	_release_interaction()
	if is_dead:
		return
	is_dead = true
	# Hides the body, nameplate and flashlight for everyone.
	visible = false
	_collision.set_deferred(&"disabled", true)
	_interact_ray.enabled = false
	_footsteps.muted = true
	velocity = Vector3.ZERO
	if not _current_prompt.is_empty():
		_current_prompt = ""
		interact_prompt_changed.emit("")
	died.emit()


## Local only: look through this player's eyes while spectating them.
func set_spectated(spectated: bool) -> void:
	_camera.current = spectated
	_body.visible = not spectated and not is_local()
	_nameplate.visible = not spectated and not is_local()


## Bulky loot is held low in front with both hands; the rest in the right hand.
func get_hold_point(bulky: bool = false) -> Node3D:
	return _bulky_hold_point if bulky else _hold_point


func is_carrying_bulky() -> bool:
	return is_instance_valid(held_item) and held_item.data.bulky


## Called by Item on every peer once the host has decided who holds it.
func set_held_item(item: Item) -> void:
	if held_item == item:
		return
	held_item = item
	held_item_changed.emit(item)


## Asks the host to drop the held item in front of the camera.
func drop_held_item() -> void:
	if held_item == null:
		return
	var forward := -_camera.global_basis.z
	var distance := drop_distance
	# Don't push the item through a wall we are standing against.
	if _interact_ray.is_colliding():
		var hit_distance := _camera.global_position.distance_to(_interact_ray.get_collision_point())
		distance = minf(distance, maxf(hit_distance - 0.25, 0.1))
	var drop_transform := Transform3D(global_basis, _camera.global_position + forward * distance)
	held_item.request_drop(drop_transform, forward * drop_push)


func _setup_local() -> void:
	_footsteps.is_own = true
	Settings.locale_changed.connect(_on_locale_changed)
	_camera.current = true
	_body.hide()
	_nameplate.visible = false
	capture_mouse()


func _setup_remote() -> void:
	_camera.current = false
	_interact_ray.enabled = false
	set_process_unhandled_input(false)
	_nameplate.visible = true


## Locks the mouse for looking around (also used to resume a paused solo game).
func capture_mouse() -> void:
	_skip_next_mouse_motion = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _look(relative: Vector2) -> void:
	var sensitivity := Settings.mouse_sensitivity
	rotate_y(-relative.x * sensitivity)
	var max_pitch := deg_to_rad(max_look_pitch_deg)
	_head.rotation.x = clampf(_head.rotation.x - relative.y * sensitivity, -max_pitch, max_pitch)


func _apply_movement(delta: float) -> void:
	var wading := pump_water != null and pump_water.slows_at(global_position)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed(InputActions.JUMP) and not crouching and not is_carrying_bulky() and not wading:
		velocity.y = jump_velocity

	var input_dir := Input.get_vector(
		InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT,
		InputActions.MOVE_FORWARD, InputActions.MOVE_BACK)
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var wading_scale := PumpWaterCycle.WADING_SCALE if wading else 1.0
	var target_velocity := direction * _current_speed() * wading_scale
	var weight := clampf(acceleration * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, target_velocity.x, weight)
	velocity.z = lerpf(velocity.z, target_velocity.z, weight)
	move_and_slide()


func _current_speed() -> float:
	if is_carrying_bulky():
		return minf(bulky_carry_speed, crouch_speed) if crouching else bulky_carry_speed
	if crouching:
		return crouch_speed
	if Input.is_action_pressed(InputActions.SPRINT):
		return sprint_speed
	return walk_speed


func _update_crouch() -> void:
	var wants_crouch := Input.is_action_pressed(InputActions.CROUCH)
	if wants_crouch == crouching:
		return
	if not wants_crouch and not _has_headroom():
		return  # Stay crouched under low ceilings.
	crouching = wants_crouch


func _apply_crouch_shape() -> void:
	var height := crouch_height if crouching else stand_height
	_capsule.height = height
	_collision.position.y = height * 0.5
	_head.position.y = _head_stand_y - (stand_height - height)


func _has_headroom() -> bool:
	return not test_move(global_transform, Vector3.UP * (stand_height - crouch_height))


func _find_interactable() -> Interactable:
	if not _interact_ray.is_colliding():
		return null
	var collider := _interact_ray.get_collider() as Node
	if collider == null:
		return null
	return collider.get_node_or_null(^"Interactable") as Interactable


func _request_wedge() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var target := _find_interactable()
	if target != null and target.owner is Door:
		supply_use_requested.emit(ShiftContract.Supply.WEDGE, (target.owner as Door).get_path())


func _use_held_gear() -> void:
	if seat_index >= 0 or not is_instance_valid(held_item) or held_item.data.is_loot():
		return
	if held_item.data.melee:
		Net.request_mallet_swing()
	else:
		supply_use_requested.emit(held_item.data.supply, held_item.get_path())


func _try_interact() -> void:
	if seat_index >= 0:
		return
	var target := _find_interactable()
	if target != null:
		if target.hold_to_interact:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not target.can_interact(self):
				return
			_held_interaction = target
		target.interact(self)


func _release_interaction() -> void:
	if not is_instance_valid(_held_interaction):
		return
	var target := _held_interaction
	_held_interaction = null
	target.interaction_released.emit(self)


func _update_interact_prompt() -> void:
	var prompt := ""
	var target := _find_interactable()
	if target != null and target.can_interact(self):
		prompt = target.get_prompt_text()
	if prompt != _current_prompt or _prompt_dirty:
		_prompt_dirty = false
		_current_prompt = prompt
		interact_prompt_changed.emit(prompt)


func _on_locale_changed(_locale: String) -> void:
	_prompt_dirty = true
