class_name Room
extends Node2D
## The arena. There is one Room node; the FloorDirector reconfigures it for
## every map cell (size, which walls have doors, what kind of fight).
## Owns the fight's state machine and draws walls and doors. The floor is a
## ColorRect child with a shader. Origin is the room's top-left inner corner.
##
##   COMBAT: IDLE (doors grind shut) -> SEALED (horde timer) -> MOP_UP -> CLEARED
##   BOSS:   IDLE -> SEALED (until boss_defeated()) -> CLEARED
##   Calm rooms (start, treasure, already cleared) go straight to CLEARED.

enum State { IDLE, SEALED, MOP_UP, CLEARED }
enum Side { NORTH, EAST, SOUTH, WEST }
enum Mode { CALM, COMBAT, BOSS }

@export var data: RoomData

var state: State = State.IDLE
var mode: Mode = Mode.CALM
## Index of this room in the floor layout (sent with room signals).
var room_id: int = 0
var spawner: SpawnDirector
var swarm: EnemySwarm
## Seconds until the doors seal (IDLE only).
var seal_timer: float = 0.0
## 1 per side (N, E, S, W) that has a door; walls fill the rest.
var doors := PackedByteArray([1, 1, 1, 1])
## Per side: FloorRoom.Kind of the room beyond (tints the door frame), -1 none.
var door_kinds := PackedInt32Array([-1, -1, -1, -1])
## How close (px) the player must get to an open door to walk through.
const DOOR_TRIGGER := 46.0
const BOSS_DOOR := Color(0.85, 0.12, 0.1)
const TREASURE_DOOR := Color(0.95, 0.75, 0.25)

var _hp_scale: float = 1.0
var _rate_scale: float = 1.0
var _door_anim: float = 1.0   # 0 = shut, 1 = open (bars slide)
var _t: float = 0.0

@onready var _floor: ColorRect = $Floor


func setup(s: SpawnDirector, sw: EnemySwarm) -> void:
	spawner = s
	swarm = sw
	_apply_data()


## Reshape the room for a new map cell. Call before one of the begin_*().
func configure(p_data: RoomData, p_doors: PackedByteArray, p_kinds: PackedInt32Array, p_id: int) -> void:
	data = p_data
	doors = p_doors
	door_kinds = p_kinds
	room_id = p_id
	_apply_data()
	queue_redraw()


func _apply_data() -> void:
	swarm.bounds = bounds()
	_floor.position = Vector2.ZERO
	_floor.size = data.size
	var mat := _floor.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("room_size", data.size)
		mat.set_shader_parameter("stone", data.floor_color)
		mat.set_shader_parameter("mortar", data.mortar_color)


## A fight: doors open briefly, then seal and the horde starts.
func begin_combat(hp_scale: float, rate_scale: float) -> void:
	_begin(Mode.COMBAT, hp_scale, rate_scale)


## Boss fight: seals like combat, but only boss_defeated() opens the doors.
func begin_boss(hp_scale: float, rate_scale: float) -> void:
	_begin(Mode.BOSS, hp_scale, rate_scale)


## No fight here (start, treasure, or a room already cleared): doors open.
## Does not emit room_cleared (nothing was cleared just now).
func enter_calm() -> void:
	mode = Mode.CALM
	_door_anim = 1.0
	seal_timer = 0.0
	spawner.stop()
	state = State.CLEARED
	Events.room_state_changed.emit(state)


func _begin(m: Mode, hp_scale: float, rate_scale: float) -> void:
	mode = m
	_hp_scale = hp_scale
	_rate_scale = rate_scale
	_door_anim = 1.0
	seal_timer = spawner.profile.seal_delay
	_set_state(State.IDLE)


## Boss room: the boss died. Its minions crumble and the doors open.
func boss_defeated() -> void:
	if mode != Mode.BOSS or not is_locked():
		return
	swarm.kill_all()
	_set_state(State.CLEARED)


func bounds() -> Rect2:
	return Rect2(Vector2.ZERO, data.size)


func is_locked() -> bool:
	return state == State.SEALED or state == State.MOP_UP


func has_door(side: int) -> bool:
	return doors[side] == 1


## Wave seconds left while sealed in a combat room (0 otherwise).
func wave_time_left() -> float:
	if state != State.SEALED or mode != Mode.COMBAT:
		return 0.0
	return maxf(spawner.profile.duration - spawner.wave_time, 0.0)


func door_position(side: int) -> Vector2:
	var s := data.size
	match side:
		Side.NORTH: return Vector2(s.x * 0.5, 0.0)
		Side.EAST: return Vector2(s.x, s.y * 0.5)
		Side.SOUTH: return Vector2(s.x * 0.5, s.y)
		_: return Vector2(0.0, s.y * 0.5)


