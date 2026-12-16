class_name BossController
extends Node2D
## Drives the floor boss. The boss's body is a "driven" row in the
## EnemySwarm, so bolts, homing, chain lightning and poison all hit it like
## any enemy; this node only moves it and runs its attacks:
##
##   CHASE -> TELEGRAPH (stops, red line shows the charge) -> CHARGE -> RECOVER
##   plus, on their own timers: rings of bone shards and minion summons.
##   Below enrage_at HP every timer runs faster and rings come in pairs.
##
## Draws the telegraph line and the boss's crown of candles.

enum Phase { IDLE, RISING, CHASE, TELEGRAPH, CHARGE, RECOVER, DEAD }

const RISE_TIME := 1.6

var data: BossData
var swarm: EnemySwarm
var bolts: HostileBoltPool
var room: Room
var phase: Phase = Phase.IDLE
var max_health: float = 1.0
var health: float = 1.0
var enraged: bool = false

var _id: int = 0
var _pos := Vector2.ZERO
var _t: float = 0.0
var _phase_t: float = 0.0
var _charge_timer: float = 0.0
var _ring_timer: float = 0.0
var _summon_timer: float = 0.0
var _extra_rings: int = 0
var _extra_ring_t: float = 0.0
var _ring_offset: float = 0.0
var _charge_dir := Vector2.RIGHT
var _charge_hit: bool = false


func setup(s: EnemySwarm, b: HostileBoltPool, r: Room) -> void:
	swarm = s
	bolts = b
	room = r


func is_active() -> bool:
	return phase != Phase.IDLE and phase != Phase.DEAD


## Raise the boss at a point. hp_scale makes later floors tougher.
func start(p_data: BossData, at: Vector2, hp_scale: float = 1.0) -> void:
	data = p_data
	max_health = data.max_health * hp_scale
	health = max_health
	enraged = false
	_pos = at
	_id = swarm.spawn_driven(data.body, at, max_health)
	_charge_timer = data.charge_interval * 0.6
	_ring_timer = data.ring_interval * 0.5
	_summon_timer = data.summon_interval * 0.5
	_extra_rings = 0
	_set_phase(Phase.RISING)
	Events.boss_spawned.emit(data.display_name, data.subtitle)
	Events.boss_health_changed.emit(health, max_health)


## Remove the boss without a kill (leaving the run, tests).
func stop() -> void:
	phase = Phase.IDLE
	_id = 0
	queue_redraw()


func position_now() -> Vector2:
	return _pos


func _process(delta: float) -> void:
	_t += delta
	if not is_active():
		return
	var i := swarm.index_of_id(_id)
	if i < 0 or not swarm.is_alive(i):
		_on_died()
		return
	var hp := swarm.health_of(i)
	if not is_equal_approx(hp, health):
		health = hp
		Events.boss_health_changed.emit(health, max_health)
	if not enraged and health <= max_health * data.enrage_at:
		enraged = true
		Events.boss_enraged.emit()
	if not RunState.player_alive:
		swarm.set_enemy_position(i, _pos)
		queue_redraw()
		return
	_phase_t += delta
	var ppos := RunState.player_position
	var speed_mult := 1.0 / data.enrage_interval_mult if enraged else 1.0
	match phase:
		Phase.RISING:
			if _phase_t >= RISE_TIME:
				_set_phase(Phase.CHASE)
		Phase.CHASE:
			_pos = _pos.move_toward(ppos, data.chase_speed * (1.15 if enraged else 1.0) * delta)
			_charge_timer -= delta * speed_mult
			if _charge_timer <= 0.0:
				_charge_dir = (ppos - _pos).normalized()
				if _charge_dir == Vector2.ZERO:
					_charge_dir = Vector2.DOWN
				_set_phase(Phase.TELEGRAPH)
		Phase.TELEGRAPH:
			# Keep tracking for most of the wind-up, then lock in.
			if _phase_t < data.telegraph_time * 0.7:
				var to := ppos - _pos
				if to.length_squared() > 1.0:
					_charge_dir = to.normalized()
			if _phase_t >= data.telegraph_time:
				_charge_hit = false
				_set_phase(Phase.CHARGE)
		Phase.CHARGE:
			_pos += _charge_dir * data.charge_speed * delta
			if not _charge_hit and _pos.distance_to(ppos) < data.body.radius + swarm.player_radius + 6.0:
				_charge_hit = true
				Events.player_hit.emit(data.charge_damage)
			var hit_wall := not room.bounds().grow(-data.body.radius).has_point(_pos)
			if _phase_t >= data.charge_time or hit_wall:
				Events.boss_slammed.emit(_pos)
				_set_phase(Phase.RECOVER)
		Phase.RECOVER:
			if _phase_t >= data.recover_time:
				_charge_timer = data.charge_interval
				_set_phase(Phase.CHASE)
	var r := data.body.radius
	_pos = _pos.clamp(room.bounds().position + Vector2(r, r), room.bounds().end - Vector2(r, r))
	swarm.set_enemy_position(i, _pos)
	if phase != Phase.RISING:
		_tick_ring(delta, speed_mult)
		_tick_summon(delta, speed_mult)
	queue_redraw()


