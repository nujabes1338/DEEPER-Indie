class_name PlayerVisual
extends Node2D
## Placeholder hooded wanderer drawn with primitives. Flashes red when hurt
## and leans toward the last aim direction.

var radius: float = 14.0
var color: Color = Color(0.86, 0.82, 0.74)
var _t: float = 0.0

@onready var _health: HealthComponent = $"../Health"
@onready var _attack: AttackPipeline = $"../AttackPipeline"
@onready var _move: MovementComponent = $"../Movement"


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := radius
	var hurt := clampf(1.0 - _health.since_hit / 0.15, 0.0, 1.0)
	var body := color.lerp(Color(1, 0.2, 0.15), hurt)
	if _health.is_dead:
		body = Color(0.3, 0.05, 0.05)
	# Shadow + candle-light pool.
	draw_circle(Vector2(0, r * 0.6), r * 1.3, Color(0, 0, 0, 0.45))
	draw_circle(Vector2.ZERO, r * 9.0, Color(1.0, 0.75, 0.45, 0.025))
	draw_circle(Vector2.ZERO, r * 4.5, Color(1.0, 0.75, 0.45, 0.03))
	# Cloak (a teardrop pointing away from the aim).
	var aim := _attack.last_aim
	var back := -aim
	var side := aim.orthogonal()
	var bob := sin(_t * 10.0) * 1.2 if _move.velocity.length_squared() > 100.0 else 0.0
	var cloak := PackedVector2Array([
		aim * r * 0.9, side * r, back * r * 0.6 + side * r * 0.9 + Vector2(0, bob),
		back * r * 1.5, back * r * 0.6 - side * r * 0.9 - Vector2(0, bob), -side * r,
	])
	draw_colored_polygon(cloak, Color(0.12, 0.1, 0.12))
	draw_polyline(cloak + PackedVector2Array([cloak[0]]), body, 2.0)
	# Hood and the two pale eyes.
	draw_circle(aim * r * 0.25, r * 0.62, Color(0.05, 0.04, 0.05))
	draw_arc(aim * r * 0.25, r * 0.62, 0.0, TAU, 20, body, 1.5)
	var eye_c := aim * r * 0.5
	draw_circle(eye_c + side * r * 0.2, 1.8, Color(0.85, 0.95, 1.0))
	draw_circle(eye_c - side * r * 0.2, 1.8, Color(0.85, 0.95, 1.0))
