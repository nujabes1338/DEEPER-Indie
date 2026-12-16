class_name StatBlock
extends RefCounted
## The player's numbers. Everything that changes a stat goes through here:
##   final = (base + sum(add)) * (1 + sum(mult))
## Items and upgrades are just lists of StatModifier, so a new item is a
## new .tres with no code.
##
## Stat keys used in M1:
##   damage, fire_rate, projectile_speed, projectile_count, pierce,
##   target_range, size, split_count, homing, chain_count, poison_dps,
##   move_speed, max_health, pickup_radius

signal changed

var _base := {}
var _add := {}
var _mult := {}
var _cache := {}


func set_base(stat: StringName, value: float) -> void:
	_base[stat] = value
	_cache.clear()
	changed.emit()


func apply(mods: Array[StatModifier]) -> void:
	for m in mods:
		_add[m.stat] = float(_add.get(m.stat, 0.0)) + m.add
		_mult[m.stat] = float(_mult.get(m.stat, 0.0)) + m.mult
	_cache.clear()
	changed.emit()


func value(stat: StringName) -> float:
	if _cache.has(stat):
		return _cache[stat]
	var v: float = (float(_base.get(stat, 0.0)) + float(_add.get(stat, 0.0))) * (1.0 + float(_mult.get(stat, 0.0)))
	_cache[stat] = v
	return v


## Integer stats (counts) round down, never below zero.
func count(stat: StringName) -> int:
	return maxi(int(floor(value(stat) + 0.001)), 0)
