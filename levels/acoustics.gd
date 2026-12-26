class_name Acoustics
extends Node
## How the site sounds on this machine only: rooms echo, walls and closed doors
## muffle what is behind them, and the lot has wind and rain instead of the building's hum.
## Rare far-off noises come from (round time, layout), so every peer hears the
## same one at the same moment without any message.

const WORLD_BUS: StringName = &"World"
const MUFFLED_BUS: StringName = &"Muffled"
const SOUND_GROUP: StringName = &"world_sounds"
const INDOOR_VOLUME_DB: float = -10.0
const WIND_VOLUME_DB: float = -9.0
const RAIN_VOLUME_DB: float = -15.0
const ROOM_WET: float = 0.16
const LOT_WET: float = 0.02
## Seconds to cross between the sound of the lot and of the building.
const FADE_SEC: float = 1.2
## A wall hit this close to the source is the thing making the sound.
const SOURCE_RADIUS: float = 0.6
## At most one far-off noise per slot, in this share of the slots.
const NOISE_SLOT_SEC: float = 17.0
const NOISE_CHANCE: float = 0.55
const GROAN_PITCH: float = 0.42

var level: GreyboxLevel
var round_manager: RoundManager = null

var _hum: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _reverb: AudioEffectReverb
## 0 in the lot, 1 inside the building.
var _indoors: float = 0.0
var _noise_slot: int = 0
var _noise_cells: Array[Vector3] = []


func _ready() -> void:
	_reverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(WORLD_BUS), 0) as AudioEffectReverb
	_hum = _add_loop("Hum", Sfx.ambience())
	_wind = _add_loop("Wind", Sfx.wind())
	_rain = _add_loop("Rain", Sfx.rain())
	_mix()
	get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var target := 1.0 if level.is_indoors(camera.global_position) else 0.0
	if _indoors != target:
		_indoors = move_toward(_indoors, target, delta / FADE_SEC)
		_mix()
	_play_far_noise()


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for node in get_tree().get_nodes_in_group(SOUND_GROUP):
		var sound := node as AudioStreamPlayer3D
		if sound.playing:
			var bus := MUFFLED_BUS if is_muffled(camera.global_position, sound) else WORLD_BUS
			if sound.bus != bus:
				sound.bus = bus


## True when a wall or a closed door stands between the ear and the sound.
func is_muffled(ear: Vector3, sound: AudioStreamPlayer3D) -> bool:
	var source := sound.global_position
	var line := PhysicsRayQueryParameters3D.create(ear, source, GameConfig.LAYER_WORLD | GameConfig.LAYER_DOORS)
	var hit := level.get_world_3d().direct_space_state.intersect_ray(line)
	if hit.is_empty():
		return false
	var at: Vector3 = hit["position"]
	var blocker := hit["collider"] as Node
	return at.distance_to(source) > SOURCE_RADIUS and not blocker is CharacterBody3D \
		and not blocker.is_ancestor_of(sound)


func _on_node_added(node: Node) -> void:
	var sound := node as AudioStreamPlayer3D
	if sound != null:
		sound.bus = WORLD_BUS
		sound.add_to_group(SOUND_GROUP)


func _add_loop(id: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = id
	player.stream = stream
	add_child(player)
	player.play()
	return player


func _mix() -> void:
	_hum.volume_db = INDOOR_VOLUME_DB + linear_to_db(maxf(_indoors, 0.001))
	var outdoors := linear_to_db(maxf(1.0 - _indoors, 0.001))
	_wind.volume_db = WIND_VOLUME_DB + outdoors
	_rain.volume_db = RAIN_VOLUME_DB + outdoors
	_reverb.wet = lerpf(LOT_WET, ROOM_WET, _indoors)


func _play_far_noise() -> void:
	if round_manager == null or not round_manager.is_playing():
		return
	var slot := int((round_manager.duration_sec - round_manager.time_left) / NOISE_SLOT_SEC)
	if slot <= _noise_slot:
		return
	_noise_slot = slot
	if _noise_cells.is_empty():
		_noise_cells = level.get_item_spawns()
	var roll := hash(Vector3i(slot, _noise_cells.size(), level.get_site())) & 0xFFFF
	if _noise_cells.is_empty() or roll / 65536.0 >= NOISE_CHANCE:
		return
	var at := _noise_cells[roll % _noise_cells.size()] + Vector3.UP * 2.0
	if roll & 16:
		Sfx.play_at(level, Sfx.drip(), at, -4.0)
	else:
		Sfx.play_at(level, Sfx.mannequin_creak(), at, 2.0, GROAN_PITCH)
