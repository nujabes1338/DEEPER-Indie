class_name DraftPanel
extends CanvasLayer
## Level-up draft: pauses the game and offers 3 random upgrades. Keys 1/2/3,
## gamepad X/Y/B, or click. Multiple level-ups queue up.

@export var pool: Array[UpgradeData] = []
@export var choices: int = 3

var offered: Array[UpgradeData] = []
var _pending: int = 0
var _root: Control
var _buttons: Array[Button] = []
var _title: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_title = Label.new()
	_title.text = "THE DEPTHS OFFER A GIFT"
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color(0.45, 0.85, 0.8))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -400
	_title.offset_right = 400
	_title.offset_top = 120
	_root.add_child(_title)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.offset_left = -390
	row.offset_right = 390
	row.offset_top = -90
	row.offset_bottom = 90
	row.add_theme_constant_override("separation", 24)
	_root.add_child(row)
	for k in choices:
		var b := Button.new()
		b.custom_minimum_size = Vector2(240, 180)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 17)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.08)
		sb.border_color = Color(0.4, 0.33, 0.28)
		sb.set_border_width_all(2)
		var hov := sb.duplicate() as StyleBoxFlat
		hov.border_color = Color(0.45, 0.85, 0.8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("focus", hov)
		b.add_theme_stylebox_override("pressed", hov)
		b.pressed.connect(choose.bind(k))
		row.add_child(b)
		_buttons.append(b)
	_root.visible = false
	Events.leveled_up.connect(_on_level_up)


func is_open() -> bool:
	return _root.visible


func _on_level_up(_level: int) -> void:
	_pending += 1
	if not is_open():
		_open()


func _open() -> void:
	offered = _roll()
	if offered.is_empty():
		_pending = 0
		return
	for k in _buttons.size():
		var b := _buttons[k]
		b.visible = k < offered.size()
		if b.visible:
			var u := offered[k]
			b.text = "[%d]\n%s\n\n%s" % [k + 1, u.display_name, u.description]
	_root.visible = true
	get_tree().paused = true
	_buttons[0].grab_focus()


func choose(k: int) -> void:
	if not is_open() or k >= offered.size():
		return
	var u := offered[k]
	_pending -= 1
	_root.visible = false
	get_tree().paused = false
	Events.upgrade_chosen.emit(u)
	if _pending > 0:
		_open()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	for k in 3:
		if event.is_action_pressed("draft_%d" % (k + 1)):
			choose(k)
			get_viewport().set_input_as_handled()
			return


## Weighted pick of distinct upgrades.
func _roll() -> Array[UpgradeData]:
	var bag: Array[UpgradeData] = pool.duplicate()
	var out: Array[UpgradeData] = []
	while out.size() < choices and not bag.is_empty():
		var total := 0.0
		for u in bag:
			total += u.weight
		var roll := randf() * total
		var pick := bag.size() - 1
		for idx in bag.size():
			roll -= bag[idx].weight
			if roll <= 0.0:
				pick = idx
				break
		out.append(bag[pick])
		bag.remove_at(pick)
	return out
