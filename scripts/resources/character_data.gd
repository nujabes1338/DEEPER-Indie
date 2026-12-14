class_name CharacterData
extends Resource
## A playable character. M1 has one; M4 adds unlockable ones.

@export var display_name: String = "Wanderer"
@export var max_health: float = 100.0
@export var move_speed: float = 230.0
@export var radius: float = 14.0
@export var pickup_radius: float = 90.0
@export var attack: AttackData
@export var color: Color = Color(0.86, 0.82, 0.74)

@export_group("Levelling")
## XP needed for level 2; each level after adds xp_step.
@export var xp_base: int = 5
@export var xp_step: int = 4
