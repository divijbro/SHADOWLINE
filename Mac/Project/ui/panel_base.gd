class_name PanelBase
extends Control
## Full-height panel with a heading, scrolling body and Back button.

var body: VBoxContainer
var heading := ""


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.016, 0.021, 0.028, 0.985)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(10)
	m.add_child(v)
	v.add_child(UiKit.text(heading, 44, UiKit.INK, 0.35, 1))
	v.add_child(UiKit.rule(UiKit.AMBER, 2))
	build_head(v)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	body = UiKit.column(4)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body)
	var b := UiKit.button("Back", close)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	build()
	b.grab_focus.call_deferred()


func build_head(_v: VBoxContainer) -> void:
	pass


func build() -> void:
	pass


## A lit 3D view over the right side of the panel, starting at `left` of its width.
func stage(left: float, fov: float, eye: Vector3, at: Vector3) -> SubViewport:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.anchor_left = left
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	box.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.016, 0.021, 0.028)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)
	for l in [[Vector3(-0.6, 2.7, 0), 1.5, Color(1.0, 0.93, 0.84)], [Vector3(-0.3, -0.7, 0), 1.0, Color(0.6, 0.75, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		view.add_child(d)
	var cam := Camera3D.new()
	cam.fov = fov
	view.add_child(cam)
	cam.look_at_from_position(eye, at)
	return view


func close() -> void:
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
