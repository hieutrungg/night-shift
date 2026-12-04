class_name ItemData
extends Resource
## Data for one kind of loot. Create new kinds as .tres files in items/data/.

@export var name_key: String = "ITEM_UNKNOWN"
@export_range(1, 1000) var value: int = 10
@export var mass: float = 2.0
## Model shown for this loot; its bounds become the collision box.
@export var model: PackedScene
@export var model_scale: float = 1.0
@export var visual_kind: IndustrialLootArt.Kind = IndustrialLootArt.Kind.IMPORTED
## Fallback look when there is no model: a coloured box.
@export var size: Vector3 = Vector3(0.3, 0.3, 0.3)
@export var color: Color = Color(0.7, 0.7, 0.7)
## Bulky loot is carried with both hands: the holder moves very slowly and
## cannot sprint or jump (see Player).
@export var bulky: bool = false
## Held in the normal item slot and kept out of the loot quota.
@export var melee: bool = false
@export var supply: ShiftContract.Supply = ShiftContract.Supply.NONE


func is_loot() -> bool:
	return supply == ShiftContract.Supply.NONE and not melee


func has_model() -> bool:
	return model != null or visual_kind != IndustrialLootArt.Kind.IMPORTED


func instantiate_model() -> Node3D:
	if visual_kind != IndustrialLootArt.Kind.IMPORTED:
		return IndustrialLootArt.create(visual_kind)
	var visual := model.instantiate() as Node3D
	visual.scale = Vector3.ONE * model_scale
	return visual
