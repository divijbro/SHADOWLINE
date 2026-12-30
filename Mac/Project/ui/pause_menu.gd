class_name PauseMenu
extends Control

var _panel: Control
var _first: Button


func _ready() -> void:
	UiKit.full(self)
	add_child(UiKit.shade())
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.custom_minimum_size.x = 420
	m.add_child(v)
	v.add_child(UiKit.text(Game.mission.title, 52, UiKit.INK, 0.4, 1))
	if Game.in_match():
		_match(v)
		return
	var o: Dictionary = Game.level.director.current()
	v.add_child(UiKit.text(o.get("text", ""), 21, UiKit.AMBER))
	v.add_child(UiKit.gap(28))
	_first = UiKit.button("Resume", func(): Game.resume())
	v.add_child(_first)
	v.add_child(UiKit.button("Start the night again" if Game.surviving() else "Restart from checkpoint", func(): Game.retry()))
	v.add_child(UiKit.button("Photo mode", func(): Game.photo()))
	v.add_child(UiKit.button("Settings", func():
		_panel = SettingsPanel.new()
		_panel.tree_exited.connect(func():
			if is_inside_tree():
				_first.grab_focus())
		add_child(_panel)))
	v.add_child(UiKit.button("Give up and quit to menu" if Game.surviving() else "Save and quit to menu", func(): Game.to_menu()))
	v.add_child(UiKit.text("This run is not saved." if Game.surviving() else "Progress is kept from your last checkpoint.", 16, UiKit.DIM))
	_first.grab_focus.call_deferred()


func _match(v: VBoxContainer) -> void:
	v.add_child(UiKit.text("The match carries on while you are here." if Net.online else "Match paused.", 21, UiKit.AMBER))
	v.add_child(UiKit.gap(14))
	if Game.level.arena.goals:
		v.add_child(UiKit.text("Goals for this match", 18, UiKit.DIM))
		v.add_child(Challenges.rows(Game.level.arena.goals, Game.level.arena.mine))
		v.add_child(UiKit.gap(20))
	_first = UiKit.button("Resume", func(): Game.resume())
	v.add_child(_first)
	if not Net.online:
		v.add_child(UiKit.button("Photo mode", func(): Game.photo()))
	v.add_child(UiKit.button("Settings", func():
		_panel = SettingsPanel.new()
		_panel.tree_exited.connect(func():
			if is_inside_tree():
				_first.grab_focus())
		add_child(_panel)))
	v.add_child(UiKit.button("Leave the match", func(): Game.to_menu()))
	if Net.online and Net.is_host():
		v.add_child(UiKit.text("You are hosting at %s. Leaving ends the match for everyone." % Net.address(), 16, UiKit.DIM))
	_first.grab_focus.call_deferred()


func back() -> bool:
	if is_instance_valid(_panel):
		_panel.queue_free()
		return true
	return false