func _tick_ring(delta: float, speed_mult: float) -> void:
	_ring_timer -= delta * speed_mult
	if _ring_timer <= 0.0 and phase != Phase.CHARGE:
		_ring_timer = data.ring_interval
		_fire_ring()
		_extra_rings = data.enrage_extra_rings if enraged else 0
		_extra_ring_t = 0.35
	if _extra_rings > 0:
		_extra_ring_t -= delta
		if _extra_ring_t <= 0.0:
			_extra_rings -= 1
			_extra_ring_t = 0.35
			_fire_ring()


func _fire_ring() -> void:
	# Each ring is rotated half a gap so standing still doesn't stay safe.
	_ring_offset += PI / maxf(data.ring_count, 1)
	bolts.ring(_pos, data.ring_count, data.bolt_speed, data.bolt_radius, data.bolt_damage, data.bolt_color, _ring_offset, data.body.radius + 6.0)


func _tick_summon(delta: float, speed_mult: float) -> void:
	if data.summon_enemy == null or data.summon_count <= 0:
		return
	_summon_timer -= delta * speed_mult
	if _summon_timer <= 0.0:
		_summon_timer = data.summon_interval
		for k in data.summon_count:
			var at := _pos + Vector2.from_angle(TAU * k / data.summon_count) * (data.body.radius + 40.0)
			swarm.spawn(data.summon_enemy, at)


func _set_phase(p: Phase) -> void:
	phase = p
	_phase_t = 0.0


func _on_died() -> void:
	phase = Phase.DEAD
	health = 0.0
	Events.boss_health_changed.emit(0.0, max_health)
	Events.boss_defeated.emit(_pos)
	queue_redraw()


func _draw() -> void:
	if data == null or not is_active():
		return
	var r := data.body.radius
	if phase == Phase.RISING:
		var k := clampf(_phase_t / RISE_TIME, 0.0, 1.0)
		draw_circle(_pos, r * (2.4 - 1.2 * k), Color(0.6, 0.05, 0.05, 0.25 * (1.0 - k)))
		draw_arc(_pos, r * (0.5 + 1.8 * k), 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.8 * (1.0 - k)), 4.0)
	if phase == Phase.TELEGRAPH:
		var k := clampf(_phase_t / data.telegraph_time, 0.0, 1.0)
		var end := _pos + _charge_dir * data.charge_speed * data.charge_time
		var a := 0.25 + 0.5 * k
		draw_line(_pos, end, Color(0.9, 0.1, 0.08, a * 0.35), r * 2.0)
		draw_line(_pos, end, Color(1.0, 0.4, 0.25, a), 3.0)
		draw_arc(_pos, r + 10.0 + 8.0 * sin(_t * 30.0), 0.0, TAU, 32, Color(1.0, 0.3, 0.2, a), 3.0)
	# Crown of candle flames over its head; red when enraged.
	var flame := Color(1.0, 0.25, 0.15) if enraged else Color(1.0, 0.7, 0.3)
	for k in 5:
		var ang := -PI * 0.5 + (k - 2) * 0.38
		var at := _pos + Vector2.from_angle(ang) * (r + 10.0)
		var flick := 0.8 + 0.2 * sin(_t * 11.0 + k * 1.3)
		draw_circle(at, 9.0 * flick, Color(flame.r, flame.g, flame.b, 0.18))
		draw_circle(at, 3.5 * flick, flame.lightened(0.3))
