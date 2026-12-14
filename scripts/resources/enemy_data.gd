class_name EnemyData
extends Resource
## Tuning for one enemy type. Enemies are rows in packed arrays, so this is
## copied into the arrays at spawn time.

@export var display_name: String = "Ghoul"
@export var max_health: float = 14.0
@export var move_speed: float = 80.0
@export var radius: float = 13.0
@export var contact_dps: float = 12.0
@export var xp: int = 1
## Body rim colour; the body itself is drawn as a dark silhouette.
@export var color: Color = Color(0.55, 0.5, 0.45)
## 0 = round, 1 = spiky / winged.
@export_range(0.0, 1.0) var shape: float = 0.0
