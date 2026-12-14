class_name WaveProfile
extends Resource
## Everything about one room's horde. Spawn rate ramps linearly from
## rate_start to rate_end over duration.

@export var duration: float = 75.0
@export var rate_start: float = 1.5      ## enemies per second
@export var rate_end: float = 7.0
@export var max_alive: int = 350
## Delay between entering the room and the doors sealing.
@export var seal_delay: float = 2.5

@export_group("Enemy mix")
@export var enemies: Array[EnemyData] = []
@export var weights: PackedFloat32Array = PackedFloat32Array()
## Seconds into the wave before each enemy type can appear.
@export var unlock_times: PackedFloat32Array = PackedFloat32Array()

@export_group("Swarm bursts")
## A burst of burst_enemy pours through one door every burst_interval s.
@export var burst_enemy: EnemyData
@export var burst_interval: float = 20.0
@export var burst_size: int = 18

@export_group("Items")
## Seconds into the wave when an item altar rises somewhere in the room.
@export var item_times: PackedFloat32Array = PackedFloat32Array([15.0, 38.0, 60.0])
@export var item_pool: Array[ItemData] = []

@export_group("Looping")
## Each extra room (walking through a door in M1) multiplies enemy HP and
## spawn rate by this.
@export var depth_scale: float = 1.25
