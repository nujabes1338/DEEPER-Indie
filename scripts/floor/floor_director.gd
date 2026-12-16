class_name FloorDirector
extends Node
## Runs one floor: generates the map, moves the player between rooms
## through doors (with a short fade), sets up each room's fight from its
## kind, and decides rewards. The floor is won when its boss dies.
##
## There is only one Room node. Entering a cell reconfigures it: size,
## doors, horde. Cleared rooms stay cleared; walking back in is calm.

const ARRIVE_INSET := 90.0
## Seconds after the boss dies before the victory screen (shards fly in).
const VICTORY_DELAY := 2.5

@export var data: FloorData = preload("res://data/floors/crypt_floor.tres")

var layout := FloorLayout.new()
var current: FloorRoom
var transitioning: bool = false
## Set when this room was cleared during this visit (HUD banner).
var just_cleared: bool = false

var room: Room
var spawner: SpawnDirector
var swarm: EnemySwarm
var projectiles: ProjectilePool
var hostile: HostileBoltPool
var gems: GemPool
var items: ItemDirector
var boss: BossController
var player: Player
var fade: ScreenFade

var _rng := RandomNumberGenerator.new()


func setup(r: Room, sp: SpawnDirector, sw: EnemySwarm, pr: ProjectilePool, h: HostileBoltPool,
		g: GemPool, it: ItemDirector, b: BossController, p: Player, f: ScreenFade) -> void:
	room = r
	spawner = sp
	swarm = sw
	projectiles = pr
	hostile = h
	gems = g
	items = it
	boss = b
	player = p
	fade = f
	Events.door_entered.connect(_on_door_entered)
	Events.room_sealed.connect(_on_room_sealed)
	Events.room_cleared.connect(_on_room_cleared)
	Events.boss_defeated.connect(_on_boss_defeated)


## Generate a floor and drop the player in its start room.
func start_floor(p_seed: int) -> void:
	layout.generate(data, p_seed)
	_rng.seed = p_seed ^ 0x5eed
	for r in layout.rooms:
		if r.kind == FloorRoom.Kind.TREASURE and not data.treasure_items.is_empty():
			r.item = data.treasure_items[_rng.randi_range(0, data.treasure_items.size() - 1)]
	RunState.floor_seed = p_seed
	_enter(layout.start, -1)


func room_index(r: FloorRoom) -> int:
	return layout.rooms.find(r)


## Debug / tests: jump straight into a room (no fade).
func warp_to(r: FloorRoom, from_side: int = -1) -> void:
	_clear_room_contents()
	_enter(r, from_side)


func _on_door_entered(side: int) -> void:
	if transitioning or current == null:
		return
	var next := layout.neighbour(current, side)
	if next == null:
		return
	transitioning = true
	player.movement.enabled = false
	await fade.fade_to(1.0, data.transition_time)
	_clear_room_contents()
	_enter(next, (side + 2) % 4)
	await fade.fade_to(0.0, data.transition_time)
	if RunState.player_alive:
		player.movement.enabled = true
	transitioning = false


## Leaving a room: bank shards still on the floor, drop bolts and altars.
func _clear_room_contents() -> void:
	gems.collect_all()
	swarm.clear_all()
	projectiles.clear_all()
	hostile.clear_all()
	items.clear_all()
	boss.stop()


## Arrive in r through side from_side (-1 = spawn in the middle).
func _enter(r: FloorRoom, from_side: int) -> void:
	var first := not r.visited
	r.visited = true
	current = r
	just_cleared = false
	var kinds := PackedInt32Array()
	for s in 4:
		var n := layout.neighbour(r, s)
		kinds.append(n.kind if n != null else -1)
	room.configure(r.data, layout.door_mask(r), kinds, room_index(r))
	var b := room.bounds()
	player.movement.bounds = b
	projectiles.bounds = b.grow(80.0)
	hostile.bounds = b.grow(40.0)
	_set_camera_limits()
	if from_side < 0:
		player.global_position = b.get_center() + Vector2(0, 120)
	else:
		var door := room.door_position(from_side)
		player.global_position = door + (b.get_center() - door).normalized() * ARRIVE_INSET
	RunState.player_position = player.global_position
	player.movement.velocity = Vector2.ZERO
	player.camera.reset_smoothing()

	if r.cleared:
		room.enter_calm()
		if r.kind == FloorRoom.Kind.TREASURE and not r.looted and r.item != null:
			var altar := items.spawn_item(b.get_center(), r.item)
			altar.tree_exiting.connect(_on_treasure_altar_gone.bind(altar, r))
	else:
		var tier := layout.cleared_combat_count()
		var hp := pow(data.hp_scale_per_room, tier)
		var rate := pow(data.rate_scale_per_room, tier)
		spawner.profile = r.wave
		if r.kind == FloorRoom.Kind.BOSS:
			room.begin_boss(hp, rate)
		else:
			room.begin_combat(hp, rate)
	Events.room_entered.emit(room_index(r), r.kind, first)


func _on_treasure_altar_gone(altar: ItemPickup, r: FloorRoom) -> void:
	if altar.taken:
		r.looted = true


func _set_camera_limits() -> void:
	var cam := player.camera
	var r := room.bounds().grow(room.data.wall_thickness + 80.0)
	cam.limit_left = int(r.position.x)
	cam.limit_top = int(r.position.y)
	cam.limit_right = int(r.end.x)
	cam.limit_bottom = int(r.end.y)


func _on_room_sealed(_id: int) -> void:
	if current != null and current.kind == FloorRoom.Kind.BOSS:
		boss.start(data.boss, room.bounds().get_center() + Vector2(0, -room.bounds().size.y * 0.15))


func _on_boss_defeated(_at: Vector2) -> void:
	room.boss_defeated()


func _on_room_cleared(_id: int) -> void:
	if current == null:
		return
	current.cleared = true
	just_cleared = true
	player.health.heal(player.health.max_health * data.clear_heal)
	match current.kind:
		FloorRoom.Kind.COMBAT:
			if _rng.randf() < data.reward_chance:
				items.spawn_item(room.bounds().get_center())
		FloorRoom.Kind.BOSS:
			get_tree().create_timer(VICTORY_DELAY).timeout.connect(_win)


func _win() -> void:
	if RunState.player_alive and not RunState.won:
		Events.floor_completed.emit()
