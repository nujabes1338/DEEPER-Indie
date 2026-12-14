extends Node
## Dev helper: plays a few scripted moments and saves PNGs.
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/screenshot.tscn -- <out_dir>

var main: Main


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	var out_dir := "user://"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(2)
	var player := main.player
	player.health.invulnerable = true
	var centre := player.global_position
	player.global_position = main.room.door_position(Room.Side.NORTH) + Vector2(-140, 170)
	player.camera.reset_smoothing()
	await _frames(175)
	await _shot(out_dir + "/1_doors_seal.png")
	player.global_position = centre
	player.camera.reset_smoothing()
	_ring(120, 260.0, 520.0)
	await _frames(150)
	_close_drafts()
	await _shot(out_dir + "/2_horde_plain_bolt.png")
	for path in ["split", "split", "homing", "chain", "venom"]:
		player.inventory.add_item(load("res://data/items/%s.tres" % path))
	Events.upgrade_chosen.emit(load("res://data/upgrades/twin.tres"))
	main.swarm.clear_all()
	_ring(90, 300.0, 560.0)
	for i in 50:
		await get_tree().process_frame
		_close_drafts()
	await _shot(out_dir + "/3_horde_mutated.png")
	player.experience.add_xp(player.experience.needed() - player.experience.xp)
	await _frames(3)
	await _shot(out_dir + "/4_level_up_draft.png")
	_close_drafts()
	main.spawner.stop()
	main.swarm.clear_all()
	main.room.end_wave()
	player.global_position = main.room.bounds().get_center() + Vector2(-60, 120)
	for i in 120:
		await get_tree().process_frame
		_close_drafts()
	await _shot(out_dir + "/5_room_cleared.png")
	get_tree().quit()


## Spawn n enemies in a ring around the player so they are on screen.
func _ring(n: int, r0: float, r1: float) -> void:
	var kinds: Array[EnemyData] = main.wave.enemies
	for i in n:
		var at := main.player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(r0, r1)
		var roll := randf()
		var kind := kinds[0] if roll < 0.7 else (kinds[1] if roll < 0.9 else kinds[2])
		main.swarm.spawn(kind, at)


func _close_drafts() -> void:
	while main.draft.is_open():
		main.draft.choose(0)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
