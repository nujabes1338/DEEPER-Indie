class_name AttackData
extends Resource
## Base numbers for the one auto-attack. Items and upgrades modify these
## through the player's StatBlock; the tuning knobs for each mutation live
## here too so they are all in one .tres.

@export_group("Base stats")
@export var damage: float = 10.0
@export var fire_rate: float = 2.5          ## volleys per second
@export var projectile_speed: float = 560.0
@export var projectile_count: int = 1
@export var pierce: int = 0
@export var target_range: float = 520.0
@export var size: float = 7.0               ## bolt radius in pixels
@export var spread_deg: float = 12.0        ## angle between bolts in a volley
@export var color: Color = Color(0.92, 0.86, 0.72)

@export_group("Mutation tuning")
## Shards deal this fraction of the parent bolt's damage.
@export var split_damage_ratio: float = 0.5
@export var split_speed_ratio: float = 0.8
@export var split_lifetime: float = 0.45
## Homing bolts look for targets within this radius.
@export var homing_radius: float = 300.0
## Chain lightning jump range and damage fraction per jump.
@export var chain_range: float = 170.0
@export var chain_damage_ratio: float = 0.6
## How long poison lasts after the last hit.
@export var poison_duration: float = 3.0
