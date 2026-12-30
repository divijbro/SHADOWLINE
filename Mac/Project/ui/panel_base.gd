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


func close() -> void:
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
