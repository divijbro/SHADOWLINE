class_name LoadingScreen
extends Control
## Mission briefing shown while the level streams in on a background thread.

var mission: Dictionary
var progress := 0.0
var skipped := false
var _bar := 0.0
var _view: TextureRect
var _age := 0.0


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02)
	add_child(UiKit.full(bg))
	# A picture of the place being loaded, drifting slowly behind the briefing.
	var path := "res://assets/loading/%s.webp" % str(mission.get("scene", "")).get_file().get_basename()
	if ResourceLoader.exists(path):
		clip_contents = true
		_view = TextureRect.new()
		_view.texture = load(path)
		_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_view.modulate = Color(0.62, 0.64, 0.68, 0.0)
		add_child(UiKit.full(_view))
		var shade := TextureRect.new()
		var ramp := GradientTexture2D.new()
		ramp.gradient = Gradient.new()
		ramp.gradient.colors = PackedColorArray([Color(0.012, 0.015, 0.02, 0.92), Color(0.012, 0.015, 0.02, 0.15)])
		ramp.fill_to = Vector2(0.85, 0.0)
		shade.texture = ramp
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(UiKit.full(shade))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(v)
	v.add_child(UiKit.text(mission.place, 19, UiKit.DIM))
	v.add_child(UiKit.text(mission.title, 76, UiKit.INK, 0.45, 2))
	v.add_child(UiKit.gap(26))
	var b := UiKit.wrap(UiKit.text(mission.brief, 25, UiKit.INK), 860)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_constant_override("line_spacing", 9)
	v.add_child(b)


func _process(delta: float) -> void:
	_bar = lerpf(_bar, progress, 1.0 - exp(-5.0 * delta))
	if _view:
		_age += delta
		_view.modulate.a = smoothstep(0.0, 0.6, _age)
		_view.pivot_offset = size / 2
		_view.scale = Vector2.ONE * (1.03 + _age * 0.004)
	queue_redraw()


func _draw() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		var line := Control.new()
		UiKit.full(line)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
		line.draw.connect(func():
			var y := size.y * 0.86
			line.draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.12), 1.0)
			line.draw_line(Vector2(0, y), Vector2(size.x * _bar, y), UiKit.AMBER, 2.0))
		draw.connect(line.queue_redraw)


func _input(event: InputEvent) -> void:
	if progress >= 1.0 and event.is_pressed() and not event is InputEventMouseMotion:
		skipped = true
