class_name UpgradeData
extends Resource
## A level-up draft choice. Pure stat bumps; mutations come from items.

@export var id: StringName
@export var display_name: String = "Upgrade"
@export_multiline var description: String = ""
## Relative chance of being offered.
@export var weight: float = 1.0
@export var modifiers: Array[StatModifier] = []
