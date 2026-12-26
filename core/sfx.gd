class_name Sfx
extends RefCounted
## All game sounds in one place. Recorded sounds come from Kenney RPG Audio
## (CC0, assets/audio/kenney_rpg_audio); the rest are synthesised in code.
## Each sound is built once (on first use) and cached.

const MIX_RATE: int = 22050
const MAX_AMPLITUDE: float = 32767.0
## Fixed seed: the same noise on every machine and every run.
const NOISE_SEED: int = 1337
const KENNEY_DIR: String = "res://assets/audio/kenney_rpg_audio/"
const FOOTSTEP_FILES: Array[String] = [
	"footstep00", "footstep01", "footstep02", "footstep03", "footstep04",
	"footstep05", "footstep06", "footstep07", "footstep08", "footstep09",
]
const DOOR_OPEN_FILES: Array[String] = ["doorOpen_1", "doorOpen_2"]
const DOOR_CLOSE_FILES: Array[String] = ["doorClose_1", "doorClose_2", "doorClose_3", "doorClose_4"]
const PICKUP_FILES: Array[String] = ["cloth1", "cloth2", "handleSmallLeather"]
const DROP_FILES: Array[String] = ["dropLeather"]
const CREAK_FILES: Array[String] = ["creak1", "creak2", "creak3"]
## Pitch spread for recorded variants (1.0 = none), so repeats sound different.
const FOOTSTEP_PITCH_SPREAD: float = 1.08
const DEFAULT_PITCH_SPREAD: float = 1.05
const MANNEQUIN_MUSIC_SECONDS: float = 8.0
const MANNEQUIN_NOTE_SECONDS: float = 0.5
const MANNEQUIN_NOTES: Array[float] = [220.0, 233.0, 165.0, 208.0, 220.0, 311.0, 233.0, 165.0]
const TRUCK_ENGINE_SECONDS: float = 2.0
const TRUCK_ENGINE_RUMBLE_HZ: float = 42.0
const TRUCK_ENGINE_PULSE_HZ: float = 13.0
const TRUCK_ENGINE_RATTLE_HZ: float = 126.0
## The end of a noise loop fades into its start over this time, so it never clicks.
const LOOP_BLEND_SECONDS: float = 0.5
const RAIN_SECONDS: float = 6.0
const DROPS_PER_SECOND: float = 70.0
const DROP_DECAY: float = 0.994
const STEP_SECONDS: float = 0.24
## Uneven partials: a thin steel plate, not a bell.
const PLATE_PARTIALS_HZ: Array[float] = [187.0, 412.0, 689.0, 1130.0, 1874.0]
const DRIP_SECONDS: float = 0.35

static var _cache: Dictionary[StringName, AudioStream] = {}
## Sounds are built on a worker thread at launch while the menu is already up.
static var _lock: Mutex = Mutex.new()
static var _prewarm_task: int = -1


## Builds every synthesised sound in the background, so neither loading a shift
## nor the first warning of a threat has to wait for it.
static func prewarm() -> void:
	if _prewarm_task < 0:
		_prewarm_task = WorkerThreadPool.add_task(_build_all, false, "Build sounds")


static func _build_all() -> void:
	var makers: Array[Callable] = [ambience, wind, rain, mannequin_music, truck_engine, death_sting, hanger_rattle,
		moth_buzz, listener_hiss, horn, seam_tear, deposit, quota_reached, cargo_knock, thud, beep,
		step_metal, step_water, drip]
	for maker in makers:
		maker.call()


static func footstep() -> AudioStream:
	return _cached(&"footstep", _recorded.bind(FOOTSTEP_FILES, FOOTSTEP_PITCH_SPREAD))


static func step_metal() -> AudioStream:
	return _cached(&"step_metal", func() -> AudioStream: return _varied(_make_step_metal()))


static func step_water() -> AudioStream:
	return _cached(&"step_water", func() -> AudioStream: return _varied(_make_step_water()))


