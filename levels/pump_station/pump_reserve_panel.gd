class_name PumpReservePanel
extends StaticBody3D
## The reserve cabinet sits on the dry approach to the basin.

const FACE: float = 0.122
const BUTTON: Vector3 = Vector3(0.0, 1.22, FACE)
const COLOUR_READY: Color = Color("#bddec3")
const COLOUR_ACTIVE: Color = Color("#f4cc80")
const COLOUR_LOCKED: Color = Color("#9dafa9")

var water: PumpWaterCycle
var _status: Label3D
var _pilot: StandardMaterial3D


func _ready() -> void:
	collision_layer = GameConfig.LAYER_WORLD
	collision_mask = 0
	_build_cabinet()
	var interact := Interactable.new()
	interact.name = "Interactable"
	interact.prompt_key = "HUD_PUMP_RESERVE_USE"
	interact.condition = _can_interact
	interact.interacted.connect(_request_use)
	add_child(interact)
	water.state_changed.connect(_refresh_status)
	water.reserve_activated.connect(_play_feedback)
	Settings.locale_changed.connect(_on_locale_changed)
	if multiplayer.is_server():
		Net.pump_reserve_requested.connect(_activate)
	_refresh_status()


func button_position() -> Vector3:
	return to_global(BUTTON)


func _can_interact(player: Player) -> bool:
	return not player.is_dead and player.seat_index < 0 and water.can_activate_reserve()


func _request_use(_player: Player) -> void:
	Net.request_pump_reserve()


func _activate(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var player := Player.find_by_peer(get_tree(), peer_id)
	if player == null or not _can_interact(player):
		return
	if player.global_position.distance_to(button_position()) <= GameConfig.INTERACT_MAX_DISTANCE:
		water.activate_reserve()


func _build_cabinet() -> void:
	var steel := IndustrialGraphics.textured_material(Color("#505d57"), IndustrialGraphics.Finish.METAL)
	var frame := IndustrialGraphics.material(Color("#25302d"))
	var display := IndustrialGraphics.material(Color("#132720"), 0.20)
	var yellow := IndustrialGraphics.material(Color("#bb8a49"), 0.10)
	_add_collision(Vector3(0, 0.49, 0), Vector3(0.29, 0.98, 0.28))
	_add_collision(Vector3(0, 1.30, 0.025), Vector3(0.77, 0.59, 0.25))
	IndustrialGraphics.box(self, Vector3(0, 0.48, 0), Vector3(0.29, 0.96, 0.28), steel)
	IndustrialGraphics.box(self, Vector3(0, 0.04, 0), Vector3(0.58, 0.08, 0.47), frame)
	IndustrialGraphics.bezel(self, Vector3(0, 1.30, 0), Vector3(0.81, 0.62, 0.22), 0.048, frame)
	IndustrialGraphics.bezel(self, Vector3(0, 1.30, 0.075), Vector3(0.75, 0.56, 0.085), 0.045, steel)
	IndustrialGraphics.box(self, Vector3(0, 1.48, FACE), Vector3(0.58, 0.082, 0.012), frame)
	IndustrialGraphics.bezel(self, Vector3(0, 1.374, FACE), Vector3(0.60, 0.104, 0.019), 0.019, display)
	IndustrialGraphics.rod(self, BUTTON, BUTTON + Vector3.BACK * 0.032, 0.094, 0.082, yellow, 16)
	IndustrialGraphics.rod(self, BUTTON + Vector3.BACK * 0.032, BUTTON + Vector3.BACK * 0.041, 0.06, 0.06, frame, 16)
	IndustrialGraphics.rod(self, BUTTON + Vector3.BACK * 0.041, BUTTON + Vector3.BACK * 0.047, 0.048, 0.047, yellow, 16)
	for x: float in [-0.33, 0.33]:
		for y: float in [1.08, 1.51]:
			var screw := Vector3(x, y, FACE)
			IndustrialGraphics.rod(self, screw, screw + Vector3.BACK * 0.008, 0.018, 0.015, yellow, 8)
	_pilot = IndustrialGraphics.material(COLOUR_READY, 0.8)
	IndustrialGraphics.rod(self, Vector3(0.224, BUTTON.y, FACE), Vector3(0.224, BUTTON.y, FACE + 0.022),
		0.034, 0.030, _pilot, 12)
	_make_label(Vector3(0, 1.48, FACE + 0.011), "WORLD_PUMP_RESERVE_PANEL", 0.00110)
	_status = _make_label(Vector3(0, 1.374, FACE + 0.013), "", 0.00088)
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _add_collision(at: Vector3, dimensions: Vector3) -> void:
	var bounds := BoxShape3D.new()
	bounds.size = dimensions
	var collider := CollisionShape3D.new()
	collider.shape = bounds
	collider.position = at
	add_child(collider)


func _make_label(at: Vector3, key: String, pixel_size: float) -> Label3D:
	var caption := IndustrialGraphics.sign(self, at, key)
	caption.pixel_size = pixel_size
	caption.outline_size = 4
	return caption


func _refresh_status() -> void:
	var key := "WORLD_PUMP_RESERVE_READY"
	var colour := COLOUR_READY
	if water.reserve_used:
		key = "WORLD_PUMP_RESERVE_SPENT"
		colour = COLOUR_ACTIVE
	elif water.phase != PumpWaterCycle.Phase.LOW:
		key = "WORLD_PUMP_RESERVE_LOCKED"
		colour = COLOUR_LOCKED
	_status.text = tr(key).format({"seconds": int(PumpWaterCycle.RESERVE_SECONDS)})
	_status.modulate = colour
	_pilot.albedo_color = colour
	_pilot.emission = colour


func _play_feedback() -> void:
	Sfx.play_at(self, Sfx.beep(), button_position(), 0.0)


func _on_locale_changed(_locale: String) -> void:
	_refresh_status()
