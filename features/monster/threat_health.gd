class_name ThreatHealth
extends Node
## Host-owned hit count shared by the combat targets.

signal defeated

const GROUP: StringName = &"combat_targets"
const FLINCH_ANGLE: float = 0.16

var body: CharacterBody3D
var rig: Node3D
var points: Array[Vector3] = []
var required_hits: int = GameConfig.MIN_THREAT_HITS
var hits: int = 0
var stagger_remaining: float = 0.0
var is_exposed: Callable
var _reaction: Tween


func _ready() -> void:
	add_to_group(GROUP)
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	stagger_remaining = maxf(stagger_remaining - delta, 0.0)


func is_defeated() -> bool:
	return hits >= required_hits


func can_be_hit() -> bool:
	if is_defeated():
		return false
	if is_exposed.is_valid():
		var exposed: bool = is_exposed.call()
		return exposed
	return true


func strike() -> void:
	if not multiplayer.is_server() or not can_be_hit():
		return
	_update_hits.rpc(hits + 1)


@rpc("authority", "call_local", "reliable")
func _update_hits(count: int) -> void:
	hits = count
	stagger_remaining = GameConfig.MALLET_STAGGER
	if _reaction != null:
		_reaction.kill()
	_reaction = create_tween()
	if is_defeated():
		_reaction.tween_property(rig, "rotation:z", PI * 0.46, 0.28).set_trans(Tween.TRANS_QUAD)
		Sfx.play_at(self, Sfx.thud(), body.global_position, -1.0)
		defeated.emit()
	else:
		_reaction.tween_property(rig, "rotation:z", FLINCH_ANGLE, 0.07)
		_reaction.tween_property(rig, "rotation:z", 0.0, GameConfig.MALLET_STAGGER - 0.07)
		Sfx.play_at(self, Sfx.cargo_knock(), body.global_position, -2.0)
