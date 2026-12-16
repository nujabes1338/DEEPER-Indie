class_name Hud
extends CanvasLayer
## Placeholder HUD built in code: HP, XP bar + level, room banner/timer,
## minimap, boss health bar, held items with stacks and an item toast.
## Win / lose screens live in EndScreen.

const BLOOD := Color(0.62, 0.08, 0.08)
const BONE := Color(0.88, 0.83, 0.72)
const SOUL := Color(0.45, 0.85, 0.8)

var player: Player
var room: Room
var swarm: EnemySwarm
var floor_director: FloorDirector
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
var _debug: Label
var _banner_flash: float = 0.0
## Seconds left to show a calm room's title banner.
var _title_t: float = 0.0
var _title_text: String = ""
var _title_sub: String = ""
var _minimap: Minimap
var _boss_box: Control
var _boss_name: Label
var _boss_bar: ProgressBar


func setup(p: Player, r: Room, s: EnemySwarm, f: FloorDirector) -> void:
	player = p
	room = r
	swarm = s
	floor_director = f
	_minimap.setup(f)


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

	_minimap = Minimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -330
	_minimap.offset_right = -14
	_minimap.offset_top = 14
	_minimap.offset_bottom = 230
	root.add_child(_minimap)

	_boss_box = Control.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -330
	_boss_box.offset_right = 330
	_boss_box.offset_top = 84
	_boss_box.offset_bottom = 124
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_boss_box)
	_boss_name = _label(16, Color(1.0, 0.55, 0.45))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.size = Vector2(660, 20)
	_boss_box.add_child(_boss_name)
	_boss_bar = _bar(Color(0.7, 0.1, 0.08), Color(0.1, 0.02, 0.02))
	_boss_bar.position = Vector2(0, 24)
	_boss_bar.size = Vector2(660, 14)
	_boss_box.add_child(_boss_bar)
	_boss_box.visible = false

	_debug = _label(12, Color(0.6, 0.6, 0.6))
	_debug.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug.offset_left = -520
	_debug.offset_right = -16
	_debug.offset_top = -36
	_debug.offset_bottom = -16
	root.add_child(_debug)

	Events.player_health_changed.connect(_on_hp)
	Events.xp_changed.connect(_on_xp)
	Events.item_collected.connect(_on_item)
	Events.room_sealed.connect(func(_d: int) -> void: _banner_flash = 1.0)
	Events.room_cleared.connect(func(_d: int) -> void: _banner_flash = 1.0)
	Events.room_entered.connect(_on_room_entered)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_health_changed.connect(_on_boss_hp)
	Events.boss_enraged.connect(func() -> void:
		_boss_name.text += "  (ENRAGED)"
		_banner_flash = 1.0)
	Events.boss_defeated.connect(func(_p: Vector2) -> void: _boss_box.visible = false)


func _process(delta: float) -> void:
	if room == null:
		return
	_banner_flash = maxf(_banner_flash - delta, 0.0)
	_title_t = maxf(_title_t - delta, 0.0)
	var boss_room := room.mode == Room.Mode.BOSS
	var progress := ""
	if floor_director and not floor_director.layout.rooms.is_empty():
		var l := floor_director.layout
		progress = "%s   rooms cleared %d / %d" % [floor_director.data.display_name, l.cleared_combat_count(), l.combat_count()]
	match room.state:
		Room.State.IDLE:
			_banner.text = "SOMETHING STIRS BELOW..." if boss_room else "THE DOORS GRIND SHUT..."
			_sub.text = progress
		Room.State.SEALED:
			if boss_room:
				# Shown briefly, then cleared so the arena's top stays visible.
				var show_banner := _title_t > 0.0
				_banner.text = "SLAY THE WARDEN" if show_banner else ""
				_sub.text = "the doors will not open while it lives" if show_banner else ""
			else:
				var left := room.wave_time_left()
				_banner.text = "SURVIVE  %d:%02d" % [int(left) / 60, int(left) % 60]
				_sub.text = progress
		Room.State.MOP_UP:
			_banner.text = "SLAY THE REMAINING"
			_sub.text = "%d left" % swarm.alive_count()
		Room.State.CLEARED:
			if floor_director and floor_director.just_cleared:
				_banner.text = "THE WARDEN FALLS" if boss_room else "ROOM CLEARED"
				_sub.text = "" if boss_room else "Find the skull door. The Warden waits."
			elif _title_t > 0.0:
				_banner.text = _title_text
				_sub.text = _title_sub
			else:
				_banner.text = ""
				_sub.text = ""
	_banner.modulate.a = 1.0
	if room.state == Room.State.CLEARED and _title_t > 0.0 and not (floor_director and floor_director.just_cleared):
		_banner.modulate.a = clampf(_title_t, 0.0, 1.0)
	var a := _banner.modulate.a
	_banner.modulate = Color(1, 1, 1).lerp(Color(1, 0.3, 0.25), _banner_flash)
	_banner.modulate.a = a
	_sub.modulate.a = a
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


func _on_room_entered(_id: int, kind: int, first_visit: bool) -> void:
	_boss_box.visible = false
	_title_t = 0.0
	match kind:
		FloorRoom.Kind.START:
			if first_visit:
				_title_text = floor_director.data.display_name.to_upper() if floor_director else "THE CRYPT"
				_title_sub = "Floor 1   find the Warden's lair"
				_title_t = 3.5
		FloorRoom.Kind.TREASURE:
			if first_visit:
				_title_text = "A FORGOTTEN RELIQUARY"
				_title_sub = "a relic rests here, unguarded"
				_title_t = 3.0


func _on_boss_spawned(boss_name: String, subtitle: String) -> void:
	_boss_name.text = boss_name.to_upper()
	_boss_box.visible = true
	_title_text = boss_name.to_upper()
	_title_sub = subtitle
	_title_t = 4.0
	_banner_flash = 1.0


func _on_boss_hp(cur: float, maxv: float) -> void:
	_boss_bar.max_value = maxv
	_boss_bar.value = cur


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
