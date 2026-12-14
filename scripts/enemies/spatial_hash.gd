class_name SpatialHash
extends RefCounted
## Fixed-size uniform grid, centred on a point (the player), rebuilt every
## frame with a counting sort. No allocations per frame, no physics engine.
##
## Items outside the grid are clamped into the border cells, so queries
## stay correct (just slower) for far-away entities.
##
## Read access for hot loops: cell_start[c]..cell_start[c+1] are the slots
## in `items` that belong to cell c.

var cell_size: float
var cols: int
var rows: int
var origin: Vector2 = Vector2.ZERO
var cell_start: PackedInt32Array
var items: PackedInt32Array

var _cell_of: PackedInt32Array
var _cursor: PackedInt32Array
var _inv_cell: float


func _init(p_cell_size: float = 64.0, p_cols: int = 48, p_rows: int = 48) -> void:
	cell_size = p_cell_size
	_inv_cell = 1.0 / cell_size
	cols = p_cols
	rows = p_rows
	cell_start.resize(cols * rows + 1)
	_cursor.resize(cols * rows + 1)


func rebuild(positions: PackedVector2Array, count: int, center: Vector2) -> void:
	origin = center - Vector2(cols, rows) * cell_size * 0.5
	if items.size() < count:
		items.resize(count)
		_cell_of.resize(count)
	cell_start.fill(0)
	var n_cells := cols * rows
	for i in count:
		var c := cell_index(positions[i])
		_cell_of[i] = c
		cell_start[c + 1] += 1
	for k in range(1, n_cells + 1):
		cell_start[k] += cell_start[k - 1]
	_cursor = cell_start.duplicate()
	for i in count:
		var c := _cell_of[i]
		items[_cursor[c]] = i
		_cursor[c] += 1


func cell_x(x: float) -> int:
	return clampi(int((x - origin.x) * _inv_cell), 0, cols - 1)


func cell_y(y: float) -> int:
	return clampi(int((y - origin.y) * _inv_cell), 0, rows - 1)


func cell_index(p: Vector2) -> int:
	return cell_y(p.y) * cols + cell_x(p.x)
