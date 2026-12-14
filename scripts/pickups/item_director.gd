class_name ItemDirector
extends Node
## Raises item altars: at the wave's item_times while the room is sealed,
## and one reward altar in the middle when the room is cleared.

var profile: WaveProfile
var spawner: SpawnDirector
var room: Room
var player: Player
var _next: int = 0


func setup(p: WaveProfile, s: SpawnDirector, r: Room, pl: Player) -> void:
	profile = p
	spawner = s
	room = r
	player = pl
	Events.room_sealed.connect(func(_d: int) -> void: _next = 0)
	Events.room_cleared.connect(func(_d: int) -> void: spawn_item(room.bounds().get_center()))


func _process(_delta: float) -> void:
	if profile == null or room.state != Room.State.SEALED:
		return
	if _next < profile.item_times.size() and spawner.wave_time >= profile.item_times[_next]:
		_next += 1
		spawn_item(_pick_spot())


func spawn_item(at: Vector2, item: ItemData = null) -> ItemPickup:
	if item == null:
		if profile.item_pool.is_empty():
			return null
		item = profile.item_pool.pick_random()
	var pickup := ItemPickup.new()
	pickup.position = at
	room.add_child(pickup)
	pickup.setup(item, player)
	return pickup


func clear_all() -> void:
	for c in room.get_children():
		if c is ItemPickup:
			c.queue_free()


## Somewhere open, not on top of the player and not hugging a wall.
func _pick_spot() -> Vector2:
	var r := room.bounds().grow(-160.0)
	for attempt in 12:
		var p := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
		var d := p.distance_to(player.global_position)
		if d > 220.0 and d < 700.0:
			return p
	return r.get_center()