## The existing door furthest from a point (swarm bursts pour in there).
func furthest_door(from: Vector2) -> int:
	var best := 0
	var best_d := -1.0
	for side in 4:
		if not has_door(side):
			continue
		var d := from.distance_squared_to(door_position(side))
		if d > best_d:
			best_d = d
			best = side
	return best


## Debug / tests: end the horde timer now (combat rooms only).
func end_wave() -> void:
	if state == State.SEALED and mode == Mode.COMBAT:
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
			if mode == Mode.COMBAT and spawner.wave_time >= spawner.profile.duration:
				_set_state(State.MOP_UP)
		State.MOP_UP:
			if swarm.alive_count() == 0:
				_set_state(State.CLEARED)
		State.CLEARED:
			for side in 4:
				if has_door(side) and RunState.player_position.distance_to(door_position(side)) < DOOR_TRIGGER:
					Events.door_entered.emit(side)
					break
	queue_redraw()


func _set_state(s: State) -> void:
	state = s
	match s:
		State.SEALED:
			spawner.start(_hp_scale, _rate_scale)
			Events.room_sealed.emit(room_id)
		State.MOP_UP:
			spawner.stop()
			Events.wave_ended.emit()
		State.CLEARED:
			spawner.stop()
			Events.room_cleared.emit(room_id)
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
		if has_door(side):
			_draw_door(side)
		else:
			_draw_sealed_wall(side)


func _candle(at: Vector2, seed_i: int) -> void:
	var flick := 0.8 + 0.2 * sin(_t * 9.0 + seed_i * 1.7) * sin(_t * 5.3 + seed_i)
	draw_circle(at, 34.0 * flick, Color(1.0, 0.55, 0.2, 0.05))
	draw_circle(at, 18.0 * flick, Color(1.0, 0.6, 0.25, 0.08))
	draw_circle(at, 4.0, Color(1.0, 0.85, 0.55, 0.9 * flick))


func _door_rect(side: int) -> Rect2:
	var c := door_position(side)
	var w := data.wall_thickness
	var half := data.door_width * 0.5
	match side:
		Side.NORTH: return Rect2(c.x - half, c.y - w, data.door_width, w)
		Side.SOUTH: return Rect2(c.x - half, c.y, data.door_width, w)
		Side.WEST: return Rect2(c.x - w, c.y - half, w, data.door_width)
		_: return Rect2(c.x, c.y - half, w, data.door_width)


## No room beyond this side: brick the gap up.
func _draw_sealed_wall(side: int) -> void:
	var rect := _door_rect(side)
	draw_rect(rect, data.wall_color)
	var horizontal := side == Side.NORTH or side == Side.SOUTH
	var inner := rect.position + (Vector2(0, rect.size.y) if side == Side.NORTH else Vector2.ZERO)
	if side == Side.WEST:
		inner = rect.position + Vector2(rect.size.x, 0)
	var along := Vector2(rect.size.x, 0) if horizontal else Vector2(0, rect.size.y)
	draw_line(inner, inner + along, data.wall_edge_color, 3.0)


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
	# Frame tinted by what lies beyond: red for the boss, gold for treasure.
	var kind := door_kinds[side]
	if kind == FloorRoom.Kind.BOSS or kind == FloorRoom.Kind.TREASURE:
		var tint := BOSS_DOOR if kind == FloorRoom.Kind.BOSS else TREASURE_DOOR
		var pulse := 0.65 + 0.35 * sin(_t * 2.5)
		draw_rect(rect.grow(6.0), Color(tint.r, tint.g, tint.b, 0.5 * pulse), false, 5.0)
		draw_rect(rect.grow(14.0), Color(tint.r, tint.g, tint.b, 0.15 * pulse), false, 8.0)
		if kind == FloorRoom.Kind.BOSS:
			_draw_skull(rect.get_center(), Color(tint.r, tint.g, tint.b, 0.9))
	else:
		draw_rect(rect, data.wall_edge_color, false, 2.0)


## A tiny skull glyph over the boss door.
func _draw_skull(at: Vector2, col: Color) -> void:
	draw_circle(at + Vector2(0, -3), 11.0, col)
	draw_rect(Rect2(at + Vector2(-7, 4), Vector2(14, 8)), col)
	draw_circle(at + Vector2(-4.5, -3), 3.2, Color(0.02, 0.01, 0.01))
	draw_circle(at + Vector2(4.5, -3), 3.2, Color(0.02, 0.01, 0.01))
	for k in 3:
		draw_line(at + Vector2(-4 + k * 4, 6), at + Vector2(-4 + k * 4, 12), Color(0.02, 0.01, 0.01), 1.5)
