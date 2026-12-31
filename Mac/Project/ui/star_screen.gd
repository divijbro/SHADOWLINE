class_name StarScreen
extends Control
## The player of the match, for a few seconds before the results. Any press goes on.

const LONG := 5.0

var _left := LONG


func _init(m: ArenaMatch, uid: int) -> void:
	UiKit.full(self)
	add_child(UiKit.shade(true, 0.7))
	var box := UiKit.margins(self)
	add_child(box)
	var v := UiKit.column(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(v)
	v.add_child(UiKit.text("Draw" if m.winner == "draw" else "Victory" if m.did_win() else "Defeat", 30, UiKit.AMBER, 0.4, 2))
	v.add_child(UiKit.text("Player of the match", 24, UiKit.DIM))
	v.add_child(UiKit.text(m.roster[uid].name, 72, UiKit.INK, 0.45, 2))
	var r: Dictionary = m.roster[uid]
	v.add_child(UiKit.text("%d takedown%s, down %d time%s" % [r.kills, "" if r.kills == 1 else "s", r.deaths, "" if r.deaths == 1 else "s"], 26, UiKit.INK))
	if m.awards.has(uid):
		v.add_child(UiKit.text(m.awards[uid], 22, UiKit.AMBER))


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_go_on()


func _input(event: InputEvent) -> void:
	if _left < LONG - 0.8 and event.is_pressed() and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		_go_on()


func _go_on() -> void:
	set_process(false)
	set_process_input(false)
	Game.show_screen(MatchScreen.new())
