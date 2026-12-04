class_name PumpWaterCycle
extends Node3D
## Peers interpolate the water between authoritative phase and reserve events.

signal state_changed
signal reserve_activated

enum Phase { LOW, RISING, HIGH, FALLING }

const DURATIONS: Array[float] = [18.0, 6.0, 16.0, 6.0]
const RESERVE_SECONDS: float = 8.0
const STATUS_KEYS: PackedStringArray = [
	"WORLD_PUMP_LOW", "WORLD_PUMP_RISING", "WORLD_PUMP_HIGH", "WORLD_PUMP_FALLING",
]
const TONES: Array[Color] = [
	Color("#b5e1cd"), Color("#efcc8c"), Color("#f09d83"), Color("#aed4df"),
]
const LOW_HEIGHT: float = 0.025
const HIGH_HEIGHT: float = 0.44
const DEEP_HEIGHT: float = 0.24
const WADING_SCALE: float = 0.66

var round_manager: RoundManager
var basin: Rect2
var phase: Phase = Phase.LOW
## Seconds per phase for this shift; the level picks them from its variant.
var durations: Array[float] = DURATIONS.duplicate()
var phase_elapsed: float = 0.0
var reserve_used: bool = false
var _low_extended: bool = false

var _surface: MeshInstance3D
var _surface_material: ShaderMaterial
var _meters: Array[Label3D] = []
var _shown_seconds: int = -1


func _ready() -> void:
	process_physics_priority = -1
	set_physics_process(multiplayer.is_server())
	_build_surface()
	var center := basin.get_center()
	_build_meter(Vector3(center.x, 2.52, basin.position.y - 0.33), PI)
	_build_meter(Vector3(center.x, 2.52, basin.end.y + 0.33), 0.0)
	Settings.locale_changed.connect(_on_locale_changed)
	_refresh_meters()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not round_manager.is_playing():
		return
	phase_elapsed += delta
	if phase_elapsed >= phase_duration():
		_set_phase.rpc(((phase + 1) % Phase.size()) as Phase)


func _process(delta: float) -> void:
	if not round_manager.is_playing():
		return
	if not multiplayer.is_server():
		phase_elapsed = minf(phase_elapsed + delta, phase_duration())
	_surface.position.y = water_height()
	_surface_material.set_shader_parameter(&"flood", inverse_lerp(LOW_HEIGHT, HIGH_HEIGHT, _surface.position.y))
	_surface_material.set_shader_parameter(&"flow", round_manager.duration_sec - round_manager.time_left)
	if _shown_seconds != remaining_seconds():
		_refresh_meters()


func contains(point: Vector3) -> bool:
	return basin.has_point(Vector2(point.x, point.z))


func slows_at(point: Vector3) -> bool:
	var height := water_height()
	return round_manager.is_playing() and contains(point) and height > DEEP_HEIGHT and point.y < height - 0.07


func remaining_seconds() -> int:
	return maxi(ceili(phase_duration() - phase_elapsed), 0)


func phase_duration() -> float:
	return durations[phase] + (RESERVE_SECONDS if _low_extended else 0.0)


func status_text() -> String:
	var key := "WORLD_PUMP_LOW_EXTENDED" if _low_extended else STATUS_KEYS[phase]
	return tr(key).format({"seconds": remaining_seconds()})


func can_activate_reserve() -> bool:
	return round_manager.is_playing() and phase == Phase.LOW and not reserve_used


func activate_reserve() -> void:
	if not multiplayer.is_server() or not can_activate_reserve():
		return
	_begin_reserve.rpc(phase_elapsed)


func is_in_reserve_window() -> bool:
	return _low_extended and phase_elapsed >= durations[Phase.LOW]


func water_height() -> float:
	match phase:
		Phase.RISING: return lerpf(LOW_HEIGHT, HIGH_HEIGHT, phase_elapsed / durations[phase])
		Phase.HIGH: return HIGH_HEIGHT
		Phase.FALLING: return lerpf(HIGH_HEIGHT, LOW_HEIGHT, phase_elapsed / durations[phase])
	return LOW_HEIGHT


@rpc("authority", "call_local", "reliable")
func _set_phase(next: Phase) -> void:
	phase = next
	phase_elapsed = 0.0
	_low_extended = false
	_refresh_meters()
	state_changed.emit()
	if next == Phase.RISING:
		var center := basin.get_center()
		Sfx.play_at(self, Sfx.beep(), Vector3(center.x, 1.53, center.y), 0.0)


@rpc("authority", "call_local", "reliable")
func _begin_reserve(elapsed: float) -> void:
	reserve_used = true
	_low_extended = true
	phase_elapsed = elapsed
	_refresh_meters()
	state_changed.emit()
	reserve_activated.emit()


func _build_surface() -> void:
	_surface_material = ShaderMaterial.new()
	_surface_material.shader = preload("res://levels/pump_station/pump_water.gdshader")
	var plane := PlaneMesh.new()
	plane.size = basin.size
	plane.material = _surface_material
	var center := basin.get_center()
	_surface = MeshInstance3D.new()
	_surface.name = "FloodSurface"
	_surface.mesh = plane
	_surface.position = Vector3(center.x, LOW_HEIGHT, center.y)
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)


func _build_meter(at: Vector3, turn: float) -> void:
	var bracket := Node3D.new()
	bracket.position = at
	bracket.rotation.y = turn
	add_child(bracket)
	IndustrialGraphics.bezel(bracket, Vector3.ZERO, Vector3(1.98, 0.27, 0.075), 0.045,
		IndustrialGraphics.material(Color("#233a34")))
	var label := IndustrialGraphics.sign(bracket, Vector3(0, 0, 0.043), "")
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.pixel_size = 0.00155
	label.outline_size = 5
	_meters.append(label)


func _refresh_meters() -> void:
	_shown_seconds = remaining_seconds()
	for meter in _meters:
		meter.text = status_text()
		meter.modulate = TONES[phase]


func _on_locale_changed(_locale: String) -> void:
	_refresh_meters()
