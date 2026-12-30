class_name MainMenu
extends Control
## Main menu with New Game, Continue, mission replay, settings and credits.

var _col: VBoxContainer
var _side: Control
var _focus: Button


func _ready() -> void:
	UiKit.full(self)
	add_child(UiKit.shade())
	var m := UiKit.margins(self)
	add_child(m)
	var rows := UiKit.column(0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(rows)
	rows.add_child(UiKit.gap(36))
	rows.add_child(TitleMark.new())
	rows.add_child(UiKit.gap(10))
	rows.add_child(UiKit.text("Kessrin Pass, January. The machines are awake.", 21, UiKit.DIM))
	var space := UiKit.gap(0)
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(space)
	_col = UiKit.column(2)
	_col.custom_minimum_size.x = 420
	_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_child(_col)
	rows.add_child(UiKit.gap(18))
	var foot := "Version %s   %s" % [ProjectSettings.get_setting("application/config/version"), Settings.PRESET_NAMES[Settings.active_name]]
	if Settings.hardware.method == "gl_compatibility":
		foot += "   Compatibility renderer"
	rows.add_child(UiKit.text(foot, 15, UiKit.DIM))
	_root()


func _fill(items: Array) -> void:
	for c in _col.get_children():
		c.queue_free()
	_focus = null
	for i in items:
		var b := UiKit.button(i[0], i[1])
		if i.size() > 2:
			b.disabled = i[2]
			if b.disabled:
				b.focus_mode = Control.FOCUS_NONE
		_col.add_child(b)
		if _focus == null and not b.disabled:
			_focus = b
	_focus.grab_focus.call_deferred()


func _root() -> void:
	var items := []
	if SaveGame.has_campaign():
		items.append(["Continue", func(): Game.continue_game()])
	items.append(["New game", _confirm_new])
	if int(SaveGame.state.unlocked) > 0:
		items.append(["Missions", _missions])
	items.append(["The Long Night", func(): Game.start_survival()])
	items.append(["Achievements", _achievements])
	items.append(["Settings", _settings])
	items.append(["Credits", _credits])
	if not OS.has_feature("mobile"):
		items.append(["Quit", func(): Game.quit()])
	_fill(items)


func _confirm_new() -> void:
	if not SaveGame.has_campaign():
		_difficulty()
		return
	_fill([["Keep current campaign", _root], ["Erase it and start again", _difficulty]])


func _difficulty() -> void:
	var pick := func(d: int):
		Settings.put("game", "difficulty", d)
		Game.new_game()
	_fill([["Story: machines are slow to notice", pick.bind(0)], ["Standard", pick.bind(1)], ["Severe: short fuses, long nights", pick.bind(2)], ["Back", _root]])


func _missions() -> void:
	var items := []
	for i in Campaign.MISSIONS.size():
		var m: Dictionary = Campaign.MISSIONS[i]
		var r: Dictionary = Profile.records.get(m.id, {})
		var best := "     %s   %s" % [r.rank, clock(r.time)] if r else ""
		items.append([m.title + best, Game.start_mission.bind(i), i > int(SaveGame.state.unlocked)])
	items.append(["Back", _root])
	_fill(items)


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _achievements() -> void:
	_open(AchievementsPanel.new())


func _settings() -> void:
	_open(SettingsPanel.new())


func _credits() -> void:
	_open(CreditsPanel.new())


func _open(p: Control) -> void:
	if is_instance_valid(_side):
		return
	_side = p
	add_child(p)
	p.tree_exited.connect(func():
		if is_inside_tree() and is_instance_valid(_focus):
			_focus.grab_focus())
