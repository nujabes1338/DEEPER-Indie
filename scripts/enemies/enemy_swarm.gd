class_name EnemySwarm
extends Node2D
## Every enemy lives here as a row in plain packed arrays (no node per
## enemy, no physics bodies). One MultiMesh draws them all in one call and
## a spatial hash handles separation, projectile hits and target queries.
##
## Dead enemies are flagged (hp <= 0) and compacted at the start of the next
## frame, so indices stay valid for the whole frame.

@export var capacity: int = 2000
@export var cell_size: float = 64.0
@export var grid_cells: int = 56
## How hard overlapping enemies push apart (0..1 of the overlap per frame).
@export_range(0.0, 1.0) var separation: float = 0.5
## Cap on neighbours checked per enemy; keeps worst-case cost bounded.
@export var max_neighbours: int = 10
@export var shader: Shader = preload("res://assets/shaders/enemy_body.gdshader")
## Quad is this many times the enemy's diameter (room for the shadow).
const QUAD_PAD := 1.6
const FLASH_TIME := 0.08
const SPAWN_FADE := 0.4
const STRIDE := 16

var count: int = 0
var player_radius: float = 14.0
var contact_enabled: bool = true
## Enemies are kept inside this rectangle (the room's floor).
var bounds := Rect2(-10000, -10000, 20000, 20000)
## Multiplies max HP of newly spawned enemies (deeper rooms).
var health_scale: float = 1.0
## Average milliseconds spent in _process over recent frames (debug HUD).
var update_ms: float = 0.0

var _pos := PackedVector2Array()
var _hp := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _dps := PackedFloat32Array()
var _flash := PackedFloat32Array()
var _age := PackedFloat32Array()
var _poison_dps := PackedFloat32Array()
var _poison_t := PackedFloat32Array()
var _shape := PackedFloat32Array()
var _xp := PackedInt32Array()
var _id := PackedInt32Array()
var _color := PackedColorArray()
## 1 = moved by someone else (the boss controller): no chasing, no
## separation, not pushed off the player.
var _driven := PackedByteArray()
var _next_id: int = 1
var _dirty: bool = false
var _max_radius: float = 0.0

var _hash: SpatialHash
var _mm: MultiMesh
var _buf := PackedFloat32Array()


func _ready() -> void:
	_pos.resize(capacity)
	_hp.resize(capacity)
	_speed.resize(capacity)
	_radius.resize(capacity)
	_dps.resize(capacity)
	_flash.resize(capacity)
	_age.resize(capacity)
	_poison_dps.resize(capacity)
	_poison_t.resize(capacity)
	_shape.resize(capacity)
	_xp.resize(capacity)
	_id.resize(capacity)
	_color.resize(capacity)
	_driven.resize(capacity)
	_buf.resize(capacity * STRIDE)
	_hash = SpatialHash.new(cell_size, grid_cells, grid_cells)

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = capacity
	_mm.visible_instance_count = 0
	# Without a fixed AABB the MultiMesh can be culled for good after a frame
	# with zero instances (its computed bounds collapse).
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = _mm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mmi.material = mat
	add_child(mmi)


# --- Public API ---------------------------------------------------------

func spawn(data: EnemyData, at: Vector2) -> bool:
	if count >= capacity:
		return false
	var i := count
	_pos[i] = at
	_hp[i] = data.max_health * health_scale
	_speed[i] = data.move_speed * randf_range(0.9, 1.1)
	_radius[i] = data.radius
	_dps[i] = data.contact_dps
	_flash[i] = 0.0
	_age[i] = 0.0
	_poison_dps[i] = 0.0
	_poison_t[i] = 0.0
	_shape[i] = data.shape
	_xp[i] = data.xp
	_id[i] = _next_id
	_color[i] = data.color
	_driven[i] = 0
	_next_id += 1
	_max_radius = maxf(_max_radius, data.radius)
	count += 1
	return true


## Spawn an enemy that something else moves (a boss). Returns its id
## (indices shift when the swarm compacts; ids don't). 0 if full.
func spawn_driven(data: EnemyData, at: Vector2, max_hp: float) -> int:
	if not spawn(data, at):
		return 0
	var i := count - 1
	_hp[i] = max_hp
	_driven[i] = 1
	return _id[i]


## Index of the enemy with this id, or -1 (dead and compacted, or never).
func index_of_id(id: int) -> int:
	for i in count:
		if _id[i] == id:
			return i
	return -1


func set_enemy_position(i: int, p: Vector2) -> void:
	_pos[i] = p


