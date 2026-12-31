class_name PauseMenu
extends Control

var _panel: Control
var _first: Button
var _list: PanelContainer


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
	if _others():
		v.add_child(UiKit.button("People", _people))
	v.add_child(UiKit.button("Leave the match", func(): Game.to_menu()))
	if Net.online and Net.is_host():
		v.add_child(UiKit.text("You are hosting at %s. %s" % [Net.address(), "If you leave, the match goes on with another player as host." if Game.level.arena.heirs else "Leaving ends the match for everyone."], 16, UiKit.DIM))
	_first.grab_focus.call_deferred()


func back() -> bool:
	if is_instance_valid(_panel):
		_panel.queue_free()
		return true
	return false


## Everyone else who is a person, as [uid, name].
func _others() -> Array:
	var a := Game.level.arena
	return a.roster.keys().filter(func(u): return u != a.me and not a.roster[u].bot).map(func(u): return [u, a.roster[u].name])


## Muting works on this device only. Removing is for the host.
func _people() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
		_list = null
		return
	_list = PanelContainer.new()
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.03, 0.036, 0.045, 0.9)
	card.set_content_margin_all(22)
	_list.add_theme_stylebox_override("panel", card)
	_list.position = Vector2(UiKit.insets(self).x + 600, 120)
	add_child(_list)
	var grid := GridContainer.new()
	grid.columns = 3 if Net.is_host() else 2
	grid.add_theme_constant_override("h_separation", 34)
	_list.add_child(grid)
	for p in _others():
		var who: String = p[1]
		grid.add_child(UiKit.text(who, 24, UiKit.INK, 0.3))
		var hush := UiKit.button("", func(): pass, 22)
		var show_ := func(): hush.text = "Unmute" if Game._chat.muted.has(who.to_lower()) else "Mute"
		hush.custom_minimum_size.x = 110
		show_.call()
		hush.pressed.connect(func():
			Game._chat.mute(who, not Game._chat.muted.has(who.to_lower()))
			show_.call())
		grid.add_child(hush)
		if grid.get_child_count() == 2:
			hush.grab_focus.call_deferred()
		if Net.is_host():
			# One press asks, the next one does it.
			var out := UiKit.button("Remove", func(): pass, 22)
			out.custom_minimum_size.x = 190
			out.pressed.connect(func():
				if out.text == "Remove":
					out.text = "Really remove?"
				else:
					Net.remove(p[0])
					out.text = "Removed"
					out.disabled = true)
			grid.add_child(out)
