class_name EndScreen
extends CanvasLayer
## Win and lose screens. Shown a moment after death or after the floor's
## boss falls. Pauses the game; R / Start / the button begins a new run on a
## fresh floor.

const DEATH_DELAY := 1.4
const BONE := Color(0.88, 0.83, 0.72)
const BLOOD := Color(0.75, 0.15, 0.12)
const GOLD := Color(0.95, 0.78, 0.35)

var player: Player
var floor_director: FloorDirector
var won: bool = false

var _root: Control
var _title: Label
var _sub: Label
var _stats: Label
var _items: Label
var _restart: Button
var _quit: Button


func setup(p: Player, f: FloorDirector) -> void:
	player = p
	floor_director = f


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 15
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -360
	box.offset_right = 360
	box.offset_top = -220
	box.offset_bottom = 220
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)
	_title = _label(54, BONE)
	box.add_child(_title)
	_sub = _label(18, BONE.darkened(0.25))
	box.add_child(_sub)
	_stats = _label(19, BONE)
	box.add_child(_stats)
	_items = _label(15, BONE.darkened(0.15))
	_items.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_items)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	_restart = _button("[R]  Descend again")
	_restart.pressed.connect(restart)
	row.add_child(_restart)
	_quit = _button("Quit")
	_quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(_quit)
	_root.visible = false
	Events.player_died.connect(func() -> void:
		get_tree().create_timer(DEATH_DELAY).timeout.connect(show_screen.bind(false)))
	Events.floor_completed.connect(show_screen.bind(true))


func is_open() -> bool:
	return _root.visible


func show_screen(p_won: bool) -> void:
	if is_open():
		return
	won = p_won
	if won:
		_title.text = "FLOOR CONQUERED"
		_title.add_theme_color_override("font_color", GOLD)
		_sub.text = "The Warden falls. Deeper floors wait below (Milestone 3)."
	else:
		_title.text = "YOU DIED"
		_title.add_theme_color_override("font_color", BLOOD)
		_sub.text = "The crypt keeps another soul."
	var layout := floor_director.layout if floor_director else null
	var t := RunState.elapsed
	var lines := PackedStringArray()
	lines.append("Time  %d:%02d" % [int(t) / 60, int(t) % 60])
	lines.append("Kills  %d" % RunState.kills)
	if layout:
		lines.append("Rooms cleared  %d / %d" % [layout.cleared_combat_count(), layout.combat_count()])
	if player:
		lines.append("Level  %d" % player.experience.level)
	lines.append("Floor seed  %d" % RunState.floor_seed)
	_stats.text = "\n".join(lines)
	_items.text = _item_line()
	_root.visible = true
	get_tree().paused = true
	_restart.grab_focus()


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		restart()


func _item_line() -> String:
	if player == null or player.inventory.order.is_empty():
		return "No relics carried."
	var parts := PackedStringArray()
	for id: StringName in player.inventory.order:
		var it: ItemData = player.inventory.items[id]
		parts.append("%s x%d" % [it.display_name, player.inventory.stacks[id]])
	return "Relics:  " + "   ".join(parts)


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 48)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.08)
	sb.border_color = Color(0.4, 0.33, 0.28)
	sb.set_border_width_all(2)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.border_color = GOLD
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("focus", hov)
	b.add_theme_stylebox_override("pressed", hov)
	return b