## Kill every living enemy (boss died: its minions crumble). Drops XP.
func kill_all() -> void:
	for i in count:
		if _hp[i] > 0.0:
			damage(i, _hp[i] + 1.0)


func alive_count() -> int:
	var n := 0
	for i in count:
		if _hp[i] > 0.0:
			n += 1
	return n


func position_of(i: int) -> Vector2:
	return _pos[i]


func id_of(i: int) -> int:
	return _id[i]


func health_of(i: int) -> float:
	return _hp[i]


func is_alive(i: int) -> bool:
	return i >= 0 and i < count and _hp[i] > 0.0


func is_poisoned(i: int) -> bool:
	return _poison_t[i] > 0.0


## Damage enemy i. Returns true if this killed it.
func damage(i: int, amount: float, flash: bool = true) -> bool:
	if _hp[i] <= 0.0:
		return false
	_hp[i] -= amount
	if flash:
		_flash[i] = FLASH_TIME
	if _hp[i] <= 0.0:
		_dirty = true
		Events.enemy_killed.emit(_pos[i], _xp[i])
		return true
	return false


## Poison doesn't stack in strength: the strongest dps wins and the timer
## refreshes. More Black Ichor stacks = stronger poison.
func apply_poison(i: int, dps: float, duration: float) -> void:
	if _hp[i] <= 0.0 or dps <= 0.0:
		return
	_poison_dps[i] = maxf(_poison_dps[i], dps)
	_poison_t[i] = maxf(_poison_t[i], duration)


## Nearest living enemy within max_range (full scan, used for auto-aim).
func nearest_enemy(from: Vector2, max_range: float) -> int:
	var best := -1
	var best_d := max_range * max_range
	for i in count:
		if _hp[i] <= 0.0:
			continue
		var d := from.distance_squared_to(_pos[i])
		if d < best_d:
			best_d = d
			best = i
	return best


## Nearest living enemy within radius using the spatial hash, skipping any
## id in exclude. -1 if none. Used by homing and chain lightning.
func nearest_in_radius(at: Vector2, radius: float, exclude: PackedInt32Array = PackedInt32Array()) -> int:
	var x0 := _hash.cell_x(at.x - radius)
	var x1 := _hash.cell_x(at.x + radius)
	var y0 := _hash.cell_y(at.y - radius)
	var y1 := _hash.cell_y(at.y + radius)
	var starts := _hash.cell_start
	var items := _hash.items
	var cols := _hash.cols
	var best := -1
	var best_d := radius * radius
	for gy in range(y0, y1 + 1):
		for gx in range(x0, x1 + 1):
			var c := gy * cols + gx
			for k in range(starts[c], starts[c + 1]):
				var j := items[k]
				if j >= count or _hp[j] <= 0.0:
					continue
				var d := at.distance_squared_to(_pos[j])
				if d < best_d and not exclude.has(_id[j]):
					best_d = d
					best = j
	return best


## First living enemy overlapping the circle, skipping exclude_id. -1 if none.
func hit_test(at: Vector2, radius: float, exclude_id: int = 0) -> int:
	var reach := radius + _max_radius
	var x0 := _hash.cell_x(at.x - reach)
	var x1 := _hash.cell_x(at.x + reach)
	var y0 := _hash.cell_y(at.y - reach)
	var y1 := _hash.cell_y(at.y + reach)
	var starts := _hash.cell_start
	var items := _hash.items
	var cols := _hash.cols
	for gy in range(y0, y1 + 1):
		for gx in range(x0, x1 + 1):
			var c := gy * cols + gx
			for k in range(starts[c], starts[c + 1]):
				var j := items[k]
				if j >= count or _hp[j] <= 0.0 or _id[j] == exclude_id:
					continue
				var rr := radius + _radius[j]
				if at.distance_squared_to(_pos[j]) <= rr * rr:
					return j
	return -1


func clear_all() -> void:
	count = 0
	_dirty = false
	_mm.visible_instance_count = 0


