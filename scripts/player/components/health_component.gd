class_name HealthComponent
extends Node
## Hit points. Emits locally and on the bus.

signal health_changed(current: float, maximum: float)
signal died

@export var max_health: float = 100.0
## Debug: ignore all damage (F6).
var invulnerable: bool = false

var current: float = 100.0
var is_dead: bool = false
## Seconds since the last damage (drives the hurt flash).
var since_hit: float = 99.0


func _process(delta: float) -> void:
	since_hit += delta


func setup(maximum: float) -> void:
	max_health = maximum
	current = maximum
	is_dead = false
	_broadcast()


## Raising max HP also heals by the same amount (Vigor draft).
func set_max(maximum: float) -> void:
	var gained := maximum - max_health
	max_health = maximum
	current = clampf(current + maxf(gained, 0.0), 0.0, max_health)
	_broadcast()


func take_damage(amount: float) -> void:
	if is_dead or amount <= 0.0 or invulnerable:
		return
	current = maxf(current - amount, 0.0)
	since_hit = 0.0
	_broadcast()
	if current <= 0.0:
		is_dead = true
		died.emit()
		Events.player_died.emit()


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	current = minf(current + amount, max_health)
	_broadcast()


func ratio() -> float:
	return current / max_health if max_health > 0.0 else 0.0


func _broadcast() -> void:
	health_changed.emit(current, max_health)
	Events.player_health_changed.emit(current, max_health)
