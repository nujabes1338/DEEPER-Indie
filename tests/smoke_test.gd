extends Node
## Headless smoke test (M1 + M2). Run with:
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## Exit code 0 = all checks passed.

const SEED := 4242

var _fails: int = 0
var main: Main


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS  ", msg)
	else:
		_fails += 1
		printerr("  FAIL  ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _new_main(p_seed: int) -> Main:
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	m.floor_seed = p_seed
	add_child(m)
	return m


## Stand in a door of the current room and wait out the fade.
func _walk_through(side: int) -> void:
	main.player.global_position = main.room.door_position(side)
	for f in 90:
		await get_tree().process_frame
		if not main.floor_director.transitioning and f > 3:
			break
	await _frames(2)


func _side_to(target: FloorRoom) -> int:
	var f := main.floor_director
	for s in 4:
		if f.layout.neighbour(f.current, s) == target:
			return s
	return -1


func _close_drafts() -> void:
	while main.draft.is_open():
		main.draft.choose(0)


func _run() -> void:
	print("== DEEPER smoke test ==")
	_test_stats()
	_test_layouts()

	main = _new_main(SEED)
	await _frames(2)
	await _test_start_room()
	await _test_combat_room()
	await _test_backtrack()
	await _test_boss()
	main.queue_free()
	await _frames(3)

	main = _new_main(SEED + 1)
	await _frames(2)
	await _test_death()
	main.queue_free()
	await _frames(3)

	main = _new_main(SEED + 2)
	await _frames(2)
	await _test_perf()

	print("== %s (%d failures) ==" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	get_tree().paused = false
	get_tree().quit(1 if _fails > 0 else 0)


func _test_stats() -> void:
	var sb := StatBlock.new()
	sb.set_base(&"damage", 10.0)
	var m1 := StatModifier.new()
	m1.stat = &"damage"
	m1.add = 2.0
	var m2 := StatModifier.new()
	m2.stat = &"damage"
	m2.mult = 0.5
	sb.apply([m1, m2] as Array[StatModifier])
	_check(is_equal_approx(sb.value(&"damage"), 18.0), "stats: (10 + 2) * 1.5 = 18 (got %.1f)" % sb.value(&"damage"))


## 300 floors: size, one of each special room, boss at the furthest dead
## end, everything reachable, same seed = same floor.
func _test_layouts() -> void:
	var data: FloorData = load("res://data/floors/crypt_floor.tres")
	var bad_size := 0
	var bad_kinds := 0
	var bad_boss := 0
	var unreachable := 0
	var sizes := {}
	for k in 300:
		var l := FloorLayout.new()
		l.generate(data, 1000 + k)
		var n := l.rooms.size()
		sizes[n] = true
		if n < data.min_rooms or n > data.max_rooms:
			bad_size += 1
		var counts := [0, 0, 0, 0]
		for r in l.rooms:
			counts[r.kind] += 1
			if r.distance < 0:
				unreachable += 1
		if counts[FloorRoom.Kind.START] != 1 or counts[FloorRoom.Kind.BOSS] != 1 or counts[FloorRoom.Kind.TREASURE] != 1:
			bad_kinds += 1
		var far := 0
		for r in l.dead_ends():
			far = maxi(far, r.distance)
		if not l.dead_ends().has(l.boss) or l.boss.distance != far or l.boss.distance < 3:
			bad_boss += 1
	_check(bad_size == 0, "300 floors all have %d-%d rooms (sizes seen: %s)" % [data.min_rooms, data.max_rooms, str(sizes.keys())])
	_check(bad_kinds == 0, "every floor has exactly one start, treasure and boss room (%d bad)" % bad_kinds)
	_check(bad_boss == 0, "boss is always the furthest dead end, 3+ rooms away (%d bad)" % bad_boss)
	_check(unreachable == 0, "every room is reachable from the start")
	var a := FloorLayout.new()
	a.generate(data, 77)
	var b := FloorLayout.new()
	b.generate(data, 77)
	var same := a.rooms.size() == b.rooms.size()
	for i in mini(a.rooms.size(), b.rooms.size()):
		same = same and a.rooms[i].cell == b.rooms[i].cell and a.rooms[i].kind == b.rooms[i].kind
	_check(same, "same seed gives the same floor")


func _test_start_room() -> void:
	var f := main.floor_director
	var room := main.room
	_check(f.current == f.layout.start, "run begins in the start room")
	_check(room.state == Room.State.CLEARED and not room.is_locked(), "start room is calm: doors open")
	await _frames(200)
	_check(room.state == Room.State.CLEARED and not main.spawner.active, "start room never seals")
	var doors_ok := true
	for s in 4:
		var has := f.layout.neighbour(f.current, s) != null
		doors_ok = doors_ok and room.has_door(s) == has
	_check(doors_ok, "doors only where a neighbouring room exists")
	var known := 0
	for r in f.layout.rooms:
		if f.layout.is_known(r):
			known += 1
	_check(known == 1 + _neighbour_count(f.layout.start), "minimap knows the start room and its neighbours (%d)" % known)
	main.player.health.invulnerable = true


func _neighbour_count(r: FloorRoom) -> int:
	var n := 0
	for s in 4:
		if main.floor_director.layout.neighbour(r, s) != null:
			n += 1
	return n


func _test_combat_room() -> void:
	var f := main.floor_director
	var room := main.room
	var player := main.player
	# Pick a neighbouring combat room.
	var target: FloorRoom = null
	for s in 4:
		var n := f.layout.neighbour(f.current, s)
		if n != null and n.kind == FloorRoom.Kind.COMBAT:
			target = n
			break
	_check(target != null, "start room borders a combat room")
	if target == null:
		return
	var side := _side_to(target)
	await _walk_through(side)
	_check(f.current == target and target.visited, "walking into a door moves to the next room")
	var arrive := room.door_position((side + 2) % 4)
	_check(player.global_position.distance_to(arrive) < 140.0, "player arrives at the opposite door")
	_check(room.state == Room.State.IDLE, "combat room: doors grinding shut")
	_check(main.fade.opacity() < 0.05, "fade back in after the transition")
	await _frames(170)
	_check(room.state == Room.State.SEALED and main.spawner.active, "combat room seals and the horde starts")
	_check(is_equal_approx(main.spawner.profile.duration, 40.0), "combat horde lasts 40 s")
	await _frames(120)
	_check(main.swarm.count > 0, "enemies spawned during the wave (%d)" % main.swarm.count)

	# Attack, XP and drafts (M1 behaviour still works inside the floor).
	main.spawner.stop()
	main.swarm.clear_all()
	main.projectiles.clear_all()
	await _frames(1)
	var ghoul: EnemyData = load("res://data/enemies/ghoul.tres")
	var kills0 := RunState.kills
	for i in 6:
		main.swarm.spawn(ghoul, player.global_position + Vector2(260, -100 + i * 40))
	await _frames(360)
	_check(RunState.kills - kills0 >= 6, "auto-aimed bolts killed 6 ghouls (kills=%d)" % (RunState.kills - kills0))
	main.gems.spawn(player.global_position + Vector2(30, 0), 50)
	await _frames(40)
	_check(main.draft.is_open() and get_tree().paused, "level-up opens the draft and pauses")
	_close_drafts()
	_check(not get_tree().paused, "game unpauses after picking")
	var split: ItemData = load("res://data/items/split.tres")
	var altar := main.items.spawn_item(player.global_position + Vector2(0, 40), split)
	await _frames(70)
	_check(player.inventory.stacks_of(&"split") == 1 and not is_instance_valid(altar), "walking onto an altar takes the item")

	# Mop-up and clear.
	player.health.invulnerable = false
	player.health.take_damage(50.0)
	var hp_before := player.health.current
	player.health.invulnerable = true
	for i in 4:
		main.swarm.spawn(ghoul, player.global_position + Vector2(220, -40 + i * 30))
	main.spawner.active = true
	room.end_wave()
	await _frames(2)
	_check(room.state == Room.State.MOP_UP and room.is_locked(), "timer end -> mop-up, doors still locked")
	for k in 300:
		await get_tree().process_frame
		_close_drafts()
		if room.state == Room.State.CLEARED:
			break
	_check(room.state == Room.State.CLEARED and target.cleared, "last kill clears the room and opens the doors")
	_check(player.health.current > hp_before, "clearing a room heals (%.0f -> %.0f)" % [hp_before, player.health.current])
	_check(f.layout.cleared_combat_count() == 1, "floor counts 1 cleared combat room")


func _test_backtrack() -> void:
	var f := main.floor_director
	var here := f.current
	await _walk_through(_side_to(f.layout.start))
	_check(f.current == f.layout.start and main.room.state == Room.State.CLEARED, "walked back to the start room")
	await _walk_through(_side_to(here))
	await _frames(200)
	_check(f.current == here and main.room.state == Room.State.CLEARED and not main.spawner.active,
		"a cleared room stays cleared when you come back")
	# Next unvisited combat room is tougher.
	var next: FloorRoom = null
	for r in f.layout.rooms:
		if r.kind == FloorRoom.Kind.COMBAT and not r.cleared:
			next = r
			break
	if next != null:
		f.warp_to(next)
		await _frames(170)
		_check(is_equal_approx(main.spawner.hp_scale, 1.15), "rooms get tougher as you clear more (hp x%.2f)" % main.spawner.hp_scale)
		main.debug_tools.clear_room()
		for k in 60:
			await get_tree().process_frame
			_close_drafts()
			if main.room.state == Room.State.CLEARED:
				break


func _test_boss() -> void:
	var f := main.floor_director
	var player := main.player
	main.debug_tools.warp_next_to_boss()
	await _frames(2)
	_close_drafts()
	var side := _side_to(f.layout.boss)
	_check(side >= 0 and main.room.door_kinds[side] == FloorRoom.Kind.BOSS, "boss door is marked")
	await _walk_through(side)
	_check(f.current == f.layout.boss and main.room.mode == Room.Mode.BOSS, "entered the boss room")
	await _frames(150)
	_check(main.room.state == Room.State.SEALED and main.boss.is_active(), "boss room seals and the Warden rises")
	_check(main.hud._boss_box.visible, "boss health bar shows")
	# Stand away from it and let the fight run.
	player.global_position = main.room.bounds().get_center() + Vector2(0, 400)
	var saw_ring := false
	var saw_telegraph := false
	var saw_charge := false
	var hp0 := main.boss.health
	for k in 600:
		await get_tree().process_frame
		_close_drafts()
		saw_ring = saw_ring or main.hostile.count > 0
		saw_telegraph = saw_telegraph or main.boss.phase == BossController.Phase.TELEGRAPH
		saw_charge = saw_charge or main.boss.phase == BossController.Phase.CHARGE
	_check(saw_ring, "boss fires rings of bone shards")
	_check(saw_telegraph and saw_charge, "boss telegraphs, then charges")
	_check(main.boss.health < hp0, "player bolts hurt the boss (%.0f -> %.0f)" % [hp0, main.boss.health])
	# Hostile bolts hurt.
	player.health.invulnerable = false
	var hp_p := player.health.current
	main.hostile.spawn(player.global_position + Vector2(40, 0), Vector2(-300, 0), 9.0, 9.0, Color.RED)
	await _frames(15)
	_check(player.health.current < hp_p, "a bone shard hits the player")
	player.health.invulnerable = true
	# Enrage at half health.
	var i := main.swarm.index_of_id(main.boss._id)
	main.swarm.damage(i, main.boss.health - main.boss.max_health * 0.45)
	await _frames(2)
	_check(main.boss.enraged, "boss enrages below half health")
	# Kill it.
	var won_box := [false]
	var on_win := func() -> void: won_box[0] = true
	Events.floor_completed.connect(on_win)
	main.debug_tools.clear_room()
	await _frames(3)
	_check(not main.boss.is_active() and main.room.state == Room.State.CLEARED, "boss dies, its minions crumble, doors open")
	_check(main.swarm.alive_count() == 0, "no enemies left")
	for k in 220:
		await get_tree().process_frame
		_close_drafts()
		if won_box[0]:
			break
	Events.floor_completed.disconnect(on_win)
	await _frames(2)
	_check(won_box[0] and RunState.won, "killing the boss completes the floor")
	_check(main.end_screen.is_open() and main.end_screen.won and get_tree().paused, "victory screen shows and pauses")
	get_tree().paused = false


func _test_death() -> void:
	var player := main.player
	player.health.take_damage(9999.0)
	await _frames(2)
	_check(not RunState.player_alive and not main.spawner.active, "dying stops the run")
	for k in 120:
		await get_tree().process_frame
		if main.end_screen.is_open():
			break
	_check(main.end_screen.is_open() and not main.end_screen.won and get_tree().paused, "death screen shows and pauses")
	get_tree().paused = false


func _test_perf() -> void:
	var player := main.player
	player.health.invulnerable = true
	main.swarm.contact_enabled = false
	for path in ["split", "homing", "chain", "venom"]:
		player.inventory.add_item(load("res://data/items/%s.tres" % path))
	Events.upgrade_chosen.emit(load("res://data/upgrades/twin.tres"))
	main.spawner.profile = main.floor_director.data.combat_waves[0]
	main.floor_director.warp_to(main.floor_director.layout.rooms[1])
	await _frames(1)
	main.room.enter_calm()
	main.spawner.burst(500)
	var worst := 0.0
	var total := 0.0
	var frames := 0
	var last_us := Time.get_ticks_usec()
	for i in 300:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var ms := float(now_us - last_us) / 1000.0
		last_us = now_us
		_close_drafts()
		if main.swarm.count < 500:
			main.spawner.burst(500 - main.swarm.count)
		if i > 30:
			total += ms
			frames += 1
			worst = maxf(worst, ms)
	var avg := total / maxf(frames, 1)
	print("  PERF  500 enemies, all items: avg frame %.2f ms, worst %.2f ms, swarm %.2f ms" % [avg, worst, main.swarm.update_ms])
	_check(avg < 10.0, "500 enemies + all mutations: average headless frame under 10 ms")
