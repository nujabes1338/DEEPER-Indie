class_name ItemData
extends Resource
## A mutation item found in the room. Every stack applies its modifiers
## again, so stacking is visible (2 stacks of Bone Fork = 4 shards).

@export var id: StringName
@export var display_name: String = "Item"
@export_multiline var description: String = ""
## Tint mixed into the bolt colour while you hold this item.
@export var color: Color = Color.WHITE
@export var modifiers: Array[StatModifier] = []
