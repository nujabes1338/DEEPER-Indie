class_name Room
extends Node2D
## One arena room. Owns its state machine (doors open -> sealed horde ->
## mop-up -> cleared) and draws its walls and doors. The floor is a
## ColorRect child with a shader. Origin is the room's top-left inner corner.

enum State { IDLE, SEALED, MOP_UP, CLEARED }
enum Side { NORTH, EAST, SOUTH, WEST }

@export var data: RoomData

var state: State = State.IDLE
var depth: int = 1
var spawner: SpawnDirector
var swarm: EnemySwarm
## Seconds until the doors seal (IDLE only).
var seal_timer: float = 0.0
## How close (px) the player must get to an open door to walk through.
const DOOR_TRIGGER := 46.0

var _door_anim: float = 1.0   # 0 = shut, 1 = open (bars slide)
var _t: float = 0.0

@onready var _floor: ColorRect = $Floor


func setup(s: SpawnDirector, sw: EnemySwarm) -> void:
	spawner = s
	swarm = sw
	swarm.bounds = bounds()
	_floor.position = Vector2.ZERO
	_floor.size = data.size
	var mat := _floor.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("room_size", data.size)
		mat.set_shader_parameter("stone", data.floor_color)
		mat.set_shader_parameter("mortar", data.mortar_color)


## Start (or restart) the room at a given depth. Doors open, then seal.
func begin(p_depth: int) -> void:
	depth = p_depth
	seal_timer = spawner.profile.seal_delay
	_set_state(State.IDLE)


func bounds() -> Rect2:
	return Rect2(Vector2.ZERO, data.size)


func is_locked() -> bool:
	return state == State.SEALED or state == State.MOP_UP


## Wave seconds left while sealed (0 otherwise).
func wave_time_left() -> float:
	if state != State.SEALED:
		return 0.0
	return maxf(spawner.profile.duration - spawner.wave_time, 0.0)


func door_position(side: int) -> Vector2:
	var s := data.size
	match side:
		Side.NORTH: return Vector2(s.x * 0.5, 0.0)
		Side.EAST: return Vector2(s.x, s.y * 0.5)
		Side.SOUTH: return Vector2(s.x * 0.5, s.y)
		_: return Vector2(0.0, s.y * 0.5)


func furthest_door(from: Vector2) -> int:
	var best := 0
	var best_d := -1.0
	for side in 4:
		var d := from.distance_squared_to(door_position(side))
		if d > best_d:
			best_d = d
			best = side
	return best


## Debug / tests: end the horde timer now.
func end_wave() -> void:
	if state == State.SEALED:
		spawner.wave_time = spawner.profile.duration


func _process(delta: float) -> void:
	_t += delta
	var target := 0.0 if is_locked() else 1.0
	_door_anim = move_toward(_door_anim, target, delta * 3.0)
	match state:
		State.IDLE:
			seal_timer -= delta
			if seal_timer <= 0.0:
				_set_state(State.SEALED)
		State.SEALED:
			if spawner.wave_time >= spawner.profile.duration:
				_set_state(State.MOP_UP)
		State.MOP_UP:
			if swarm.alive_count() == 0:
				_set_state(State.CLEARED)
		State.CLEARED:
			for side in 4:
				if RunState.player_position.distance_to(door_position(side)) < DOOR_TRIGGER:
					Events.door_entered.emit(side)
					break
	queue_redraw()


func _set_state(s: State) -> void:
	state = s
	match s:
		State.SEALED:
			spawner.start(depth)
			Events.room_sealed.emit(depth)
		State.MOP_UP:
			spawner.stop()
			Events.wave_ended.emit()
		State.CLEARED:
			spawner.stop()
			Events.room_cleared.emit(depth)
		State.IDLE:
			spawner.stop()
	Events.room_state_changed.emit(s)


# --- Drawing ------------------------------------------------------------

