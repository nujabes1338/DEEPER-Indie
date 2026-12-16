class_name ScreenFade
extends CanvasLayer
## Full-screen black used between rooms.

var _rect: ColorRect


func _ready() -> void:
	layer = 8
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


## Tween to an opacity; await the returned signal to wait for it.
func fade_to(alpha: float, seconds: float) -> Signal:
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", alpha, maxf(seconds, 0.01))
	return tw.finished


func opacity() -> float:
	return _rect.color.a
