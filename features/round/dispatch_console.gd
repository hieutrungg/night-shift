class_name DispatchConsole
extends Node3D
## Truck-side controls and their shared hardware style.

const BUTTON_COLOURS: Array[Color] = [
	Color("#487075"), Color("#426553"), Color("#86622c"), Color("#7a453b"), Color("#78633d"),
]
const BUTTON_ICONS: Array[String] = ["↻", "▲", "+", "←", "●"]
const FACE: float = -0.137

var _site_label: Label3D
var _zone_label: Label3D
var _clock_label: Label3D
var _loot_label: Label3D
var _lamp_label: Label3D
var _pilot: StandardMaterial3D
var _buttons: Array[StaticBody3D] = []


func build(dispatch: ShiftDispatch) -> void:
	var casing := IndustrialGraphics.textured_material(Color("#3e4744"), IndustrialGraphics.Finish.METAL)
	var trim := IndustrialGraphics.material(Color("#9a7130"))
	var gasket := IndustrialGraphics.material(Color("#191f1e"))
	_build_case(casing, trim, gasket)
	_site_label = _label(self, Vector3(0.30, 0.254, FACE), 0.00133)
	_zone_label = _label(self, Vector3(0.30, 0.144, FACE), 0.00113)
	_clock_label = _label(self, Vector3(-0.65, 0.235, FACE), 0.00165)
	_loot_label = _label(self, Vector3(-0.65, 0.146, FACE), 0.0010)
	_lamp_label = _label(self, Vector3(0.0, 0.028, FACE), 0.00104)
	_site_label.modulate = Color("#f0deab")
	_zone_label.modulate = Color("#b3d1c4")
	_clock_label.modulate = Color("#bfdfcf")
	_loot_label.modulate = Color("#bfdfcf")
	_build_keys(dispatch, gasket)


func _build_case(casing: StandardMaterial3D, trim: StandardMaterial3D, gasket: StandardMaterial3D) -> void:
	var shell := IndustrialGraphics.material(Color("#202827"))
	var display := IndustrialGraphics.material(Color("#10251f"), 0.21)
	display.roughness = 0.91
	var fastener := IndustrialGraphics.material(Color("#899087"))
	fastener.metallic = 0.45
	IndustrialGraphics.bezel(self, Vector3.ZERO, Vector3(2.03, 0.74, 0.188), 0.065, shell)
	IndustrialGraphics.bezel(self, Vector3(0, 0, -0.066), Vector3(1.99, 0.70, 0.072), 0.05, casing)
	IndustrialGraphics.box(self, Vector3(0, 0.337, -0.104), Vector3(1.86, 0.026, 0.009), trim)
	IndustrialGraphics.bezel(self, Vector3(0, 0.135, -0.106), Vector3(1.87, 0.35, 0.038), 0.032, gasket)
	IndustrialGraphics.bezel(self, Vector3(0, 0.135, -0.121), Vector3(1.823, 0.303, 0.018), 0.023, display)
	IndustrialGraphics.box(self, Vector3(-0.401, 0.205, -0.131), Vector3(0.008, 0.118, 0.003), casing)
	IndustrialGraphics.box(self, Vector3(0.0, 0.083, -0.131), Vector3(1.72, 0.006, 0.003), casing)
	for side: float in [-1.0, 1.0]:
		IndustrialGraphics.bezel(self, Vector3(side * 0.80, -0.26, 0.10), Vector3(0.22, 0.22, 0.16), 0.032, shell)
		for y: float in [-0.325, 0.31]:
			IndustrialGraphics.rod(self, Vector3(side * 0.96, y, -0.101),
				Vector3(side * 0.96, y, -0.113), 0.014, 0.013, fastener, 8)
	_pilot = IndustrialGraphics.material(Color("#63766d"), 0.35)
	IndustrialGraphics.rod(self, Vector3(0.832, 0.032, -0.130), Vector3(0.832, 0.032, -0.135),
		0.014, 0.013, _pilot, 12)


