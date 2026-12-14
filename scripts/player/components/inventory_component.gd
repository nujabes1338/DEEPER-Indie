class_name InventoryComponent
extends Node
## Items the player holds, with stack counts. Each pickup applies the
## item's modifiers to the StatBlock again and re-mixes the bolt colour.

var stats: StatBlock
var pipeline: AttackPipeline
var base_color: Color = Color.WHITE
## id -> stacks
var stacks := {}
## id -> ItemData
var items := {}
## Pickup order, for the HUD.
var order: Array[StringName] = []


func setup(s: StatBlock, p: AttackPipeline, color: Color) -> void:
	stats = s
	pipeline = p
	base_color = color
	stacks.clear()
	items.clear()
	order.clear()
	_recolor()


func add_item(item: ItemData) -> void:
	if not stacks.has(item.id):
		stacks[item.id] = 0
		items[item.id] = item
		order.append(item.id)
	stacks[item.id] += 1
	stats.apply(item.modifiers)
	_recolor()
	Events.item_collected.emit(item, stacks[item.id])
	Events.stats_changed.emit()


func stacks_of(id: StringName) -> int:
	return int(stacks.get(id, 0))


func _recolor() -> void:
	if pipeline == null:
		return
	var total := 0
	for id: StringName in order:
		total += int(stacks[id])
	if total == 0:
		pipeline.bolt_color = base_color
		return
	var mix := Color(0, 0, 0, 1)
	for id: StringName in order:
		var w := float(stacks[id]) / total
		var c: Color = (items[id] as ItemData).color
		mix.r += c.r * w
		mix.g += c.g * w
		mix.b += c.b * w
	# Averaging hues washes toward white, so push saturation back up.
	pipeline.bolt_color = Color.from_hsv(mix.h, maxf(mix.s, 0.55), maxf(mix.v, 0.9))
