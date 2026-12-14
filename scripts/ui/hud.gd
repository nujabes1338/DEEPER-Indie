class_name Hud
extends CanvasLayer
## Placeholder HUD built in code: HP, XP bar + level, room banner/timer,
## held items with stacks, item toast, and an end screen.

const BLOOD := Color(0.62, 0.08, 0.08)
const BONE := Color(0.88, 0.83, 0.72)
const SOUL := Color(0.45, 0.85, 0.8)

var player: Player
var room: Room
var swarm: EnemySwarm
var debug_line: String = ""

var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _banner: Label
var _sub: Label
var _items_label: Label
var _toast: Label
var _toast_t: float = 0.0
var _end: Label
var _debug: Label
var _banner_flash: float = 0.0


func setup(p: Player, r: Room, s: EnemySwarm) -> void:
	player = p
	room = r
	swarm = s


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hp_bar = _bar(BLOOD, Color(0.12, 0.03, 0.03))
	_hp_bar.position = Vector2(24, 22)
	_hp_bar.size = Vector2(260, 18)
	root.add_child(_hp_bar)
	_hp_label = _label(14, BONE)
	_hp_label.position = Vector2(30, 21)
	root.add_child(_hp_label)

	_xp_bar = _bar(SOUL, Color(0.03, 0.06, 0.07))
	_xp_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_xp_bar.offset_top = -10
	_xp_bar.offset_bottom = 0
	root.add_child(_xp_bar)
	_level_label = _label(16, SOUL)
	_level_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_level_label.position = Vector2(24, -36)
	_level_label.offset_top = -36
	_level_label.offset_bottom = -14
	root.add_child(_level_label)

	_banner = _label(30, BONE)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 14
	root.add_child(_banner)
	_sub = _label(16, BONE.darkened(0.25))
	_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.offset_left = -400
	_sub.offset_right = 400
	_sub.offset_top = 54
	root.add_child(_sub)

	_items_label = _label(15, BONE)
	_items_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_items_label.offset_left = 24
	_items_label.offset_right = 900
	_items_label.offset_top = -62
	_items_label.offset_bottom = -40
	root.add_child(_items_label)

	_toast = _label(20, BONE)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -420
	_toast.offset_right = 420
	_toast.offset_top = -120
	_toast.offset_bottom = -40
	root.add_child(_toast)

	_end = _label(40, BONE)
	_end.set_anchors_preset(Control.PRESET_CENTER)
	_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end.offset_left = -400
	_end.offset_right = 400
	_end.offset_top = -60
	_end.visible = false
	root.add_child(_end)

	_debug = _label(12, Color(0.6, 0.6, 0.6))
	_debug.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug.offset_left = -420
	_debug.offset_right = -16
	_debug.offset_top = 16
	root.add_child(_debug)

	Events.player_health_changed.connect(_on_hp)
	Events.xp_changed.connect(_on_xp)
	Events.item_collected.connect(_on_item)
	Events.room_sealed.connect(func(_d: int) -> void: _banner_flash = 1.0)
	Events.room_cleared.connect(func(_d: int) -> void: _banner_flash = 1.0)
	Events.player_died.connect(_on_died)


func _process(delta: float) -> void:
	if room == null:
		return
	_banner_flash = maxf(_banner_flash - delta, 0.0)
	match room.state:
		Room.State.IDLE:
			_banner.text = "THE DOORS GRIND SHUT..."
			_sub.text = "Depth %d" % room.depth
		Room.State.SEALED:
			var left := room.wave_time_left()
			_banner.text = "SURVIVE  %d:%02d" % [int(left) / 60, int(left) % 60]
			_sub.text = "Depth %d   the doors are sealed" % room.depth
		Room.State.MOP_UP:
			_banner.text = "SLAY THE REMAINING"
			_sub.text = "%d left" % swarm.alive_count()
		Room.State.CLEARED:
			_banner.text = "ROOM CLEARED"
			_sub.text = "Take the reward, then walk through any door to go deeper"
	_banner.modulate = Color(1, 1, 1).lerp(Color(1, 0.3, 0.25), _banner_flash)
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	_debug.text = debug_line
	_refresh_items()


func _refresh_items() -> void:
	if player == null:
		return
	var inv := player.inventory
	var parts: PackedStringArray = []
	for id: StringName in inv.order:
		var it: ItemData = inv.items[id]
		parts.append("%s x%d" % [it.display_name, inv.stacks[id]])
	_items_label.text = "  ".join(parts)


func _on_hp(cur: float, maxv: float) -> void:
	_hp_bar.max_value = maxv
	_hp_bar.value = cur
	_hp_label.text = "%d / %d" % [ceili(cur), roundi(maxv)]


func _on_xp(cur: int, need: int, level: int) -> void:
	_xp_bar.max_value = need
	_xp_bar.value = cur
	_level_label.text = "LV %d" % level


func _on_item(item: ItemData, stacks: int) -> void:
	_toast.text = "%s%s\n%s" % [item.display_name, (" x%d" % stacks) if stacks > 1 else "", item.description]
	_toast.add_theme_color_override("font_color", item.color.lightened(0.35))
	_toast_t = 3.0


func _on_died() -> void:
	_end.text = "YOU DIED\n[R] to rise again"
	_end.add_theme_color_override("font_color", BLOOD.lightened(0.2))
	_end.visible = true


func _bar(fill: Color, bg: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := StyleBoxFlat.new()
	f.bg_color = fill
	var g := StyleBoxFlat.new()
	g.bg_color = bg
	g.border_color = Color(0.3, 0.25, 0.22)
	g.set_border_width_all(1)
	b.add_theme_stylebox_override("fill", f)
	b.add_theme_stylebox_override("background", g)
	return b


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