func _build_keys(dispatch: ShiftDispatch, gasket: StandardMaterial3D) -> void:
	for action in BUTTON_COLOURS.size():
		var at := Vector3(0.76 - action * 0.38, -0.202, -0.097)
		var colour := Color("#47524c") if action == ShiftDispatch.Action.LAMP and Net.is_solo else BUTTON_COLOURS[action]
		var surface := IndustrialGraphics.material(colour, 0.09)
		IndustrialGraphics.bezel(self, at + Vector3(0, 0, 0.006), Vector3(0.37, 0.219, 0.045), 0.032, gasket)
		var button := _button(self, at, Vector3(0.344, 0.20, 0.06), dispatch, action)
		_buttons.append(button)
		IndustrialGraphics.bezel(button, Vector3.ZERO, Vector3(0.329, 0.184, 0.062), 0.027, surface)
		var icon := _label(button, Vector3(0, 0.041, -0.034), 0.00115)
		icon.text = BUTTON_ICONS[action]
		var caption := _label(button, Vector3(0, -0.043, -0.034), 0.00079)
		caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		caption.text = ShiftDispatch.ACTION_KEYS[action]


func button_position(action: int) -> Vector3:
	return _buttons[action].global_position


func show_status(site_text: String, zone_text: String, clock_text: String, loot_text: String,
		lamp_text: String, status: Color) -> void:
	_site_label.text = site_text
	_zone_label.text = zone_text
	_clock_label.text = clock_text
	_loot_label.text = loot_text
	_lamp_label.text = lamp_text
	_lamp_label.modulate = status
	_pilot.albedo_color = status
	_pilot.emission = status


static func build_field_switch(parent: Node3D, at: Vector3, turn: float, dispatch: ShiftDispatch,
		pilot: StandardMaterial3D) -> StaticBody3D:
	var steel := IndustrialGraphics.textured_material(Color("#474e49"), IndustrialGraphics.Finish.METAL)
	var dark := IndustrialGraphics.material(Color("#282d28"))
	var amber := IndustrialGraphics.material(Color("#a6722c"), 0.12)
	var stand := Node3D.new()
	stand.name = "FieldTimer"
	stand.position = at
	stand.rotation.y = turn
	parent.add_child(stand)
	IndustrialGraphics.box(stand, Vector3(0, -0.62, 0), Vector3(0.086, 1.14, 0.09), steel)
	IndustrialGraphics.box(stand, Vector3(0.016, -0.65, 0.049), Vector3(0.018, 1.0, 0.017), dark)
	IndustrialGraphics.bezel(stand, Vector3(0, -1.18, 0), Vector3(0.24, 0.24, 0.055), 0.025, steel).rotation.x = PI * 0.5
	IndustrialGraphics.bezel(stand, Vector3(0, 0.028, 0), Vector3(0.294, 0.337, 0.16), 0.038, steel)
	IndustrialGraphics.bezel(stand, Vector3(0, 0.028, 0.079), Vector3(0.255, 0.285, 0.027), 0.023, dark)
	var caption := IndustrialGraphics.sign(stand, Vector3(0, 0.132, 0.096), "WORLD_DISPATCH_TIMER")
	caption.pixel_size = 0.00065
	caption.outline_size = 4
	IndustrialGraphics.rod(stand, Vector3(0, 0.084, 0.091), Vector3(0, 0.084, 0.101), 0.014, 0.014, pilot, 12)
	var button := _button(stand, Vector3(0, 0, 0.09), Vector3(0.19, 0.17, 0.06), dispatch, ShiftDispatch.Action.FIELD_SWITCH)
	IndustrialGraphics.rod(button, Vector3(0, -0.017, 0.004), Vector3(0, -0.017, 0.043), 0.078, 0.065, amber, 16)
	IndustrialGraphics.rod(button, Vector3(0, -0.017, 0.042), Vector3(0, -0.017, 0.046), 0.049, 0.047, dark, 16)
	IndustrialGraphics.rod(button, Vector3(0, -0.017, 0.046), Vector3(0, -0.017, 0.048), 0.029, 0.028, amber, 16)
	return button


static func _button(parent: Node3D, at: Vector3, size: Vector3, dispatch: ShiftDispatch,
		action: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = GameConfig.LAYER_WORLD
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	var interact := Interactable.new()
	interact.name = "Interactable"
	interact.prompt_subject_key = ShiftDispatch.ACTION_KEYS[action]
	interact.prompt_key = "HUD_DISPATCH_USE"
	interact.condition = dispatch.can_use.bind(action)
	interact.interacted.connect(dispatch.use.bind(action))
	body.add_child(interact)
	parent.add_child(body)
	return body


static func _label(parent: Node3D, at: Vector3, pixel_size: float) -> Label3D:
	var label := IndustrialGraphics.sign(parent, at, "", PI)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.pixel_size = pixel_size
	label.outline_size = 6
	return label
