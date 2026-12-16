class_name FloorData
extends Resource
## Everything about one floor: how its map is generated, which rooms and
## hordes it uses, its boss, and how hard rooms get as you push deeper in.

@export var display_name: String = "The Crypt"

@export_group("Layout")
## Total rooms, start/treasure/boss included.
@export_range(5, 20) var min_rooms: int = 8
@export_range(5, 20) var max_rooms: int = 12
## Map grid the generator works in. The start room sits in the middle.
@export var grid_size: Vector2i = Vector2i(9, 8)
## Each free neighbour of a room is added with this chance (Isaac-style).
@export_range(0.1, 1.0) var branch_chance: float = 0.5

@export_group("Rooms")
@export var start_room: RoomData
@export var treasure_room: RoomData
@export var boss_room: RoomData
## Combat rooms pick one of these at random.
@export var combat_rooms: Array[RoomData] = []

@export_group("Hordes")
## Combat rooms pick one of these at random.
@export var combat_waves: Array[WaveProfile] = []
## The trickle of minions during the boss fight.
@export var boss_wave: WaveProfile
@export var boss: BossData
## Every combat room already cleared multiplies new enemies' HP by this...
@export var hp_scale_per_room: float = 1.15
## ...and the spawn rate by this.
@export var rate_scale_per_room: float = 1.07

@export_group("Rewards")
## Chance that clearing a combat room raises a reward altar.
@export_range(0.0, 1.0) var reward_chance: float = 0.3
## Fraction of max HP restored when a combat room is cleared.
@export_range(0.0, 1.0) var clear_heal: float = 0.2
## Items the treasure room can offer.
@export var treasure_items: Array[ItemData] = []

@export_group("Feel")
## Seconds for the fade to black (and back) between rooms.
@export var transition_time: float = 0.22
