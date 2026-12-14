class_name RoomData
extends Resource
## Size and look of an arena room.

@export var size: Vector2 = Vector2(1920, 1280)
@export var wall_thickness: float = 56.0
@export var door_width: float = 150.0
@export var floor_color: Color = Color(0.085, 0.075, 0.08)
@export var mortar_color: Color = Color(0.03, 0.025, 0.03)
@export var wall_color: Color = Color(0.13, 0.11, 0.115)
@export var wall_edge_color: Color = Color(0.25, 0.2, 0.19)
@export var locked_color: Color = Color(0.75, 0.12, 0.1)
@export var open_color: Color = Color(0.85, 0.7, 0.4)
