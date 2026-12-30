class_name SurvivalScreen
extends Control
## Result of a Long Night run.

var wave := 0
var kills := 0
var score := 0
var record := false


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02, 0.9)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.custom_minimum_size.x = 620
	m.add_child(v)
	v.add_child(UiKit.text("Morning is still a long way off" if wave < 10 else "The night gave up first", 48, UiKit.INK, 0.4, 1))
	v.add_child(UiKit.rule(UiKit.AMBER, 2))
	v.add_child(UiKit.gap(12))
	v.add_child(UiKit.text("Wave %d    Machines shut down %d    %d points" % [wave, kills, score], 25))
	v.add_child(UiKit.text("New record" if record else "Best: wave %d, %d points" % [Profile.survival.wave, Profile.survival.score], 20, UiKit.AMBER if record else UiKit.DIM))
	v.add_child(UiKit.gap(26))
	var b := UiKit.button("Try again", func(): Game.start_survival())
	v.add_child(b)
	v.add_child(UiKit.button("Return to menu", func(): Game.to_menu()))
	b.grab_focus.call_deferred()