func _draw() -> void:
	var s := data.size
	var w := data.wall_thickness
	var half := data.door_width * 0.5
	# Wall slabs, split around each door gap.
	var segs: Array[Rect2] = [
		Rect2(-w, -w, s.x * 0.5 - half + w, w), Rect2(s.x * 0.5 + half, -w, s.x * 0.5 - half + w, w),
		Rect2(-w, s.y, s.x * 0.5 - half + w, w), Rect2(s.x * 0.5 + half, s.y, s.x * 0.5 - half + w, w),
		Rect2(-w, 0, w, s.y * 0.5 - half), Rect2(-w, s.y * 0.5 + half, w, s.y * 0.5 - half),
		Rect2(s.x, 0, w, s.y * 0.5 - half), Rect2(s.x, s.y * 0.5 + half, w, s.y * 0.5 - half),
	]
	for r in segs:
		draw_rect(r, data.wall_color)
		draw_rect(r, data.wall_edge_color, false, 2.0)
	# Inner lip.
	draw_rect(Rect2(Vector2.ZERO, s), data.wall_edge_color, false, 3.0)
	# Candles along the walls.
	for k in 6:
		var fx := s.x * (0.12 + 0.152 * k)
		if absf(fx - s.x * 0.5) < half + 40.0:
			continue
		_candle(Vector2(fx, -w * 0.5), k)
		_candle(Vector2(fx, s.y + w * 0.5), k + 7)
	for k in 4:
		var fy := s.y * (0.15 + 0.233 * k)
		if absf(fy - s.y * 0.5) < half + 40.0:
			continue
		_candle(Vector2(-w * 0.5, fy), k + 13)
		_candle(Vector2(s.x + w * 0.5, fy), k + 19)
	for side in 4:
		_draw_door(side)


func _candle(at: Vector2, seed_i: int) -> void:
	var flick := 0.8 + 0.2 * sin(_t * 9.0 + seed_i * 1.7) * sin(_t * 5.3 + seed_i)
	draw_circle(at, 34.0 * flick, Color(1.0, 0.55, 0.2, 0.05))
	draw_circle(at, 18.0 * flick, Color(1.0, 0.6, 0.25, 0.08))
	draw_circle(at, 4.0, Color(1.0, 0.85, 0.55, 0.9 * flick))


func _draw_door(side: int) -> void:
	var c := door_position(side)
	var w := data.wall_thickness
	var half := data.door_width * 0.5
	var horizontal := side == Side.NORTH or side == Side.SOUTH
	var out := -1.0 if (side == Side.NORTH or side == Side.WEST) else 1.0
	var rect: Rect2
	if horizontal:
		rect = Rect2(c.x - half, (c.y - w) if out < 0.0 else c.y, data.door_width, w)
	else:
		rect = Rect2((c.x - w) if out < 0.0 else c.x, c.y - half, w, data.door_width)
	draw_rect(rect, Color(0.01, 0.008, 0.01))
	var shut := 1.0 - _door_anim
	if shut > 0.01:
		# Iron bars slam down; glowing red while locked.
		var pulse := 0.6 + 0.4 * sin(_t * 4.0)
		var col := data.locked_color.lerp(Color(1, 0.3, 0.2), pulse * 0.3)
		var bars := 6
		for b in bars:
			var f := (b + 0.5) / bars
			if horizontal:
				var x := rect.position.x + rect.size.x * f
				var y0 := rect.position.y + (rect.size.y * (1.0 - shut) if out < 0.0 else 0.0)
				draw_line(Vector2(x, y0), Vector2(x, y0 + rect.size.y * shut), col, 5.0)
			else:
				var y := rect.position.y + rect.size.y * f
				var x0 := rect.position.x + (rect.size.x * (1.0 - shut) if out < 0.0 else 0.0)
				draw_line(Vector2(x0, y), Vector2(x0 + rect.size.x * shut, y), col, 5.0)
		draw_rect(rect, Color(col.r, col.g, col.b, 0.12 * shut))
	else:
		# Open: a warm glow from beyond, pulsing when the room is cleared.
		var glow := 0.25 + (0.2 * sin(_t * 3.0) if state == State.CLEARED else 0.0)
		draw_rect(rect, Color(data.open_color.r, data.open_color.g, data.open_color.b, glow * 0.5))
	draw_rect(rect, data.wall_edge_color, false, 2.0)
