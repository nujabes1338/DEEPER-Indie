class_name ProjectilePool
extends Node2D
## All player bolts, stored as packed arrays and drawn with one MultiMesh.
## "Pooling" here is just reusing array slots: spawning never allocates and
## nothing is ever queue_free()'d.
##
## The pool only moves bolts and detects hits. What a hit *does* (damage,
## poison, chain, split) is decided by the AttackPipeline in resolve_hit().

@export var capacity: int = 2048
@export var shader: Shader = preload("res://assets/shaders/soul_bolt.gdshader")
const QUAD_PAD := 2.2
## Homing bolts re-pick a target every this many frames (staggered).
const RETARGET_FRAMES := 4

var count: int = 0
var swarm: EnemySwarm
var pipeline: AttackPipeline
var bounds := Rect2(-10000, -10000, 20000, 20000)
var homing_radius: float = 300.0

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _damage := PackedFloat32Array()
var _pierce := PackedInt32Array()
var _last_hit := PackedInt32Array()
var _gen := PackedInt32Array()
var _homing := PackedFloat32Array()
var _steer := PackedVector2Array()
var _has_steer := PackedByteArray()
var _color := PackedColorArray()
var _frame: int = 0

var _mm: MultiMesh
var _buf := PackedFloat32Array()


func _ready() -> void:
	_pos.resize(capacity)
	_vel.resize(capacity)
	_life.resize(capacity)
	_radius.resize(capacity)
	_damage.resize(capacity)
	_pierce.resize(capacity)
	_last_hit.resize(capacity)
	_gen.resize(capacity)
	_homing.resize(capacity)
	_steer.resize(capacity)
	_has_steer.resize(capacity)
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
	# Without a fixed AABB the MultiMesh can be culled for good after a frame
	# with zero instances (its computed bounds collapse).
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = _mm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mmi.material = mat
	add_child(mmi)


func setup(s: EnemySwarm, p: AttackPipeline) -> void:
	swarm = s
	pipeline = p


## gen 0 = a bolt from the volley, 1 = a shard from a split.
func spawn(at: Vector2, velocity: Vector2, lifetime: float, radius: float, dmg: float,
		pierce: int, gen: int, homing: float, color: Color, exclude_id: int = 0) -> void:
	if count >= capacity:
		return
	var i := count
	_pos[i] = at
	_vel[i] = velocity
	_life[i] = lifetime
	_radius[i] = radius
	_damage[i] = dmg
	_pierce[i] = pierce
	_last_hit[i] = exclude_id
	_gen[i] = gen
	_homing[i] = homing
	_has_steer[i] = 0
	_color[i] = color
	count += 1


func damage_of(i: int) -> float:
	return _damage[i]


func gen_of(i: int) -> int:
	return _gen[i]


func position_of(i: int) -> Vector2:
	return _pos[i]


func velocity_of(i: int) -> Vector2:
	return _vel[i]


func clear_all() -> void:
	count = 0
	_mm.visible_instance_count = 0


func _process(delta: float) -> void:
	_frame += 1
	var i := 0
	while i < count:
		_life[i] -= delta
		var v := _vel[i]
		# Homing: steer toward the nearest enemy near the bolt.
		if _homing[i] > 0.0 and swarm:
			if (i + _frame) % RETARGET_FRAMES == 0:
				var t := swarm.nearest_in_radius(_pos[i], homing_radius)
				_has_steer[i] = 1 if t >= 0 else 0
				if t >= 0:
					_steer[i] = swarm.position_of(t)
			if _has_steer[i] == 1:
				var want := (_steer[i] - _pos[i]).angle()
				var cur := v.angle()
				var turn := clampf(wrapf(want - cur, -PI, PI), -_homing[i] * delta, _homing[i] * delta)
				v = v.rotated(turn)
				_vel[i] = v
		var p := _pos[i] + v * delta
		_pos[i] = p
		var remove := _life[i] <= 0.0 or not bounds.has_point(p)
		if not remove and swarm:
			var hit := swarm.hit_test(p, _radius[i], _last_hit[i])
			if hit >= 0:
				_last_hit[i] = swarm.id_of(hit)
				if pipeline:
					pipeline.resolve_hit(self, i, hit)
				else:
					swarm.damage(hit, _damage[i])
				if _pierce[i] > 0:
					_pierce[i] -= 1
				else:
					remove = true
		if remove:
			_remove(i)
		else:
			i += 1
	_upload()


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_life[i] = _life[last]
		_radius[i] = _radius[last]
		_damage[i] = _damage[last]
		_pierce[i] = _pierce[last]
		_last_hit[i] = _last_hit[last]
		_gen[i] = _gen[last]
		_homing[i] = _homing[last]
		_steer[i] = _steer[last]
		_has_steer[i] = _has_steer[last]
		_color[i] = _color[last]
	count = last


func _upload() -> void:
	var b := 0
	for i in count:
		var p := _pos[i]
		var s := _radius[i] * 2.0 * QUAD_PAD
		# Stretch along velocity for a comet look.
		var dir := _vel[i].normalized()
		var lx := dir * (s * 1.7)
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
