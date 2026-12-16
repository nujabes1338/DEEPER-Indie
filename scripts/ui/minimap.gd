class_name Minimap
extends Control
## Isaac-style floor map in the HUD corner. Shows rooms you have visited and
## rooms next to them (as dim outlines). The boss and treasure rooms show
## their icon once known. The current room pulses.

const CELL := Vector2(26, 18)
const GAP := 4.0
const PAD := 10.0
const BG := Color(0.0, 0.0, 0.0, 0.55)
const UNSEEN := Color(0.22, 0.19, 0.19, 0.9)
const VISITED := Color(0.42, 0.37, 0.34)
const CLEARED := Color(0.52, 0.47, 0.42)
const CURRENT := Color(0.92, 0.86, 0.74)
const BOSS := Color(0.85, 0.15, 0.12)
const TREASURE := Color(0.95, 0.75, 0.25)
const START := Color(0.45, 0.85, 0.8)

var floor_director: FloorDirector
var _t: float = 0.0


func setup(f: FloorDirector) -> void:
	floor_director = f
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Pixel size the map needs for the current floor's grid.
func needed_size() -> Vector2:
	if floor_director == null:
		return Vector2.ZERO
	var g := floor_director.layout.grid_size
	return Vector2(g.x * (CELL.x + GAP), g.y * (CELL.y + GAP)) + Vector2(PAD, PAD) * 2.0


func _draw() -> void:
	if floor_director == null or floor_director.layout.rooms.is_empty():
		return
	var layout := floor_director.layout
	# Fit the box to the known rooms so the map stays compact.
	var lo := Vector2i(999, 999)
	var hi := Vector2i(-999, -999)
	for r in layout.rooms:
		if layout.is_known(r):
			lo = Vector2i(mini(lo.x, r.cell.x), mini(lo.y, r.cell.y))
			hi = Vector2i(maxi(hi.x, r.cell.x), maxi(hi.y, r.cell.y))
	var step := CELL + Vector2(GAP, GAP)
	var span := Vector2(hi - lo + Vector2i.ONE) * step - Vector2(GAP, GAP)
	# Anchor to the top-right of this control.
	var origin := Vector2(size.x - span.x - PAD, PAD)
	draw_rect(Rect2(origin - Vector2(PAD, PAD), span + Vector2(PAD, PAD) * 2.0), BG)
	# Corridors between known rooms.
	for r in layout.rooms:
		if not r.visited:
			continue
		for s in 4:
			var n := layout.neighbour(r, s)
			if n == null:
				continue
			var a := origin + Vector2(r.cell - lo) * step + CELL * 0.5
			var b := origin + Vector2(n.cell - lo) * step + CELL * 0.5
			draw_line(a, b, Color(0.3, 0.26, 0.25), 2.0)
	for r in layout.rooms:
		if not layout.is_known(r):
			continue
		var rect := Rect2(origin + Vector2(r.cell - lo) * step, CELL)
		if r == floor_director.current:
			var pulse := 0.75 + 0.25 * sin(_t * 5.0)
			draw_rect(rect, CURRENT * Color(pulse, pulse, pulse))
		elif r.visited:
			draw_rect(rect, CLEARED if r.cleared else VISITED)
		else:
			draw_rect(rect, Color(0.06, 0.05, 0.05, 0.9))
			draw_rect(rect, UNSEEN, false, 1.5)
		_icon(r, rect.get_center())


func _icon(r: FloorRoom, at: Vector2) -> void:
	match r.kind:
		FloorRoom.Kind.BOSS:
			# Little skull.
			draw_circle(at + Vector2(0, -1), 5.5, BOSS)
			draw_rect(Rect2(at + Vector2(-3.5, 2), Vector2(7, 4)), BOSS)
			draw_circle(at + Vector2(-2.2, -1.5), 1.5, Color.BLACK)
			draw_circle(at + Vector2(2.2, -1.5), 1.5, Color.BLACK)
		FloorRoom.Kind.TREASURE:
			var col := TREASURE if not r.looted else TREASURE.darkened(0.6)
			var pts := PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)])
			draw_colored_polygon(pts, col)
		FloorRoom.Kind.START:
			draw_circle(at, 3.0, START)
