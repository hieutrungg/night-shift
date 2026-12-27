class_name BloodTrail
extends MultiMeshInstance3D
## A pool where the monster rests and splashes on the floor wherever it goes.
## Only a picture: every machine lays it from the replicated position, so all
## of them show the same trail without any messages.

const TEXTURE: Texture2D = preload("res://assets/textures/generated/decal_blood.png")
## The oldest splash is moved to the front once this many lie on the floor.
const SPLASHES: int = 56
const SPACING: float = 0.5
const POOL_SIZE: float = 2.3
const SPLASH_SIZE: Vector2 = Vector2(0.25, 1.0)
## How far a splash may land beside the path.
const SCATTER: float = 0.28
## Above the floor plates; each one a hair higher than the last so none flicker.
const FLOOR_GAP: float = 0.006
const LAYER_GAP: float = 0.0003

var _next: int = 0
var _last: Vector3 = Vector3.INF


func _init() -> void:
	name = "BloodTrail"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.albedo_texture = TEXTURE
	look.albedo_color = Color(0.75, 0.62, 0.62)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.14
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = SPLASHES + 1
	multimesh.visible_instance_count = 0


func start(at: Vector3) -> void:
	_last = at
	_lay(0, at, POOL_SIZE)
	multimesh.visible_instance_count = 1


## Call every frame with where the monster is.
func follow(at: Vector3) -> void:
	if at.distance_squared_to(_last) < SPACING * SPACING:
		return
	_last = at
	var spread := lerpf(SPLASH_SIZE.x, SPLASH_SIZE.y, _chance(_next))
	var aside := Vector3(_chance(_next + 31) - 0.5, 0.0, _chance(_next + 57) - 0.5) * SCATTER * 2.0
	_lay(1 + _next % SPLASHES, at + aside, spread)
	_next += 1
	multimesh.visible_instance_count = 1 + mini(_next, SPLASHES)


func _lay(index: int, at: Vector3, spread: float) -> void:
	var turned := Basis(Vector3.UP, _chance(index + 7) * TAU).scaled(Vector3(spread, 1.0, spread))
	multimesh.set_instance_transform(index, Transform3D(turned, at + Vector3.UP * (FLOOR_GAP + LAYER_GAP * index)))


static func _chance(index: int) -> float:
	return fposmod(sin(index * 12.9898) * 43758.5453, 1.0)
