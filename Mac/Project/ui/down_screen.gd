class_name DownScreen
extends Control


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02, 0.8)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.custom_minimum_size.x = 420
	m.add_child(v)
	v.add_child(UiKit.text("The light found you", 60, UiKit.INK, 0.4, 1))
	v.add_child(UiKit.text("Keep to the dark, and move when the eye turns away.", 21, UiKit.DIM))
	v.add_child(UiKit.gap(28))
	var b := UiKit.button("Try again from checkpoint", func(): Game.continue_game())
	v.add_child(b)
	v.add_child(UiKit.button("Quit to menu", func(): Game.to_menu()))
	b.grab_focus.call_deferred()
