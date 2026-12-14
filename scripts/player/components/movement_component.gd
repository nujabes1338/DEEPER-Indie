class_name MovementComponent
extends Node
## Reads move input and moves the owning Node2D, kept inside bounds.

@export var move_speed: float = 230.0
## Seconds to reach full speed / stop. Small = snappy.
@export var acceleration_time: float = 0.06

var velocity: Vector2 = Vector2.ZERO
## Last non-zero movement direction (unit vector).
var facing: Vector2 = Vector2.DOWN
var enabled: bool = true
## Walkable area; the room sets this.
var bounds := Rect2(-10000, -10000, 20000, 20000)
var radius: float = 14.0
## Extra room the player may step into door gaps when doors are open.
var door_gaps: Array[Rect2] = []

@onready var _body: Node2D = owner as Node2D


func _process(delta: float) -> void:
	if _body == null:
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down") if enabled else Vector2.ZERO
	var target := input * move_speed
	var t := 1.0 if acceleration_time <= 0.0 else clampf(delta / acceleration_time, 0.0, 1.0)
	velocity = velocity.lerp(target, t)
	var p := _body.global_position + velocity * delta
	var inner := bounds.grow(-radius)
	var in_gap := false
	for g in door_gaps:
		if g.has_point(p):
			in_gap = true
			break
	if not in_gap:
		p = p.clamp(inner.position, inner.end)
	_body.global_position = p
	if input.length_squared() > 0.04:
		facing = input.normalized()
