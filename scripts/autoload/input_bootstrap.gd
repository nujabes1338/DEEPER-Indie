extends Node
## Registers the default input map in code so the project works without
## hand-editing project.godot. M4 (settings / rebinding) will layer saved
## user bindings on top of these defaults.

const DEADZONE := 0.2


func _enter_tree() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("move_up", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("move_down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("draft_1", [KEY_1, KEY_KP_1], [JOY_BUTTON_X], [])
	_add_action("draft_2", [KEY_2, KEY_KP_2], [JOY_BUTTON_Y], [])
	_add_action("draft_3", [KEY_3, KEY_KP_3], [JOY_BUTTON_B], [])
	_add_action("restart", [KEY_R], [JOY_BUTTON_START], [])
	# Debug-only actions (test helpers).
	_add_action("debug_item_split", [KEY_F1], [], [])
	_add_action("debug_item_homing", [KEY_F2], [], [])
	_add_action("debug_item_chain", [KEY_F3], [], [])
	_add_action("debug_item_venom", [KEY_F4], [], [])
	_add_action("debug_level_up", [KEY_F5], [], [])
	_add_action("debug_toggle_god", [KEY_F6], [], [])
	_add_action("debug_end_wave", [KEY_F7], [], [])
	_add_action("debug_stress", [KEY_F8], [], [])
	_add_action("debug_clear_room", [KEY_F9], [], [])
	_add_action("debug_warp_boss", [KEY_F10], [], [])


func _add_action(action: StringName, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, DEADZONE)
	for k: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)
	for b: int in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b as JoyButton
		InputMap.action_add_event(action, jb)
	for a: Array in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[0] as JoyAxis
		jm.axis_value = a[1]
		InputMap.action_add_event(action, jm)
