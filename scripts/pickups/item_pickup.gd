class_name ItemPickup
extends Node2D
## A stone altar holding one item. Walk onto it to take the item. Only a
## handful exist at once, so a node per altar is fine.

const TOUCH := 30.0
const RISE_TIME := 0.8

var item: ItemData
var player: Player
## True once the player took the item (false if the altar was just cleared away).
var taken: bool = false
var _t: float = 0.0
var _label: Label


func setup(i: ItemData, p: Player) -> void:
	item = i
	player = p
	_label = Label.new()
	_label.text = item.display_name
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", item.color.lightened(0.3))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(160, 20)
	_label.position = Vector2(-80, -58)
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if player == null or item == null or _t < RISE_TIME:
		return
	if player.global_position.distance_to(global_position) < TOUCH + player.movement.radius:
		taken = true
		player.inventory.add_item(item)
		queue_free()


func _draw() -> void:
	var rise := clampf(_t / RISE_TIME, 0.0, 1.0)
	var c := item.color
	# Altar slab.
	draw_circle(Vector2(0, 6), 30.0, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-22, -6, 44, 18), Color(0.16, 0.14, 0.15))
	draw_rect(Rect2(-22, -6, 44, 18), Color(0.32, 0.27, 0.25), false, 2.0)
	# Glow and floating orb.
	var bob := sin(_t * 3.0) * 3.0
	var y := -22.0 * rise + bob
	draw_circle(Vector2(0, y), 26.0 * rise, Color(c.r, c.g, c.b, 0.12))
	draw_circle(Vector2(0, y), 14.0 * rise, Color(c.r, c.g, c.b, 0.3))
	draw_circle(Vector2(0, y), 8.0 * rise, c.lightened(0.4))
	if _label:
		_label.modulate.a = rise
