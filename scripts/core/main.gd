class_name Main
extends Node2D
## Composition root for a run: wires systems together with data.
## No gameplay logic lives here beyond moving between rooms.

@export var character: CharacterData = preload("res://data/characters/wanderer.tres")
@export var wave: WaveProfile = preload("res://data/waves/crypt_wave.tres")

@onready var room: Room = $Room
@onready var swarm: EnemySwarm = $EnemySwarm
@onready var gems: GemPool = $GemPool
@onready var projectiles: ProjectilePool = $ProjectilePool
@onready var effects: EffectsLayer = $Effects
@onready var player: Player = $Player
@onready var spawner: SpawnDirector = $SpawnDirector
@onready var items: ItemDirector = $ItemDirector
@onready var hud: Hud = $Hud
@onready var draft: DraftPanel = $DraftPanel
@onready var debug_tools: DebugTools = $DebugTools
@onready var vignette: Vignette = $Darkness/Vignette

var depth: int = 1


func _ready() -> void:
	RunState.reset()
	get_tree().paused = false
	spawner.setup(wave, swarm, room)
	room.setup(spawner, swarm)
	player.position = room.bounds().get_center() + Vector2(0, 160)
	player.setup(character, swarm, projectiles)
	player.movement.bounds = room.bounds()
	_set_camera_limits()
	projectiles.bounds = room.bounds().grow(80.0)
	gems.setup(player)
	items.setup(wave, spawner, room, player)
	hud.setup(player, room, swarm)
	debug_tools.setup(self)
	vignette.health = player.health
	Events.player_died.connect(_on_player_died)
	Events.door_entered.connect(_on_door_entered)
	Events.room_state_changed.connect(_on_room_state)
	room.begin(depth)


func _process(delta: float) -> void:
	if RunState.player_alive:
		RunState.elapsed += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not draft.is_open():
		get_tree().paused = false
		get_tree().reload_current_scene()


## M1 stand-in for floors: walking through an open door re-seals the same
## room one depth deeper, keeping your build. M2 replaces this with a map.
func _on_door_entered(side: int) -> void:
	depth += 1
	swarm.clear_all()
	projectiles.clear_all()
	gems.clear_all()
	items.clear_all()
	# Arrive through the opposite door.
	var opposite := (side + 2) % 4
	var door := room.door_position(opposite)
	player.global_position = door + (room.bounds().get_center() - door).normalized() * 90.0
	player.camera.reset_smoothing()
	room.begin(depth)


func _on_room_state(state: int) -> void:
	# Let the player step into door gaps only while the doors are open.
	player.movement.door_gaps.clear()
	if state == Room.State.CLEARED:
		var half := room.data.door_width * 0.5 - player.movement.radius
		for s in 4:
			var c := room.door_position(s)
			player.movement.door_gaps.append(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0))


func _set_camera_limits() -> void:
	var cam := player.camera
	var r := room.bounds().grow(room.data.wall_thickness + 80.0)
	cam.limit_left = int(r.position.x)
	cam.limit_top = int(r.position.y)
	cam.limit_right = int(r.end.x)
	cam.limit_bottom = int(r.end.y)


func _on_player_died() -> void:
	spawner.stop()
	swarm.contact_enabled = false
