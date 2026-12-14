class_name DebugTools
extends Node
## M1 test helpers. F1-F4 grant an item, F5 level up, F6 god mode,
## F7 end the horde timer, F8 spawn 300 enemies.

@export var items: Array[ItemData] = []

var main: Main


func setup(m: Main) -> void:
	main = m


func _unhandled_input(event: InputEvent) -> void:
	if main == null:
		return
	for k in 4:
		var action: String = ["debug_item_split", "debug_item_homing", "debug_item_chain", "debug_item_venom"][k]
		if event.is_action_pressed(action) and k < items.size():
			main.player.inventory.add_item(items[k])
	if event.is_action_pressed("debug_level_up"):
		var e := main.player.experience
		e.add_xp(e.needed() - e.xp)
	if event.is_action_pressed("debug_toggle_god"):
		main.player.health.invulnerable = not main.player.health.invulnerable
	if event.is_action_pressed("debug_end_wave"):
		main.room.end_wave()
	if event.is_action_pressed("debug_stress"):
		main.spawner.burst(300)


func _process(_delta: float) -> void:
	if main == null:
		return
	main.hud.debug_line = "FPS %d   enemies %d   bolts %d   swarm %.2f ms%s" % [
		Engine.get_frames_per_second(), main.swarm.count, main.projectiles.count,
		main.swarm.update_ms, "   GOD" if main.player.health.invulnerable else ""]
