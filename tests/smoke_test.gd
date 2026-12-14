extends Node
## Headless smoke test for M1. Run with:
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## Exit code 0 = all checks passed.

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


func _run() -> void:
	print("== DEEPER M1 smoke test ==")
	# 0. Stat math.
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

	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(2)
	var player := main.player
	var swarm := main.swarm
	var room := main.room
	var pipe := player.attack
	var pool := main.projectiles
	player.health.invulnerable = true
	var ghoul: EnemyData = load("res://data/enemies/ghoul.tres")
	var brute: EnemyData = load("res://data/enemies/brute.tres")
	var split: ItemData = load("res://data/items/split.tres")
	var homing: ItemData = load("res://data/items/homing.tres")
	var chain: ItemData = load("res://data/items/chain.tres")
	var venom: ItemData = load("res://data/items/venom.tres")

	# 1. Room flow: doors open, then seal.
	_check(room.state == Room.State.IDLE and not room.is_locked(), "room starts with doors open")
	await _frames(170)
	_check(room.state == Room.State.SEALED and room.is_locked(), "doors seal after the delay")
	_check(main.spawner.active, "horde spawner runs while sealed")
	await _frames(120)
	_check(swarm.count > 0, "enemies spawned during the wave (%d)" % swarm.count)
	_check(player.global_position.distance_to(room.bounds().get_center()) < 400.0, "player is inside the room")

	# Isolate: stop the wave clock for the attack tests.
	main.spawner.stop()
	swarm.clear_all()
	pool.clear_all()
	await _frames(1)

	# 2. Auto-attack kills; kills drop XP shards; walking over them levels up.
	var kills0 := RunState.kills
	for i in 6:
		swarm.spawn(ghoul, player.global_position + Vector2(260, -100 + i * 40))
	await _frames(360)
	_check(RunState.kills - kills0 >= 6, "auto-aimed bolts killed the 6 ghouls (kills=%d)" % (RunState.kills - kills0))
	_check(main.gems.count + player.experience.xp > 0 or player.experience.level > 1, "kills dropped soul shards")
	player.global_position = room.bounds().get_center()
	main.gems.spawn(player.global_position + Vector2(30, 0), 50)
	await _frames(40)
	_check(main.draft.is_open() and get_tree().paused, "level-up opens the draft and pauses (level %d)" % player.experience.level)
	var chosen := main.draft.offered[0]
	var before_mods := chosen.modifiers[0]
	var before := player.stats.value(before_mods.stat)
	main.draft.choose(0)
	_check(not is_equal_approx(player.stats.value(before_mods.stat), before), "draft pick '%s' changed %s (%.2f -> %.2f)" % [chosen.display_name, before_mods.stat, before, player.stats.value(before_mods.stat)])
	while main.draft.is_open():
		main.draft.choose(0)
	_check(not get_tree().paused, "game unpauses after picking")

	# 3. Items via altar pickup.
	var altar := main.items.spawn_item(player.global_position + Vector2(0, 40), split)
	await _frames(70)
	_check(player.inventory.stacks_of(&"split") == 1, "walking onto an altar takes the item")
	_check(not is_instance_valid(altar), "altar disappears after pickup")

	# 4. Split: one hit -> shards.
	swarm.clear_all()
	pool.clear_all()
	await _frames(1)
	var origin := player.global_position
	swarm.spawn(brute, origin + Vector2(200, 0))
	await _frames(1)
	pool.spawn(origin, Vector2(600, 0), 2.0, 7.0, 1.0, 0, 0, 0.0, Color.WHITE)
	var max_bolts := 0
	for f in 30:
		await get_tree().process_frame
		max_bolts = maxi(max_bolts, pool.count)
	pipe.enabled = false
	_check(max_bolts >= 3, "Bone Fork x1: a hit splits into 2 shards (peak bolts %d)" % max_bolts)
	player.inventory.add_item(split)
	_check(player.stats.count(&"split_count") == 4, "Bone Fork x2 stacks to 4 shards")

	# 5. Homing curves bolts.
	pool.clear_all()
	swarm.clear_all()
	await _frames(1)
	player.inventory.add_item(homing)
	swarm.spawn(brute, origin + Vector2(150, -150))
	await _frames(1)
	pool.spawn(origin, Vector2(500, 0), 2.0, 7.0, 0.1, 0, 0, player.stats.value(&"homing"), Color.WHITE)
	await _frames(10)
	_check(pool.count > 0 and pool.velocity_of(0).y < -50.0, "Eye of the Hunt: bolt turned toward the enemy (vy=%.0f)" % (pool.velocity_of(0).y if pool.count > 0 else 0.0))

	# 6. Chain: one hit arcs to 2 more enemies.
	pool.clear_all()
	swarm.clear_all()
	await _frames(1)
	player.inventory.add_item(chain)
	var hits_before := RunState.kills
	for i in 4:
		swarm.spawn(ghoul, origin + Vector2(200 + i * 90, 0))
	await _frames(1)
	var arcs_box := [0]  # lambdas capture locals by value, so count in an array
	var counter := func(_a: Vector2, _b: Vector2) -> void: arcs_box[0] += 1
	Events.chain_arc.connect(counter)
	pool.spawn(origin, Vector2(600, 0), 0.5, 7.0, 1.0, 0, 0, 0.0, Color.WHITE)
	await _frames(25)
	Events.chain_arc.disconnect(counter)
	var arcs: int = arcs_box[0]
	_check(arcs >= 2, "Grave Lightning x1: the hit arced %d times (expected 2)" % arcs)

	# 7. Poison.
	pool.clear_all()
	swarm.clear_all()
	await _frames(1)
	player.inventory.add_item(venom)
	swarm.spawn(brute, origin + Vector2(300, 0))
	await _frames(1)
	pool.spawn(origin, Vector2(600, 0), 1.0, 7.0, 1.0, 0, 0, 0.0, Color.WHITE)
	await _frames(40)
	_check(swarm.count > 0 and swarm.is_poisoned(0), "Black Ichor: enemy is poisoned")
	var hp0 := swarm.health_of(0) if swarm.count > 0 else 0.0
	await _frames(30)
	var hp1 := swarm.health_of(0) if swarm.count > 0 else 0.0
	_check(swarm.count == 0 or hp1 < hp0 - 2.0, "poison ticks damage (%.1f -> %.1f)" % [hp0, hp1])
	_check(pipe.bolt_color != player.character.attack.color, "bolt colour changed with items")
	_check(player.stats.value(&"size") > player.character.attack.size, "bolts grew with items (%.1f)" % player.stats.value(&"size"))

	# 8. Wave end -> mop-up -> cleared -> reward + doors open.
	pipe.enabled = true
	swarm.clear_all()
	pool.clear_all()
	for i in 5:
		swarm.spawn(ghoul, player.global_position + Vector2(220, -60 + i * 30))
	main.spawner.active = true
	room.end_wave()
	await _frames(2)
	_check(room.state == Room.State.MOP_UP and room.is_locked(), "timer end -> mop-up, doors still locked")
	_check(not main.spawner.active, "no more spawns in mop-up")
	for f in 300:
		await get_tree().process_frame
		if room.state == Room.State.CLEARED:
			break
	_check(room.state == Room.State.CLEARED and not room.is_locked(), "killing the last enemy clears the room and opens doors")
	await _frames(2)
	var rewards := 0
	for c in room.get_children():
		if c is ItemPickup:
			rewards += 1
	_check(rewards == 1, "a reward altar rose (%d)" % rewards)

	# 9. Walk through a door -> sealed again, one depth deeper.
	player.global_position = room.door_position(Room.Side.NORTH) + Vector2(0, 20)
	await _frames(3)
	_check(main.depth == 2 and room.state == Room.State.IDLE, "door leads to depth 2 (depth=%d)" % main.depth)
	_check(player.global_position.y > room.bounds().size.y * 0.8, "player arrives through the south door")
	_check(player.inventory.stacks_of(&"split") == 2, "build carries over")

	# 10. Death.
	player.health.invulnerable = false
	player.health.take_damage(9999.0)
	await _frames(2)
	_check(not RunState.player_alive and not main.spawner.active, "dying stops the run")
	player.health.invulnerable = true
	player.health.is_dead = false
	player.attack.enabled = true
	RunState.player_alive = true

	# 11. Performance: 500 enemies with every item stacked.
	main.spawner.stop()
	swarm.contact_enabled = false
	for it in [split, homing, chain, venom]:
		player.inventory.add_item(it)
	var twin: UpgradeData = load("res://data/upgrades/twin.tres")
	Events.upgrade_chosen.emit(twin)
	swarm.clear_all()
	pool.clear_all()
	await _frames(1)
	main.spawner.burst(500)
	var worst := 0.0
	var total := 0.0
	var frames := 0
	var peak_bolts := 0
	var last_us := Time.get_ticks_usec()
	for i in 300:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var ms := float(now_us - last_us) / 1000.0
		last_us = now_us
		if main.draft.is_open():
			while main.draft.is_open():
				main.draft.choose(0)
		if swarm.count < 500:
			main.spawner.burst(500 - swarm.count)
		peak_bolts = maxi(peak_bolts, pool.count)
		if i > 30:
			total += ms
			frames += 1
			worst = maxf(worst, ms)
	var avg := total / maxf(frames, 1)
	print("  PERF  500 enemies, all items: avg frame %.2f ms, worst %.2f ms, swarm %.2f ms, peak bolts %d" % [avg, worst, swarm.update_ms, peak_bolts])
	_check(avg < 10.0, "500 enemies + all mutations: average headless frame under 10 ms")

	print("== %s (%d failures) ==" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(1 if _fails > 0 else 0)
