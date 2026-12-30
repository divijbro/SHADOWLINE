class_name EndingScreen
extends Control


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.add_child(v)
	var ending: String = SaveGame.state.ending
	var parts: Array = Campaign.ENDINGS.get(ending, Campaign.ENDINGS.core_cut).duplicate()
	var s: Dictionary = SaveGame.state.stats
	parts.append("Time on the line %d:%02d    Machines shut down %d    Times found %d" % [int(s.time) / 60, int(s.time) % 60, int(s.disabled), int(s.downs)])
	if Game.last_grade:
		parts[-1] += "    Last mission rank " + str(Game.last_grade.rank)
	var delay := 0.6
	for i in parts.size():
		var l := UiKit.wrap(UiKit.text(parts[i], 27 if i < parts.size() - 1 else 19, UiKit.INK if i < parts.size() - 1 else UiKit.DIM), 900)
		l.add_theme_constant_override("line_spacing", 10)
		l.modulate.a = 0.0
		v.add_child(l)
		create_tween().tween_property(l, "modulate:a", 1.0, 1.4).set_delay(delay)
		delay += 2.4
	var t := TitleMark.new()
	t.modulate.a = 0.0
	v.add_child(UiKit.gap(20))
	v.add_child(t)
	create_tween().tween_property(t, "modulate:a", 1.0, 1.4).set_delay(delay)
	var b := UiKit.button("Return to menu", func(): Game.to_menu())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	b.grab_focus.call_deferred()