## A single drop into a puddle, somewhere in the building.
static func drip() -> AudioStream:
	return _cached(&"drip", _make_drip)


static func door_open() -> AudioStream:
	return _cached(&"door_open", _recorded.bind(DOOR_OPEN_FILES, DEFAULT_PITCH_SPREAD))


static func door_close() -> AudioStream:
	return _cached(&"door_close", _recorded.bind(DOOR_CLOSE_FILES, DEFAULT_PITCH_SPREAD))


static func pickup() -> AudioStream:
	return _cached(&"pickup", _recorded.bind(PICKUP_FILES, DEFAULT_PITCH_SPREAD))


static func item_drop() -> AudioStream:
	return _cached(&"item_drop", _recorded.bind(DROP_FILES, DEFAULT_PITCH_SPREAD))


## Joints creaking when the mannequin starts to move.
static func mannequin_creak() -> AudioStream:
	return _cached(&"mannequin_creak", _recorded.bind(CREAK_FILES, DEFAULT_PITCH_SPREAD))


static func thud() -> AudioStream:
	return _cached(&"thud", _make_thud)


static func deposit() -> AudioStream:
	return _cached(&"deposit", _make_deposit)


static func horn() -> AudioStream:
	return _cached(&"horn", _make_horn)


## Looping diesel-like rumble, created locally without a downloaded asset.
static func truck_engine() -> AudioStream:
	return _cached(&"truck_engine", _make_truck_engine)


static func beep() -> AudioStream:
	return _cached(&"beep", _make_beep)


static func quota_reached() -> AudioStream:
	return _cached(&"quota_reached", _make_quota_reached)


static func death_sting() -> AudioStream:
	return _cached(&"death_sting", _make_death_sting)


## Looping.
static func mannequin_music() -> AudioStream:
	return _cached(&"mannequin_music", _make_mannequin_music)


## Looping.
static func ambience() -> AudioStream:
	return _cached(&"ambience", _make_ambience)


## Looping. Heard in the lot, outside the building.
static func wind() -> AudioStream:
	return _cached(&"wind", _make_wind)


## Looping. Steady drizzle on asphalt.
static func rain() -> AudioStream:
	return _cached(&"rain", _make_rain)


## Drops the cached streams when the game closes, so nothing is left alive at exit.
static func clear_cache() -> void:
	if _prewarm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_prewarm_task)
		_prewarm_task = -1
	_lock.lock()
	_cache.clear()
	_lock.unlock()


static func cargo_knock() -> AudioStream:
	return _cached(&"cargo_knock", _make_cargo_knock)


static func seam_tear() -> AudioStream:
	return _cached(&"seam_tear", _make_seam_tear)


static func listener_hiss() -> AudioStream:
	return _cached(&"listener_hiss", _make_listener_hiss)


static func moth_buzz() -> AudioStream:
	return _cached(&"moth_buzz", _make_moth_buzz)


static func hanger_rattle() -> AudioStream:
	return _cached(&"hanger_rattle", _make_hanger_rattle)


