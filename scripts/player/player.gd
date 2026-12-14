class_name Player
extends Node2D
## Thin player root. Behaviour lives in the component children; this
## script builds the StatBlock from data and wires the components.

@export var character: CharacterData

var stats := StatBlock.new()

@onready var health: HealthComponent = $Health
@onready var movement: MovementComponent = $Movement
@onready var attack: AttackPipeline = $AttackPipeline
@onready var inventory: InventoryComponent = $Inventory
@onready var experience: ExperienceComponent = $Experience
@onready var visual: PlayerVisual = $Visual
@onready var camera: Camera2D = $Camera


func _ready() -> void:
	health.died.connect(_on_died)
	Events.player_hit.connect(health.take_damage)
	Events.upgrade_chosen.connect(_on_upgrade_chosen)


func setup(c: CharacterData, swarm: EnemySwarm, projectiles: ProjectilePool) -> void:
	character = c
	var a := c.attack
	stats = StatBlock.new()
	stats.set_base(&"damage", a.damage)
	stats.set_base(&"fire_rate", a.fire_rate)
	stats.set_base(&"projectile_speed", a.projectile_speed)
	stats.set_base(&"projectile_count", a.projectile_count)
	stats.set_base(&"pierce", a.pierce)
	stats.set_base(&"target_range", a.target_range)
	stats.set_base(&"size", a.size)
	stats.set_base(&"move_speed", c.move_speed)
	stats.set_base(&"max_health", c.max_health)
	stats.set_base(&"pickup_radius", c.pickup_radius)
	stats.changed.connect(_on_stats_changed)
	health.setup(c.max_health)
	movement.move_speed = c.move_speed
	movement.radius = c.radius
	attack.setup(stats, a, swarm, projectiles)
	inventory.setup(stats, attack, a.color)
	experience.setup(c.xp_base, c.xp_step)
	visual.radius = c.radius
	visual.color = c.color
	swarm.player_radius = c.radius
	RunState.player_position = global_position


func _process(_delta: float) -> void:
	RunState.player_position = global_position


func pickup_radius() -> float:
	return stats.value(&"pickup_radius")


func _on_upgrade_chosen(u: UpgradeData) -> void:
	stats.apply(u.modifiers)
	Events.stats_changed.emit()


func _on_stats_changed() -> void:
	movement.move_speed = stats.value(&"move_speed")
	var mh := stats.value(&"max_health")
	if not is_equal_approx(mh, health.max_health):
		health.set_max(mh)


func _on_died() -> void:
	movement.enabled = false
	attack.enabled = false
