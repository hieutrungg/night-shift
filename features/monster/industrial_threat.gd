class_name IndustrialThreat
extends CharacterBody3D
## Fixed scene paths exist on every peer before the host starts replication.

const ARRIVE_DISTANCE: float = 0.14
const EYE_HEIGHT: float = 0.58
const REPLICA_INTERVAL: float = 0.05
## Every pose makes the lamps around the monster redraw their shadows, so one
## farther from the camera than this is only posed once per that many frames.
const FULL_POSE_DISTANCE: float = 16.0
const FAR_POSE_FRAMES: int = 5

var level: GreyboxLevel
var round_manager: RoundManager
var phase: int = 0
var elapsed: float = 0.0
var replica: Transform3D
var health: ThreatHealth
var _rig: Node3D
var _sync: MultiplayerSynchronizer
var _was_playing: bool = false
var _received_pose: bool = false


func _ready() -> void:
	add_to_group(Profile.THREAT_GROUP)
	collision_layer = 0
	collision_mask = GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CapsuleShape3D.new()
	shape.radius = 0.29
	shape.height = hitbox_height()
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shape
	hitbox.position.y = shape.height * 0.5
	add_child(hitbox)
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	build_rig()
	replica = transform
	_setup_replication()
	health = ThreatHealth.new()
	health.name = "Health"
	health.body = self
	health.rig = _rig
	health.points.assign(melee_targets())
	health.required_hits = maxi(melee_hit_count(), GameConfig.MIN_THREAT_HITS)
	health.is_exposed = can_be_struck
	health.defeated.connect(_on_defeated)
	add_child(health)


func _setup_replication() -> void:
	_sync = MultiplayerSynchronizer.new()
	_sync.name = "MotionSync"
	_sync.root_path = NodePath("..")
	_sync.public_visibility = false
	_sync.replication_interval = REPLICA_INTERVAL
	var config := SceneReplicationConfig.new()
	var path := NodePath(".:replica")
	config.add_property(path)
	config.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	_sync.replication_config = config
	_sync.synchronized.connect(func() -> void: _received_pose = true)
	add_child(_sync)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if round_manager.is_playing():
		if health.is_defeated():
			update_environment(delta)
			return
		if not _was_playing:
			_was_playing = true
			_sync.public_visibility = true
			for player in level.get_players():
				add_collision_exception_with(player)
			begin_hunt()
		update_environment(delta)
		if health.stagger_remaining <= 0.0:
			elapsed += delta
			hunt(delta)
		replica = transform
	elif _was_playing:
		_was_playing = false
		end_hunt()
		# Stop sending scene-local state before the next site replaces this node.
		_sync.public_visibility = false


func _process(delta: float) -> void:
	if health.is_defeated():
		return
	if not multiplayer.is_server():
		if _received_pose and not transform.is_equal_approx(replica):
			transform = transform.interpolate_with(replica, minf(delta * 18.0, 1.0))
		elapsed += delta
	if _is_near_camera() or Engine.get_process_frames() % FAR_POSE_FRAMES == 0:
		update_pose()


func _is_near_camera() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_squared_to(global_position) < FULL_POSE_DISTANCE * FULL_POSE_DISTANCE


func publish(next_phase: int, snapped_position: bool = false) -> void:
	if multiplayer.is_server():
		_set_phase.rpc(next_phase, transform, snapped_position)


@rpc("authority", "call_local", "reliable")
func _set_phase(next_phase: int, at: Transform3D, snapped_position: bool) -> void:
	phase = next_phase
	elapsed = 0.0
	if not multiplayer.is_server() and snapped_position:
		transform = at
		replica = at
	phase_changed()


func move_towards(at: Vector3, speed: float, delta: float) -> bool:
	var offset := at - global_position
	offset.y = 0.0
	if offset.length_squared() <= ARRIVE_DISTANCE * ARRIVE_DISTANCE:
		velocity = Vector3.ZERO
		return true
	face(at)
	velocity = offset.limit_length(speed * delta) / maxf(delta, 0.001)
	move_and_slide()
	return false


func face(at: Vector3) -> void:
	var offset := at - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.005:
		rotation.y = atan2(-offset.x, -offset.z)


func clear_to(point: Vector3) -> bool:
	var exclude: Array[RID] = [get_rid()]
	for player in level.get_players():
		exclude.append(player.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * EYE_HEIGHT,
		point, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS, exclude)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func can_catch(player: Player, radius: float) -> bool:
	return player != null and not player.is_dead and player.seat_index < 0 \
		and global_position.distance_squared_to(player.global_position) < radius * radius \
		and clear_to(player.global_position + Vector3.UP * EYE_HEIGHT)


func melee_targets() -> Array[Vector3]:
	return [Vector3(0, 0.56, 0), Vector3(0, 0.33, -0.28)]


## Height of the collision capsule; most threats stay low to the floor.
func hitbox_height() -> float:
	return 0.86


func melee_hit_count() -> int:
	return GameConfig.MIN_THREAT_HITS


func can_be_struck() -> bool:
	return round_manager != null and round_manager.is_playing()


## True while lamps near it should sputter (see LightFlicker.restless).
func disturbs_lights() -> bool:
	return false


func update_environment(_delta: float) -> void:
	pass


func release_on_defeat() -> void:
	pass


func _on_defeated() -> void:
	velocity = Vector3.ZERO
	if multiplayer.is_server():
		release_on_defeat()
		_was_playing = false
		_sync.public_visibility = false


func begin_hunt() -> void:
	pass


func hunt(_delta: float) -> void:
	pass


func end_hunt() -> void:
	publish(0, true)


func build_rig() -> void:
	pass


func update_pose() -> void:
	pass


func phase_changed() -> void:
	pass
