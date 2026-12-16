class_name FloorRoom
extends RefCounted
## One cell of the floor map: where it is, what it is, and what the player
## has done there. Pure data; the single Room node is reconfigured from it.

enum Kind { START, COMBAT, TREASURE, BOSS }

var cell: Vector2i
var kind: Kind = Kind.COMBAT
## Steps from the start room (BFS distance).
var distance: int = 0
var data: RoomData
var wave: WaveProfile
var visited: bool = false
var cleared: bool = false
## Treasure room: its item was taken.
var looted: bool = false
## Treasure room: the item waiting on its altar.
var item: ItemData


func _init(p_cell: Vector2i = Vector2i.ZERO) -> void:
	cell = p_cell


## Rooms with no fight are cleared from the start.
func is_calm() -> bool:
	return kind == Kind.START or kind == Kind.TREASURE
