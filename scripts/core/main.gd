class_name Main
extends Node2D
## Composition root for a run: wires systems together with data.
## No gameplay logic lives here; the FloorDirector runs the floor.

@export var character: CharacterData = preload("res://data/characters/wanderer.tres")
## Fixed floor seed for testing; 0 = a new random floor every run.
@export var floor_seed: int = 0

@onready var room: Room = $Room
@onready var swarm: EnemySwarm = $EnemySwarm
@onready var gems: GemPool = $GemPool
@onready var projectiles: ProjectilePool = $ProjectilePool
@onready var hostile: HostileBoltPool = $HostileBolts
@onready var effects: EffectsLayer = $Effects
@onready var boss: BossController = $Boss
@onready var player: Player = $Player
@onready var spawner: SpawnDirector = $SpawnDirector
@onready var items: ItemDirector = $ItemDirector
@onready var floor_director: FloorDirector = $FloorDirector
@onready var hud: Hud = $Hud
@onready var draft: DraftPanel = $DraftPanel
@onready var end_screen: EndScreen = $EndScreen
@onready var fade: ScreenFade = $Fade
@onready var debug_tools: DebugTools = $DebugTools
@onready var vignette: Vignette = $Darkness/Vignette


func _ready() -> void:
	RunState.reset()
	get_tree().paused = false
	var fd := floor_director.data
	room.data = fd.start_room
	spawner.setup(fd.combat_waves[0], swarm, room)
	room.setup(spawner, swarm)
	player.setup(character, swarm, projectiles)
	hostile.player_radius = character.radius
	gems.setup(player)
	items.setup(spawner, room, player)
	boss.setup(swarm, hostile, room)
	floor_director.setup(room, spawner, swarm, projectiles, hostile, gems, items, boss, player, fade)
	hud.setup(player, room, swarm, floor_director)
	end_screen.setup(player, floor_director)
	debug_tools.setup(self)
	vignette.health = player.health
	Events.player_died.connect(_on_player_died)
	Events.floor_completed.connect(_on_floor_completed)
	Events.room_state_changed.connect(_on_room_state)
	var s := floor_seed if floor_seed != 0 else int(randi() % 1000000) + 1
	floor_director.start_floor(s)


func _process(delta: float) -> void:
	if RunState.player_alive and not RunState.won:
		RunState.elapsed += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not draft.is_open():
		restart()


## A fresh run on a new floor.
func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_room_state(state: int) -> void:
	# Let the player step into door gaps only while the doors are open.
	player.movement.door_gaps.clear()
	if state == Room.State.CLEARED:
		var half := room.data.door_width * 0.5 - player.movement.radius
		for s in 4:
			if not room.has_door(s):
				continue
			var c := room.door_position(s)
			player.movement.door_gaps.append(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0))


func _on_player_died() -> void:
	spawner.stop()
	swarm.contact_enabled = false


func _on_floor_completed() -> void:
	spawner.stop()
	swarm.contact_enabled = false
	hostile.harmful = false
	player.health.invulnerable = true
