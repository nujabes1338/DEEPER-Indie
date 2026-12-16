class_name HostileBoltPool
extends Node2D
## Enemy projectiles (the boss's bone shards). Same pattern as the player's
## ProjectilePool: packed arrays and one MultiMesh, no nodes. A bolt that
## touches the player deals its damage once and vanishes.

@export var capacity: int = 512
@export var shader: Shader = preload("res://assets/shaders/soul_bolt.gdshader")
const QUAD_PAD := 2.4

var count: int = 0
var player_radius: float = 14.0
## Bolts leaving this rectangle (the room) vanish.
var bounds := Rect2(-10000, -10000, 20000, 20000)
## False after death or victory: bolts keep flying but stop hurting.
var harmful: bool = true

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _radius := PackedFloat32Array()
var _damage := PackedFloat32Array()
var _color := PackedColorArray()
var _mm: MultiMesh
var _buf := PackedFloat32Array()


func _ready() -> void:
	_pos.resize(capacity)
	_vel.resize(capacity)
	_radius.resize(capacity)
	_damage.resize(capacity)
	_color.resize(capacity)
	_buf.resize(capacity * 12)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = capacity
	_mm.visible_instance_count = 0
	# Fixed AABB: see EnemySwarm (MultiMesh culled after an empty frame).
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = _mm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mmi.material = mat
	add_child(mmi)
	Events.player_died.connect(func() -> void: harmful = false)


func spawn(at: Vector2, velocity: Vector2, radius: float, dmg: float, color: Color) -> void:
	if count >= capacity:
		return
	_pos[count] = at
	_vel[count] = velocity
	_radius[count] = radius
	_damage[count] = dmg
	_color[count] = color
	count += 1


## A ring of n bolts starting start_dist from a point, rotated by offset radians.
func ring(at: Vector2, n: int, speed: float, radius: float, dmg: float, color: Color,
		offset: float = 0.0, start_dist: float = 30.0) -> void:
	for k in n:
		var dir := Vector2.from_angle(offset + TAU * k / maxf(n, 1))
		spawn(at + dir * start_dist, dir * speed, radius, dmg, color)


func clear_all() -> void:
	count = 0
	_mm.visible_instance_count = 0


func _process(delta: float) -> void:
	var ppos := RunState.player_position
	var i := 0
	while i < count:
		var p := _pos[i] + _vel[i] * delta
		_pos[i] = p
		var remove := not bounds.has_point(p)
		if not remove:
			var touch := _radius[i] + player_radius
			if p.distance_squared_to(ppos) < touch * touch:
				if harmful:
					Events.player_hit.emit(_damage[i])
				remove = true
		if remove:
			var last := count - 1
			_pos[i] = _pos[last]
			_vel[i] = _vel[last]
			_radius[i] = _radius[last]
			_damage[i] = _damage[last]
			_color[i] = _color[last]
			count = last
		else:
			i += 1
	_upload()


func _upload() -> void:
	var b := 0
	for i in count:
		var p := _pos[i]
		var s := _radius[i] * 2.0 * QUAD_PAD
		var dir := _vel[i].normalized()
		var lx := dir * (s * 1.4)
		var ly := dir.orthogonal() * s
		var col := _color[i]
		_buf[b] = lx.x
		_buf[b + 1] = ly.x
		_buf[b + 2] = 0.0
		_buf[b + 3] = p.x
		_buf[b + 4] = lx.y
		_buf[b + 5] = ly.y
		_buf[b + 6] = 0.0
		_buf[b + 7] = p.y
		_buf[b + 8] = col.r
		_buf[b + 9] = col.g
		_buf[b + 10] = col.b
		_buf[b + 11] = col.a
		b += 12
	_mm.buffer = _buf
	_mm.visible_instance_count = count
