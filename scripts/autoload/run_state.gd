extends Node
## Lightweight per-run state that many systems read but nobody owns.
## Reset at the start of every run.

var player_position: Vector2 = Vector2.ZERO
var player_alive: bool = true
var elapsed: float = 0.0
var kills: int = 0
var rooms_cleared: int = 0
## Seed the current floor was generated from (shown on the end screen).
var floor_seed: int = 0
var won: bool = false


func _ready() -> void:
	Events.enemy_killed.connect(func(_p: Vector2, _xp: int) -> void: kills += 1)
	Events.room_cleared.connect(func(_d: int) -> void: rooms_cleared += 1)
	Events.player_died.connect(func() -> void: player_alive = false)
	Events.floor_completed.connect(func() -> void: won = true)


func reset() -> void:
	player_position = Vector2.ZERO
	player_alive = true
	elapsed = 0.0
	kills = 0
	rooms_cleared = 0
	floor_seed = 0
	won = false
