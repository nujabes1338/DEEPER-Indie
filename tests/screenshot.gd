extends Node
## Dev helper: plays a few scripted moments and saves PNGs.
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/screenshot.tscn -- <out_dir>

const SEED := 4242

var main: Main


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		_close_drafts()


func _run() -> void:
	var out_dir := "user://"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	main = _new_main(SEED)
	await _frames(40)
	var player := main.player
	player.health.invulnerable = true
	var f := main.floor_director
	await _shot(out_dir + "/1_start_room_map.png")

	# Into a combat room, mid-horde with a mutated build.
	for path in ["split", "split", "homing", "chain", "venom"]:
		player.inventory.add_item(load("res://data/items/%s.tres" % path))
	Events.upgrade_chosen.emit(load("res://data/upgrades/twin.tres"))
	var target := _neighbour_of_kind(FloorRoom.Kind.COMBAT)
	await _walk_through(_side_to(target))
	await _frames(170)
	_ring(110, 280.0, 560.0)
	await _frames(60)
	await _shot(out_dir + "/2_combat_room_horde.png")

	# Clear a few rooms so the map fills in, then stand next to the boss door.
	main.debug_tools.clear_room()
	await _frames(90)
	main.debug_tools.warp_next_to_boss()
	await _frames(30)
	var side := _side_to(f.layout.boss)
	player.global_position = main.room.door_position(side) + (main.room.bounds().get_center() - main.room.door_position(side)).normalized() * 260.0
	player.camera.reset_smoothing()
	await _frames(40)
	await _shot(out_dir + "/3_boss_door_and_map.png")

	await _walk_through(side)
	await _frames(150)
	player.global_position = main.room.bounds().get_center() + Vector2(-80, 260)
	player.camera.reset_smoothing()
	# Wait for a charge telegraph.
	for k in 600:
		await get_tree().process_frame
		_close_drafts()
		if main.boss.phase == BossController.Phase.TELEGRAPH and main.boss._phase_t > 0.45:
			break
	await _shot(out_dir + "/4_boss_charge_telegraph.png")
	var i := main.swarm.index_of_id(main.boss._id)
	main.swarm.damage(i, main.boss.health - main.boss.max_health * 0.4)
	for k in 400:
		await get_tree().process_frame
		_close_drafts()
		if main.hostile.count > 20:
			break
	await _frames(25)
	await _shot(out_dir + "/5_boss_enraged_volley.png")
	main.debug_tools.clear_room()
	for k in 240:
		await get_tree().process_frame
		_close_drafts()
		if main.end_screen.is_open():
			break
	await _frames(5)
	await _shot(out_dir + "/6_victory.png")
	get_tree().paused = false
	main.queue_free()
	await _frames(3)

	main = _new_main(SEED + 7)
	await _frames(30)
	main.player.health.take_damage(9999.0)
	for k in 150:
		await get_tree().process_frame
		if main.end_screen.is_open():
			break
	await _frames(3)
	await _shot(out_dir + "/7_death.png")
	get_tree().paused = false
	get_tree().quit()


func _new_main(p_seed: int) -> Main:
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.floor_seed = p_seed
	add_child(m)
	return m


func _neighbour_of_kind(kind: int) -> FloorRoom:
	var f := main.floor_director
	for s in 4:
		var n := f.layout.neighbour(f.current, s)
		if n != null and n.kind == kind:
			return n
	return null


func _side_to(target: FloorRoom) -> int:
	var f := main.floor_director
	for s in 4:
		if f.layout.neighbour(f.current, s) == target:
			return s
	return -1


func _walk_through(side: int) -> void:
	main.player.global_position = main.room.door_position(side)
	for k in 90:
		await get_tree().process_frame
		if not main.floor_director.transitioning and k > 3:
			break
	await _frames(2)


## Spawn n enemies in a ring around the player so they are on screen.
func _ring(n: int, r0: float, r1: float) -> void:
	var kinds: Array[EnemyData] = main.floor_director.data.combat_waves[0].enemies
	for i in n:
		var at := main.player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(r0, r1)
		var roll := randf()
		var kind := kinds[0] if roll < 0.7 else (kinds[1] if roll < 0.9 else kinds[2])
		main.swarm.spawn(kind, at)


func _close_drafts() -> void:
	if main and is_instance_valid(main):
		while main.draft.is_open():
			main.draft.choose(0)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
