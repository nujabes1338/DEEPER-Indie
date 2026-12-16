class_name FloorLayout
extends RefCounted
## Generates an Isaac-style floor: rooms on a grid, grown outwards from the
## start room. A cell is only added if it would touch exactly one existing
## room, which keeps the map a tree of corridors with dead ends and no
## loops. The boss sits at the dead end furthest from the start, the
## treasure room at another dead end.

## Direction for each Room.Side (NORTH, EAST, SOUTH, WEST).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MAX_ATTEMPTS := 200

var rooms: Array[FloorRoom] = []
var start: FloorRoom
var boss: FloorRoom
var treasure: FloorRoom
var grid_size: Vector2i
var seed_value: int = 0

var _by_cell := {}


## Build a floor from data. Same seed + same data = same floor.
func generate(data: FloorData, p_seed: int) -> void:
	seed_value = p_seed
	grid_size = data.grid_size
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	for attempt in MAX_ATTEMPTS:
		var target := rng.randi_range(data.min_rooms, data.max_rooms)
		if _try_grow(target, data.branch_chance, rng):
			break
	_assign(data, rng)


func room_at(cell: Vector2i) -> FloorRoom:
	return _by_cell.get(cell) as FloorRoom


## Neighbour through side s (Room.Side), or null.
func neighbour(r: FloorRoom, side: int) -> FloorRoom:
	return room_at(r.cell + DIRS[side])


## 4 flags (N, E, S, W): 1 where a door leads to another room.
func door_mask(r: FloorRoom) -> PackedByteArray:
	var m := PackedByteArray([0, 0, 0, 0])
	for s in 4:
		m[s] = 1 if neighbour(r, s) != null else 0
	return m


func combat_count() -> int:
	var n := 0
	for r in rooms:
		if r.kind == FloorRoom.Kind.COMBAT:
			n += 1
	return n


func cleared_combat_count() -> int:
	var n := 0
	for r in rooms:
		if r.kind == FloorRoom.Kind.COMBAT and r.cleared:
			n += 1
	return n


func dead_ends() -> Array[FloorRoom]:
	var out: Array[FloorRoom] = []
	for r in rooms:
		if r != start and _neighbour_count(r.cell) == 1:
			out.append(r)
	return out


## Seen on the minimap: visited, or next to a visited room.
func is_known(r: FloorRoom) -> bool:
	if r.visited:
		return true
	for s in 4:
		var n := neighbour(r, s)
		if n != null and n.visited:
			return true
	return false


# --- Generation ---------------------------------------------------------

func _try_grow(target: int, chance: float, rng: RandomNumberGenerator) -> bool:
	rooms.clear()
	_by_cell.clear()
	var centre := Vector2i(grid_size.x / 2, grid_size.y / 2)
	start = _add(centre)
	var queue: Array[Vector2i] = [centre]
	var reseeds := 0
	while rooms.size() < target:
		if queue.is_empty():
			# Stalled early: give every room another chance to branch.
			if reseeds >= 6:
				break
			reseeds += 1
			for r in rooms:
				queue.insert(rng.randi_range(0, queue.size()), r.cell)
		var cell: Vector2i = queue.pop_front()
		for d in DIRS:
			if rooms.size() >= target:
				break
			var n: Vector2i = cell + d
			if not _can_add(n) or rng.randf() > chance:
				continue
			_add(n)
			queue.append(n)
	if rooms.size() < target:
		return false
	# Need room for a boss and a treasure dead end, and the boss must not
	# sit right next to the start.
	var ends := dead_ends()
	if ends.size() < 2:
		return false
	_compute_distances()
	var far := 0
	for r in ends:
		far = maxi(far, r.distance)
	return far >= 3


func _can_add(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_size.x or cell.y >= grid_size.y:
		return false
	if _by_cell.has(cell):
		return false
	# Only attach to exactly one room: no loops, no clumps.
	return _neighbour_count(cell) == 1


func _neighbour_count(cell: Vector2i) -> int:
	var n := 0
	for d in DIRS:
		if _by_cell.has(cell + d):
			n += 1
	return n


func _add(cell: Vector2i) -> FloorRoom:
	var r := FloorRoom.new(cell)
	rooms.append(r)
	_by_cell[cell] = r
	return r


func _compute_distances() -> void:
	for r in rooms:
		r.distance = -1
	start.distance = 0
	var queue: Array[FloorRoom] = [start]
	while not queue.is_empty():
		var r: FloorRoom = queue.pop_front()
		for s in 4:
			var n := neighbour(r, s)
			if n != null and n.distance < 0:
				n.distance = r.distance + 1
				queue.append(n)


func _assign(data: FloorData, rng: RandomNumberGenerator) -> void:
	_compute_distances()
	var ends := dead_ends()
	# Boss: the furthest dead end (ties broken by the RNG via shuffle order).
	_shuffle(ends, rng)
	boss = ends[0]
	for r in ends:
		if r.distance > boss.distance:
			boss = r
	ends.erase(boss)
	treasure = ends[rng.randi_range(0, ends.size() - 1)] if not ends.is_empty() else null
	for r in rooms:
		if r == start:
			r.kind = FloorRoom.Kind.START
			r.data = data.start_room
		elif r == boss:
			r.kind = FloorRoom.Kind.BOSS
			r.data = data.boss_room
			r.wave = data.boss_wave
		elif r == treasure:
			r.kind = FloorRoom.Kind.TREASURE
			r.data = data.treasure_room
		else:
			r.kind = FloorRoom.Kind.COMBAT
			r.data = data.combat_rooms[rng.randi_range(0, data.combat_rooms.size() - 1)]
			r.wave = data.combat_waves[rng.randi_range(0, data.combat_waves.size() - 1)]
		r.cleared = r.is_calm()


func _shuffle(arr: Array[FloorRoom], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := arr[i]
		arr[i] = arr[j]
		arr[j] = t
