class_name SpawnDirector
extends Node
## Feeds the swarm while the room is sealed. Reads everything from a
## WaveProfile. Spawns just off-screen inside the room, plus periodic bursts
## that pour through one of the (locked) doors.

## Room calls start()/stop(); spawning only happens while active.
var active: bool = false
var profile: WaveProfile
var swarm: EnemySwarm
var room: Room
## Set per room by the floor: deeper into the floor = tougher and denser.
var hp_scale: float = 1.0
var rate_scale: float = 1.0
var wave_time: float = 0.0

var _accum: float = 0.0
var _burst_timer: float = 0.0

## Don't spawn closer to the player than this (about off-screen).
const MIN_PLAYER_DIST := 520.0
const MAX_PLAYER_DIST := 780.0


func setup(p: WaveProfile, s: EnemySwarm, r: Room) -> void:
	profile = p
	swarm = s
	room = r


func start(p_hp_scale: float = 1.0, p_rate_scale: float = 1.0) -> void:
	hp_scale = p_hp_scale
	rate_scale = p_rate_scale
	wave_time = 0.0
	_accum = 0.0
	_burst_timer = profile.burst_interval * 0.5
	swarm.health_scale = hp_scale
	active = true


func stop() -> void:
	active = false


func current_rate() -> float:
	var t := clampf(wave_time / maxf(profile.duration, 0.01), 0.0, 1.0)
	return lerpf(profile.rate_start, profile.rate_end, t) * rate_scale


func _process(delta: float) -> void:
	if not active or profile == null:
		return
	wave_time += delta
	_accum += current_rate() * delta
	while _accum >= 1.0:
		_accum -= 1.0
		if swarm.count < profile.max_alive:
			var e := _pick_enemy()
			if e:
				swarm.spawn(e, _pick_position())
	if profile.burst_enemy and profile.burst_interval > 0.0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer += profile.burst_interval
			door_burst(profile.burst_size)


## A tight pack pours in through the door furthest from the player.
func door_burst(n: int) -> void:
	var door := room.door_position(room.furthest_door(RunState.player_position))
	var inward := (room.bounds().get_center() - door).normalized()
	for i in n:
		var at := door + inward * randf_range(10.0, 90.0) + inward.orthogonal() * randf_range(-60.0, 60.0)
		swarm.spawn(profile.burst_enemy, at)


## Debug / tests: spawn n regular enemies right now.
func burst(n: int) -> void:
	for i in n:
		var e := _pick_enemy()
		if e:
			swarm.spawn(e, _pick_position())


func _pick_enemy() -> EnemyData:
	var total := 0.0
	for k in profile.enemies.size():
		if wave_time >= _unlock(k):
			total += profile.weights[k] if k < profile.weights.size() else 1.0
	if total <= 0.0:
		return profile.enemies[0] if profile.enemies.size() > 0 else null
	var roll := randf() * total
	for k in profile.enemies.size():
		if wave_time < _unlock(k):
			continue
		roll -= profile.weights[k] if k < profile.weights.size() else 1.0
		if roll <= 0.0:
			return profile.enemies[k]
	return profile.enemies[profile.enemies.size() - 1]


func _unlock(k: int) -> float:
	return profile.unlock_times[k] if k < profile.unlock_times.size() else 0.0


## A point in a ring just off-screen around the player, kept inside the
## room. Falls back to the farthest candidate if the room is too tight.
func _pick_position() -> Vector2:
	var r := room.bounds().grow(-40.0)
	var ppos := RunState.player_position
	var best := r.get_center()
	var best_d := -1.0
	for attempt in 10:
		var p := ppos + Vector2.from_angle(randf() * TAU) * randf_range(MIN_PLAYER_DIST, MAX_PLAYER_DIST)
		p = p.clamp(r.position, r.end)
		var d := p.distance_to(ppos)
		if d >= MIN_PLAYER_DIST * 0.8:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
