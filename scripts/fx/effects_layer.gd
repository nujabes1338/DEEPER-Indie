class_name EffectsLayer
extends Node2D
## Short-lived visual effects drawn in one _draw call: death puffs, chain
## lightning arcs and split flashes. Fixed-size ring buffers, no nodes.

const MAX_PUFFS := 256
const MAX_ARCS := 128
const PUFF_TIME := 0.35
const ARC_TIME := 0.14

var _puff_pos := PackedVector2Array()
var _puff_t := PackedFloat32Array()
var _puff_kind := PackedByteArray()   # 0 death, 1 split
var _puff_head: int = 0
var _arc_a := PackedVector2Array()
var _arc_b := PackedVector2Array()
var _arc_t := PackedFloat32Array()
var _arc_head: int = 0


func _ready() -> void:
	_puff_pos.resize(MAX_PUFFS)
	_puff_t.resize(MAX_PUFFS)
	_puff_kind.resize(MAX_PUFFS)
	_arc_a.resize(MAX_ARCS)
	_arc_b.resize(MAX_ARCS)
	_arc_t.resize(MAX_ARCS)
	Events.enemy_killed.connect(func(p: Vector2, _xp: int) -> void: _puff(p, 0))
	Events.projectile_split.connect(func(p: Vector2) -> void: _puff(p, 1))
	Events.chain_arc.connect(_arc)


func _puff(at: Vector2, kind: int) -> void:
	_puff_pos[_puff_head] = at
	_puff_t[_puff_head] = PUFF_TIME
	_puff_kind[_puff_head] = kind
	_puff_head = (_puff_head + 1) % MAX_PUFFS


func _arc(a: Vector2, b: Vector2) -> void:
	_arc_a[_arc_head] = a
	_arc_b[_arc_head] = b
	_arc_t[_arc_head] = ARC_TIME
	_arc_head = (_arc_head + 1) % MAX_ARCS


func active_arcs() -> int:
	var n := 0
	for i in MAX_ARCS:
		if _arc_t[i] > 0.0:
			n += 1
	return n


func _process(delta: float) -> void:
	for i in MAX_PUFFS:
		if _puff_t[i] > 0.0:
			_puff_t[i] -= delta
	for i in MAX_ARCS:
		if _arc_t[i] > 0.0:
			_arc_t[i] -= delta
	queue_redraw()


func _draw() -> void:
	for i in MAX_PUFFS:
		var t := _puff_t[i]
		if t <= 0.0:
			continue
		var k := 1.0 - t / PUFF_TIME
		var p := _puff_pos[i]
		if _puff_kind[i] == 0:
			draw_circle(p, 6.0 + 22.0 * k, Color(0.45, 0.04, 0.05, 0.5 * (1.0 - k)))
			draw_arc(p, 4.0 + 30.0 * k, 0.0, TAU, 16, Color(0.9, 0.85, 0.75, 0.6 * (1.0 - k)), 1.5)
		else:
			draw_arc(p, 4.0 + 18.0 * k, 0.0, TAU, 12, Color(1.0, 0.95, 0.8, 0.9 * (1.0 - k)), 2.0)
	for i in MAX_ARCS:
		var t := _arc_t[i]
		if t <= 0.0:
			continue
		var a := _arc_a[i]
		var b := _arc_b[i]
		var pts := PackedVector2Array([a])
		var n := (b - a).orthogonal().normalized()
		for s in range(1, 6):
			pts.append(a.lerp(b, s / 6.0) + n * randf_range(-9.0, 9.0))
		pts.append(b)
		var alpha := t / ARC_TIME
		draw_polyline(pts, Color(0.4, 0.6, 1.0, 0.35 * alpha), 7.0)
		draw_polyline(pts, Color(0.85, 0.92, 1.0, alpha), 2.0)
