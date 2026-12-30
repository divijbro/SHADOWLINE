class_name DebriefScreen
extends Control
## Between missions: spend recovered schematics on upgrades, then carry on.

var mission: Dictionary
var _points: Label
var _rows: VBoxContainer
var _go: Button


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(6)
	m.add_child(v)
	v.add_child(UiKit.gap(10))
	v.add_child(UiKit.text("%s complete" % mission.title, 56, UiKit.INK, 0.4, 1))
	v.add_child(UiKit.rule(UiKit.AMBER, 2))
	if Game.last_grade:
		var run: Dictionary = SaveGame.state.run
		var g := Game.last_grade
		v.add_child(UiKit.gap(6))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 28)
		h.add_child(UiKit.text("Rank " + str(g.rank), 40, UiKit.AMBER, 0.5, 2))
		var facts := "Time %s    Spotted %d    Down %d    Machines shut down %d" % [MainMenu.clock(run.get("time", 0.0)), int(run.get("spotted", 0)), int(run.get("downs", 0)), int(run.get("disabled", 0))]
		var l := UiKit.text(facts + ("    New best" if g.best else ""), 20, UiKit.DIM)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		v.add_child(h)
	v.add_child(UiKit.gap(14))
	_points = UiKit.text("", 23, UiKit.AMBER, 0.2)
	v.add_child(_points)
	_rows = UiKit.column(4)
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_rows)
	var next := Campaign.by_index(int(SaveGame.state.mission))
	_go = UiKit.button("Continue to %s" % next.title, func(): Game.next_mission(), 30)
	v.add_child(_go)
	v.add_child(UiKit.button("Quit to menu", func(): Game.to_menu(), 22))
	_fill()
	_go.grab_focus.call_deferred()


func _fill() -> void:
	_points.text = "Schematics to spend: %d" % int(SaveGame.state.points)
	for c in _rows.get_children():
		c.queue_free()
	for id in SaveGame.UPGRADES:
		var u: Dictionary = SaveGame.UPGRADES[id]
		var cost: int = SaveGame.next_cost(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 26)
		var name := UiKit.text("%s  %d/%d" % [u.name, SaveGame.level(id), u.cost.size()], 23)
		name.custom_minimum_size.x = 300
		h.add_child(name)
		var t := UiKit.text(u.text, 19, UiKit.DIM)
		t.custom_minimum_size.x = 470
		h.add_child(t)
		var b := UiKit.button("Fully fitted" if cost < 0 else "Fit for %d" % cost, func():
			if SaveGame.buy(id):
				_fill()
				_go.grab_focus(), 21)
		b.disabled = cost < 0 or cost > int(SaveGame.state.points)
		if b.disabled:
			b.focus_mode = Control.FOCUS_NONE
		h.add_child(b)
		_rows.add_child(h)
