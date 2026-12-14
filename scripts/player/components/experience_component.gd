class_name ExperienceComponent
extends Node
## XP and levels. Each level gained emits Events.leveled_up once; the
## draft panel queues them.

var level: int = 1
var xp: int = 0
var xp_base: int = 5
var xp_step: int = 4


func setup(base: int, step: int) -> void:
	xp_base = base
	xp_step = step
	level = 1
	xp = 0
	_broadcast()


func needed() -> int:
	return xp_base + xp_step * (level - 1)


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= needed():
		xp -= needed()
		level += 1
		Events.leveled_up.emit(level)
	_broadcast()


func _broadcast() -> void:
	Events.xp_changed.emit(xp, needed(), level)