## Plays a one-shot sound at a world position; the player frees itself.
static func play_at(parent: Node, stream: AudioStream, at: Vector3, volume_db: float = 0.0,
		pitch: float = 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	parent.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


static func _cached(key: StringName, maker: Callable) -> AudioStream:
	_lock.lock()
	if not _cache.has(key):
		var made: AudioStream = maker.call()
		_cache[key] = made
	var stream := _cache[key]
	_lock.unlock()
	return stream


## A sole on a loose steel plate: a dull thump, then the plate rings briefly.
static func _make_step_metal() -> AudioStreamWAV:
	var rng := _rng()
	var samples := PackedFloat32Array()
	samples.resize(int(STEP_SECONDS * MIX_RATE))
	for index in samples.size():
		var t := float(index) / MIX_RATE
		var ring := 0.0
		for partial in PLATE_PARTIALS_HZ.size():
			ring += sin(TAU * PLATE_PARTIALS_HZ[partial] * t) * exp(-t * (16.0 + partial * 9.0)) / (partial + 1.6)
		var scuff := rng.randf_range(-1.0, 1.0) * exp(-t * 70.0)
		samples[index] = (ring * 0.42 + scuff * 0.3) * minf(t * 900.0, 1.0) * minf((STEP_SECONDS - t) * 60.0, 1.0)
	return _to_wav(samples, false)


## A boot pushing through shallow water: a soft splash that breaks into bubbles.
static func _make_step_water() -> AudioStreamWAV:
	var rng := _rng()
	var samples := PackedFloat32Array()
	samples.resize(int(STEP_SECONDS * 1.6 * MIX_RATE))
	var length := STEP_SECONDS * 1.6
	var splash := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		splash = lerpf(splash, rng.randf_range(-1.0, 1.0), lerpf(0.5, 0.12, t / length))
		var bubbles := sin(TAU * (330.0 + 900.0 * t) * t) * pow(absf(sin(TAU * 11.0 * t)), 6.0) * 0.22
		samples[index] = (splash * 0.75 + bubbles) * pow(sin(PI * sqrt(t / length)), 1.5)
	return _to_wav(samples, false)


static func _make_drip() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(DRIP_SECONDS * MIX_RATE))
	for index in samples.size():
		var t := float(index) / MIX_RATE
		samples[index] = sin(TAU * (880.0 + 2600.0 * t) * t) * exp(-t * 26.0) * minf(t * 400.0, 1.0) * 0.6
	return _to_wav(samples, false)


## Two bands of filtered noise that swell at different speeds.
static func _make_wind() -> AudioStreamWAV:
	var rng := _rng()
	var seconds := 10.0
	var samples := PackedFloat32Array()
	samples.resize(int((seconds + LOOP_BLEND_SECONDS) * MIX_RATE))
	var low := 0.0
	var high := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.03
		high += (noise - high) * 0.16
		# Whole swells per loop (0.1, 0.3 and 0.2 Hz over 10 s).
		var gust := 0.55 + 0.3 * sin(TAU * 0.1 * t) + 0.15 * sin(TAU * 0.3 * t)
		samples[index] = low * 1.8 * gust + (high - low) * 0.22 * gust * (0.6 + 0.4 * sin(TAU * 0.2 * t))
	return _to_wav(_blend_loop(samples), true)


## A soft hiss with single drops hitting the ground on top of it.
static func _make_rain() -> AudioStreamWAV:
	var rng := _rng()
	var samples := PackedFloat32Array()
	samples.resize(int((RAIN_SECONDS + LOOP_BLEND_SECONDS) * MIX_RATE))
	var low := 0.0
	var smooth := 0.0
	var drop := 0.0
	for index in samples.size():
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.06
		smooth += (noise - smooth) * 0.42
		if rng.randf() < DROPS_PER_SECOND / MIX_RATE:
			drop = rng.randf_range(0.15, 0.6)
		drop *= DROP_DECAY
		samples[index] = (smooth - low) * 0.3 + noise * drop * 0.35
	return _to_wav(_blend_loop(samples), true)


## Cuts the extra tail off a noise loop and fades it into the start.
static func _blend_loop(samples: PackedFloat32Array) -> PackedFloat32Array:
	var blend := int(LOOP_BLEND_SECONDS * MIX_RATE)
	var length := samples.size() - blend
	for index in blend:
		samples[index] = lerpf(samples[length + index], samples[index], float(index) / blend)
	return samples.slice(0, length)


static func _varied(stream: AudioStream) -> AudioStream:
	var randomizer := AudioStreamRandomizer.new()
	randomizer.random_pitch = FOOTSTEP_PITCH_SPREAD
	randomizer.add_stream(-1, stream)
	return randomizer


