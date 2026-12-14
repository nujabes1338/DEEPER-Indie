class_name AttackPipeline
extends Node
## The one auto-attack. Every item plugs in here by changing a stat; the
## pipeline reads stats at two points:
##
##   1. FIRE:  aim at nearest enemy -> volley (projectile_count, spread)
##             -> each bolt carries damage, pierce, size, homing, colour
##   2. HIT:   damage -> poison (poison_dps) -> chain lightning (chain_count)
##             -> split into shards (split_count)
##
## Shards (gen 1) only deal damage and poison; they don't chain or split
## again, which keeps stacking strong but bounded.
## A new mutation = a new stat key + one stage here + a .tres item.

signal fired(direction: Vector2)

var stats: StatBlock
var attack: AttackData
var swarm: EnemySwarm
var projectiles: ProjectilePool
## Bolt colour, mixed from held items (set by the player's Inventory).
var bolt_color: Color = Color(0.92, 0.86, 0.72)
var enabled: bool = true
var last_aim: Vector2 = Vector2.RIGHT

var _cooldown: float = 0.0
var _chain_seen := PackedInt32Array()


func setup(s: StatBlock, a: AttackData, sw: EnemySwarm, p: ProjectilePool) -> void:
	stats = s
	attack = a
	swarm = sw
	projectiles = p
	bolt_color = a.color
	projectiles.setup(sw, self)
	projectiles.homing_radius = a.homing_radius
	_cooldown = 0.0


func _process(delta: float) -> void:
	if not enabled or stats == null or swarm == null:
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var body := owner as Node2D
	var origin := body.global_position
	var target := swarm.nearest_enemy(origin, stats.value(&"target_range"))
	if target < 0:
		_cooldown = 0.0
		return
	_cooldown += 1.0 / maxf(stats.value(&"fire_rate"), 0.05)
	if _cooldown < 0.0:
		_cooldown = 0.0
	fire_volley(origin, swarm.position_of(target))


## Stage 1: build and launch a volley.
func fire_volley(origin: Vector2, target: Vector2) -> void:
	var aim := (target - origin).normalized()
	if aim == Vector2.ZERO:
		aim = last_aim
	last_aim = aim
	var n := maxi(stats.count(&"projectile_count"), 1)
	var spread := deg_to_rad(attack.spread_deg)
	var total := minf(spread * (n - 1), deg_to_rad(60.0))
	var step := total / (n - 1) if n > 1 else 0.0
	var speed := stats.value(&"projectile_speed")
	var life := stats.value(&"target_range") / maxf(speed, 1.0) * 1.25
	var size := stats.value(&"size")
	var dmg := stats.value(&"damage")
	var pierce := stats.count(&"pierce")
	var homing := stats.value(&"homing")
	if homing > 0.0:
		life *= 1.5  # homing bolts curve, give them time to arrive
	for k in n:
		var dir := aim.rotated(-total * 0.5 + step * k)
		projectiles.spawn(origin + dir * 16.0, dir * speed, life, size, dmg, pierce, 0, homing, bolt_color)
	fired.emit(aim)


## Stage 2: what a bolt does when it touches enemy e. Called by the pool.
func resolve_hit(pool: ProjectilePool, i: int, e: int) -> void:
	var dmg := pool.damage_of(i)
	var gen := pool.gen_of(i)
	var at := swarm.position_of(e)
	var eid := swarm.id_of(e)
	swarm.damage(e, dmg)
	# Poison.
	var poison := stats.value(&"poison_dps")
	if poison > 0.0:
		swarm.apply_poison(e, poison, attack.poison_duration)
	if gen > 0:
		return
	# Chain lightning.
	var chains := stats.count(&"chain_count")
	if chains > 0:
		_chain(at, eid, dmg * attack.chain_damage_ratio, chains, poison)
	# Split into shards.
	var shards := stats.count(&"split_count")
	if shards > 0:
		var base_dir := pool.velocity_of(i).normalized()
		var speed := stats.value(&"projectile_speed") * attack.split_speed_ratio
		var offset := randf() * TAU
		var shard_col := bolt_color.lightened(0.25)
		for k in shards:
			var dir := base_dir.rotated(offset + TAU * k / shards)
			pool.spawn(at + dir * 6.0, dir * speed, attack.split_lifetime,
				stats.value(&"size") * 0.6, dmg * attack.split_damage_ratio, 0, 1,
				stats.value(&"homing"), shard_col, eid)
		Events.projectile_split.emit(at)


func _chain(from: Vector2, first_id: int, dmg: float, jumps: int, poison: float) -> void:
	_chain_seen.clear()
	_chain_seen.append(first_id)
	var at := from
	for j in jumps:
		var next := swarm.nearest_in_radius(at, attack.chain_range, _chain_seen)
		if next < 0:
			return
		var to := swarm.position_of(next)
		_chain_seen.append(swarm.id_of(next))
		Events.chain_arc.emit(at, to)
		swarm.damage(next, dmg)
		if poison > 0.0:
			swarm.apply_poison(next, poison, attack.poison_duration)
		at = to
