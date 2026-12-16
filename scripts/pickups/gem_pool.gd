class_name GemPool
extends Node2D
## Soul shards dropped by enemies. Packed arrays + one MultiMesh, like the
## swarm. Shards inside the player's pickup radius fly to them and give XP.
## When the room is cleared every shard on the floor flies to the player.

@export var capacity: int = 1500
@export var shader: Shader = preload("res://assets/shaders/soul_bolt.gdshader")
const SIZE := 22.0
const FLY_ACCEL := 1800.0
const COLOR_SMALL := Color(0.45, 0.85, 0.8)
const COLOR_BIG := Color(0.7, 0.55, 1.0)

var count: int = 0
var player: Player
var vacuum: bool = false

var _pos := PackedVector2Array()
var _xp := PackedInt32Array()
var _speed := PackedFloat32Array()
var _flying := PackedByteArray()
var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _t: float = 0.0


func _ready() -> void:
	_pos.resize(capacity)
	_xp.resize(capacity)
	_speed.resize(capacity)
	_flying.resize(capacity)
	_buf.resize(capacity * 12)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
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
	mat.set_shader_parameter("intensity", 0.6)
	mmi.material = mat
	add_child(mmi)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.room_cleared.connect(func(_d: int) -> void: vacuum = true)
	Events.room_sealed.connect(func(_d: int) -> void: vacuum = false)


func setup(p: Player) -> void:
	player = p


func spawn(at: Vector2, xp: int) -> void:
	if xp <= 0:
		return
	if count >= capacity:
		# Full: fold the XP into a random existing shard instead.
		_xp[randi() % count] += xp
		return
	_pos[count] = at
	_xp[count] = xp
	_speed[count] = 0.0
	_flying[count] = 0
	count += 1


func total_xp_on_floor() -> int:
	var n := 0
	for i in count:
		n += _xp[i]
	return n


## Give the player every shard still on the floor (leaving a room).
func collect_all() -> void:
	if player != null:
		var xp := total_xp_on_floor()
		if xp > 0:
			player.experience.add_xp(xp)
	clear_all()


func clear_all() -> void:
	count = 0
	vacuum = false
	_mm.visible_instance_count = 0


func _on_enemy_killed(at: Vector2, xp: int) -> void:
	spawn(at, xp)


func _process(delta: float) -> void:
	_t += delta
	if player == null:
		return
	var ppos := player.global_position
	var reach := player.pickup_radius()
	var reach_sq := reach * reach
	var grab := player.movement.radius + 6.0
	var i := 0
	while i < count:
		var p := _pos[i]
		var to := ppos - p
		var dsq := to.length_squared()
		if _flying[i] == 0 and (vacuum or dsq < reach_sq):
			_flying[i] = 1
			_speed[i] = -120.0  # little hop away first
		if _flying[i] == 1:
			_speed[i] += FLY_ACCEL * delta
			var d := sqrt(dsq)
			if d < grab + _speed[i] * delta:
				player.experience.add_xp(_xp[i])
				_remove(i)
				continue
			_pos[i] = p + to / maxf(d, 0.001) * _speed[i] * delta
		i += 1
	_upload()


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		_pos[i] = _pos[last]
		_xp[i] = _xp[last]
		_speed[i] = _speed[last]
		_flying[i] = _flying[last]
	count = last


func _upload() -> void:
	var b := 0
	for i in count:
		var p := _pos[i]
		var big := _xp[i] >= 3
		var s := SIZE * (1.35 if big else 1.0) * (1.0 + 0.12 * sin(_t * 6.0 + i))
		var col := COLOR_BIG if big else COLOR_SMALL
		# Diamond: a 45-degree rotated quad.
		var a := s * 0.7071
		_buf[b] = a
		_buf[b + 1] = -a
		_buf[b + 2] = 0.0
		_buf[b + 3] = p.x
		_buf[b + 4] = a
		_buf[b + 5] = a
		_buf[b + 6] = 0.0
		_buf[b + 7] = p.y
		_buf[b + 8] = col.r
		_buf[b + 9] = col.g
		_buf[b + 10] = col.b
		_buf[b + 11] = 0.9
		b += 12
	_mm.buffer = _buf
	_mm.visible_instance_count = count