static func _make_thud() -> AudioStreamWAV:
	var rng := _rng()
	var samples := PackedFloat32Array()
	samples.resize(int(0.3 * MIX_RATE))
	var low := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.1
		samples[i] = (sin(TAU * 70.0 * t) * 0.9 + low * 1.5) * exp(-t * 18.0)
	return _to_wav(samples, false)


static func _make_cargo_knock() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.62 * MIX_RATE))
	for index in samples.size():
		var t := float(index) / MIX_RATE
		var hit := t if t < 0.28 else t - 0.28
		samples[index] = (sin(TAU * 124.0 * hit) + sin(TAU * 590.0 * hit) * 0.55) * exp(-hit * 32.0) * 0.45
	return _to_wav(samples, false)


## A dry, papery flutter that speeds up: the lamp moth has seen a light.
static func _make_moth_buzz() -> AudioStreamWAV:
	var length := 1.1
	var samples := PackedFloat32Array()
	samples.resize(int(length * MIX_RATE))
	var rng := _rng()
	var noise := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.35)
		var beat := pow(absf(sin(TAU * (14.0 + t * 16.0) * t)), 3.0)
		var hum := sin(TAU * (96.0 + t * 40.0) * t) * 0.3
		samples[index] = (noise * 0.8 + hum) * (0.25 + 0.75 * beat) * sin(PI * t / length) * 0.85
	return _to_wav(samples, false)


## Steel trolley wheels jolting on a rail, then a long creak of the hook:
## the rail hanger has seen someone standing.
static func _make_hanger_rattle() -> AudioStreamWAV:
	var length := 1.0
	var samples := PackedFloat32Array()
	samples.resize(int(length * MIX_RATE))
	var rng := _rng()
	var noise := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.6)
		# Clanks come quicker, like links of chain running over a wheel.
		var clank_phase := fmod(t * (9.0 + t * 14.0), 1.0)
		var clank := exp(-clank_phase * 28.0) * (sin(TAU * 1730.0 * t) * 0.6 + sin(TAU * 2410.0 * t) * 0.4)
		var creak := sin(TAU * (210.0 - t * 90.0) * t + sin(TAU * 7.0 * t) * 3.0) * 0.35 * smoothstep(0.3, 0.7, t)
		samples[index] = (clank * 0.75 + noise * 0.12 * clank_phase + creak) * (1.0 - t / length * 0.6)
	return _to_wav(samples, false)


## A rising, rattling hiss: the floor listener has heard something.
static func _make_listener_hiss() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.9 * MIX_RATE))
	var rng := _rng()
	var noise := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.75)
		var rattle := 0.45 + 0.55 * absf(sin(TAU * (18.0 + t * 30.0) * t))
		var tone := sin(TAU * (380.0 + t * 520.0) * t) * 0.25
		samples[index] = (noise * 0.7 + tone) * rattle * sin(PI * t / 0.9) * 0.8
	return _to_wav(samples, false)


static func _make_seam_tear() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.78 * MIX_RATE))
	var rng := _rng()
	var noise := 0.0
	for index in samples.size():
		var t := float(index) / MIX_RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.4)
		var pulse := 0.25 + absf(sin(TAU * 7.0 * t)) * 0.75
		samples[index] = noise * pulse * sin(PI * t / 0.78) * 0.85
	return _to_wav(samples, false)


static func _make_deposit() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.7 * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var second := sin(TAU * 1318.5 * t) if t > 0.12 else 0.0
		samples[i] = (sin(TAU * 880.0 * t) + second) * exp(-t * 5.0) * 0.35
	return _to_wav(samples, false)


static func _make_quota_reached() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.6 * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var frequency := 660.0 if t < 0.2 else (880.0 if t < 0.4 else 1320.0)
		var envelope := minf(t * 30.0, 1.0) * minf((0.6 - t) * 10.0, 1.0)
		samples[i] = sin(TAU * frequency * t) * envelope * 0.3
	return _to_wav(samples, false)