# --- Frame update -------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	if _dirty:
		_compact()
	var ppos := RunState.player_position
	_hash.rebuild(_pos, count, ppos)
	var starts := _hash.cell_start
	var items := _hash.items
	var cols := _hash.cols
	var rows := _hash.rows
	var contact := 0.0
	var sep := separation
	var max_n := max_neighbours
	var bmin := bounds.position
	var bmax := bounds.end

	for i in count:
		_age[i] += delta
		# Poison ticks first so a poisoned enemy can die this frame.
		if _poison_t[i] > 0.0:
			_poison_t[i] -= delta
			damage(i, _poison_dps[i] * delta, false)
			if _poison_t[i] <= 0.0:
				_poison_dps[i] = 0.0
		var p := _pos[i]
		var r := _radius[i]
		if _driven[i] == 1:
			# Moved by its controller; only deals contact damage here.
			if _hp[i] > 0.0 and _age[i] > SPAWN_FADE and p.distance_to(ppos) < r + player_radius:
				contact += _dps[i] * delta
			if _flash[i] > 0.0:
				_flash[i] -= delta
			continue
		# Chase the player.
		var to := ppos - p
		var d := to.length()
		if d > 0.001:
			p += to * (_speed[i] * delta / d)
		# Push out of neighbours (bounded).
		var cx := _hash.cell_x(p.x)
		var cy := _hash.cell_y(p.y)
		var push := Vector2.ZERO
		var checked := 0
		for gy in range(maxi(cy - 1, 0), mini(cy + 2, rows)):
			for gx in range(maxi(cx - 1, 0), mini(cx + 2, cols)):
				var c := gy * cols + gx
				for k in range(starts[c], starts[c + 1]):
					var j := items[k]
					if j == i or j >= count:
						continue
					var off := p - _pos[j]
					var min_d := r + _radius[j]
					var dsq := off.length_squared()
					if dsq < min_d * min_d and dsq > 0.0001:
						var dd := sqrt(dsq)
						push += off * ((min_d - dd) / dd)
					checked += 1
					if checked >= max_n:
						break
		p += push * sep
		# Don't overlap the player; deal contact damage instead.
		var to2 := p - ppos
		var d2 := to2.length()
		var touch := r + player_radius
		if d2 < touch:
			if _hp[i] > 0.0 and _age[i] > SPAWN_FADE:
				contact += _dps[i] * delta
			if d2 > 0.001:
				p = ppos + to2 * (touch / d2)
		# Stay inside the room.
		p.x = clampf(p.x, bmin.x + r, bmax.x - r)
		p.y = clampf(p.y, bmin.y + r, bmax.y - r)
		_pos[i] = p
		if _flash[i] > 0.0:
			_flash[i] -= delta

	if contact > 0.0 and contact_enabled:
		Events.player_hit.emit(contact)
	_upload(ppos)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	update_ms = lerpf(update_ms, ms, 0.1)


func _compact() -> void:
	var w := 0
	for r in count:
		if _hp[r] > 0.0:
			if w != r:
				_pos[w] = _pos[r]
				_hp[w] = _hp[r]
				_speed[w] = _speed[r]
				_radius[w] = _radius[r]
				_dps[w] = _dps[r]
				_flash[w] = _flash[r]
				_age[w] = _age[r]
				_poison_dps[w] = _poison_dps[r]
				_poison_t[w] = _poison_t[r]
				_shape[w] = _shape[r]
				_xp[w] = _xp[r]
				_id[w] = _id[r]
				_color[w] = _color[r]
				_driven[w] = _driven[r]
			w += 1
	count = w
	_dirty = false


## Writes transform (rotated to face the player), colour and custom data:
## custom = (shape, flash, poisoned, spawn fade-in).
func _upload(ppos: Vector2) -> void:
	var b := 0
	for i in count:
		var p := _pos[i]
		var s := _radius[i] * 2.0 * QUAD_PAD
		var dir := ppos - p
		var l := dir.length()
		dir = dir / l if l > 0.001 else Vector2.RIGHT
		var col := _color[i]
		_buf[b] = dir.x * s
		_buf[b + 1] = -dir.y * s
		_buf[b + 2] = 0.0
		_buf[b + 3] = p.x
		_buf[b + 4] = dir.y * s
		_buf[b + 5] = dir.x * s
		_buf[b + 6] = 0.0
		_buf[b + 7] = p.y
		_buf[b + 8] = col.r
		_buf[b + 9] = col.g
		_buf[b + 10] = col.b
		_buf[b + 11] = col.a
		_buf[b + 12] = _shape[i]
		# Driven enemies (bosses) are hit constantly: a softer flash keeps
		# their silhouette readable.
		var fl := 0.3 if _driven[i] == 1 else 1.0
		_buf[b + 13] = fl if (_flash[i] > 0.0 or _hp[i] <= 0.0) else 0.0
		_buf[b + 14] = 1.0 if _poison_t[i] > 0.0 else 0.0
		_buf[b + 15] = minf(_age[i] / SPAWN_FADE, 1.0)
		b += STRIDE
	_mm.buffer = _buf
	_mm.visible_instance_count = count
