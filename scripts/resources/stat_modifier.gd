class_name StatModifier
extends Resource
## One change to one stat. Final stat = (base + sum of add) * (1 + sum of mult).
## Items and draft upgrades are just lists of these.

## Stat key. See Stats in scripts/core/stat_block.gd for the full list.
@export var stat: StringName = &"damage"
@export var add: float = 0.0
@export var mult: float = 0.0
