class_name TitleMark
extends Control
## The SHADOWLINE wordmark: one line of type crossed by the line between light and dark.

@export var size_px := 104
var _t := 0.0


func _ready() -> void:
	var f := UiKit.font(0.55, int(size_px * 0.10))
	custom_minimum_size = Vector2(f.get_string_size("SHADOWLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x, size_px * 1.08)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cut := size_px * 0.58
	# The same word twice, clipped above and below the line.
	_half(0.0, cut, UiKit.INK)
	_half(cut, size_px * 0.6, Color(0.36, 0.41, 0.47))


func _half(top: float, height: float, color: Color) -> void:
	var c := Control.new()
	c.clip_contents = true
	c.position = Vector2(-8, top)
	c.size = Vector2(custom_minimum_size.x + 40, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.draw.connect(func():
		c.draw_string(UiKit.font(0.55, int(size_px * 0.10)), Vector2(8, size_px * 0.92 - top), "SHADOWLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color))
	if top > 0.0:
		draw.connect(func():
			var reach := 1.0 - pow(1.0 - clampf(_t / 1.6, 0.0, 1.0), 3.0)
			draw_line(Vector2(-6, top), Vector2(-6 + (custom_minimum_size.x + 60) * reach, top), UiKit.AMBER, 2.0, true))


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.8:
		queue_redraw()