static func _make_horn() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(1.3 * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var tone := signf(sin(TAU * 196.0 * t)) * 0.5 + signf(sin(TAU * 247.0 * t)) * 0.5
		var envelope := minf(t * 20.0, 1.0) * minf((1.3 - t) * 8.0, 1.0)
		samples[i] = tone * envelope * 0.3
	return _to_wav(samples, false)


static func _make_truck_engine() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(TRUCK_ENGINE_SECONDS * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var rumble := sin(TAU * TRUCK_ENGINE_RUMBLE_HZ * t)
		var harmonic := sin(TAU * TRUCK_ENGINE_RUMBLE_HZ * 2.0 * t)
		var rattle := sin(TAU * TRUCK_ENGINE_RATTLE_HZ * t)
		var pulse := 0.7 + 0.3 * sin(TAU * TRUCK_ENGINE_PULSE_HZ * t)
		samples[i] = (rumble * 0.55 + harmonic * 0.22 + rattle * 0.12) * pulse * 0.55
	return _to_wav(samples, true)


static func _make_beep() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.12 * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		samples[i] = sin(TAU * 1000.0 * t) * minf((0.12 - t) * 40.0, 1.0) * 0.4
	return _to_wav(samples, false)


static func _make_death_sting() -> AudioStreamWAV:
	var rng := _rng()
	var samples := PackedFloat32Array()
	samples.resize(int(1.6 * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		# Clashing tones plus a noise hit: harsh on purpose.
		var cluster := sin(TAU * 220.0 * t) + sin(TAU * 233.1 * t) + sin(TAU * 311.1 * t) + sin(TAU * 466.2 * t)
		var hit := rng.randf_range(-1.0, 1.0) * exp(-t * 25.0)
		samples[i] = (cluster * 0.2 * exp(-t * 1.8) + hit * 0.7)
	return _to_wav(samples, false)


static func _make_mannequin_music() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(MANNEQUIN_MUSIC_SECONDS * MIX_RATE))
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var note_index := int(t / MANNEQUIN_NOTE_SECONDS) % MANNEQUIN_NOTES.size()
		var note_time := fmod(t, MANNEQUIN_NOTE_SECONDS)
		var envelope := pow(sin(PI * note_time / MANNEQUIN_NOTE_SECONDS), 2.0)
		var frequency := MANNEQUIN_NOTES[note_index]
		var strings := sin(TAU * frequency * note_time) + 0.3 * sin(TAU * frequency * 2.0 * note_time)
		# Whole drone cycles and silent note boundaries keep the loop seamless.
		var drone := sin(TAU * 55.0 * t) + 0.6 * sin(TAU * 58.0 * t)
		var swell := 0.65 + 0.35 * sin(TAU * 0.25 * t)
		samples[i] = strings * envelope * 0.3 + drone * swell * 0.18
	return _to_wav(samples, true)


static func _make_ambience() -> AudioStreamWAV:
	var rng := _rng()
	var seconds := 8
	var samples := PackedFloat32Array()
	samples.resize(int((seconds + LOOP_BLEND_SECONDS) * MIX_RATE))
	var low := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		# Whole cycles per loop (45, 55, 0.25 Hz over 8 s) so the loop is seamless.
		var drone := sin(TAU * 45.0 * t) * 0.5 + sin(TAU * 55.0 * t) * 0.35
		var swell := 0.6 + 0.4 * sin(TAU * 0.25 * t)
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.02
		samples[i] = (drone * swell + low * 2.0) * 0.35
	return _to_wav(_blend_loop(samples), true)


## Random variant on each play, with a little pitch variation.
static func _recorded(files: Array[String], pitch_spread: float) -> AudioStream:
	var randomizer := AudioStreamRandomizer.new()
	randomizer.random_pitch = pitch_spread
	for file in files:
		var stream := load(KENNEY_DIR + file + ".ogg") as AudioStream
		if stream != null:
			randomizer.add_stream(-1, stream)
	return randomizer


static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	return rng


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * MAX_AMPLITUDE))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream
