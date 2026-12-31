class_name MainMenu
extends Control
## Main menu: a match against bots, hosting, joining, the gun list, settings and credits.

var _col: VBoxContainer
var _side: Control
var _focus: Button
var _badge: Control
var _status: Label
var _address: LineEdit
var _map: PanelContainer


func _ready() -> void:
	UiKit.full(self)
	add_child(UiKit.shade())
	var m := UiKit.margins(self)
	add_child(m)
	var rows := UiKit.column(0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(rows)
	# A phone is too low for all of the list below the title and air above it too.
	var low := get_viewport_rect().size.aspect() > 2.0
	rows.add_child(UiKit.gap(0 if low else 36))
	rows.add_child(TitleMark.new())
	rows.add_child(UiKit.gap(10))
	rows.add_child(UiKit.text("Ten guns. Five maps. Every platform.", 21, UiKit.DIM))
	var space := UiKit.gap(0)
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(space)
	_badge = Career.badge()
	rows.add_child(_badge)
	rows.add_child(UiKit.gap(8))
	_col = UiKit.column(2)
	_col.custom_minimum_size.x = 420
	_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_child(_col)
	_status = UiKit.wrap(UiKit.text("", 18, UiKit.AMBER), 620)
	_status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_child(_status)
	rows.add_child(UiKit.gap(2 if low else 18))
	var foot := "Version %s   %s" % [ProjectSettings.get_setting("application/config/version"), Settings.PRESET_NAMES[Settings.active_name]]
	if Settings.hardware.method == "gl_compatibility":
		foot += "   Compatibility renderer"
	rows.add_child(UiKit.text(foot, 15, UiKit.DIM))
	Net.changed.connect(func():
		if is_instance_valid(_address):
			_games())
	Net.refused.connect(_say)
	_root()


func _fill(items: Array) -> void:
	for c in _col.get_children():
		c.queue_free()
	_focus = null
	if _map:
		_map.queue_free()
		_map = null
	_status.text = ""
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
	_badge.show()
	if is_instance_valid(Game.level) and Game.level.own_soldier:
		Game.level.own_soldier.wear(Profile.look())
	Net.listen(false)
	var items := [["Play", _setup.bind(false)], ["Match of the day", _daily], ["Host for friends", _setup.bind(true)], ["Join a match", _join], ["Practice range", _practice]]
	items.append(["Guns and record", func(): _open(GunsPanel.new())])
	items.append(["Locker     %d coins" % Profile.coins, func(): _open(LockerPanel.new())])
	items.append(["Settings", _settings])
	items.append(["Credits", _credits])
	if not OS.has_feature("mobile"):
		items.append(["Quit", func(): Game.quit()])
	_fill(items)
	if Game.message:
		_say(Game.message)
		Game.message = ""


func _say(what: String) -> void:
	_status.text = what


const CHOICES := {"map": ["arena_town", "arena_lake", "arena_port", "arena_hall", "arena_yard"], "mode": ["teams", "solo", "guns", "zones", "flags", "rounds", "waves"], "arms": ["all", "rifles", "snipers", "shotguns", "pistols", "rockets"], "fighters": [2, 4, 6, 8, 10, 12], "goal": [10, 20, 40, 60, 100], "waves": [4, 8, 12, 16], "flags": [1, 3, 5, 8], "rounds": [3, 5, 7, 10], "minutes": [3, 5, 8, 12, 20], "skill": [0, 1, 2, 3]}
const SKY := {"time": ["morning", "midday", "golden", "sunset", "twilight", "night"], "day": [0, 48, 24, 12], "weather": ["changing", "clear", "cloudy", "overcast", "light_rain", "heavy_rain", "fog", "wind", "storm"]}


static func choice_text(key: String, v: Variant) -> String:
	match key:
		"map": return "Map:  %s" % ArenaMatch.MAPS[v].title
		"mode": return "Mode:  %s" % ArenaMatch.MODES[v]
		"arms": return "Guns:  %s" % ArenaMatch.ARMS[v][0]
		"fighters": return "Fighters:  %d" % v
		"waves": return "Waves:  %d" % v
		"flags": return "First to:  %d %s" % [v, "flag" if v == 1 else "flags"]
		"rounds": return "First to:  %d rounds" % v
		"goal": return "First to:  %d" % v
		"time": return "Starts at:  %s" % Climate.TIME_NAMES[v]
		"day": return "Passing of time:  %s" % Climate.DAYS[v]
		"weather": return "Weather:  %s" % Climate.WEATHER_NAMES[v]
		"minutes": return "Time limit:  %d minutes" % v
	return "Bots:  %s" % ArenaMatch.SKILLS[v]


## The choices that mean something in a mode.
static func choices_for(mode: String) -> Dictionary:
	var out := CHOICES.duplicate()
	for key in ["fighters", "goal", "minutes", "flags", "rounds"] if mode == "waves" else ["goal", "waves", "rounds"] if mode == "flags" else ["goal", "waves", "flags", "minutes"] if mode == "rounds" else ["waves", "flags", "rounds"]:
		out.erase(key)
	return out


## Match settings. Pressing a line steps it to its next value, which works the same by mouse, pad and touch.
func _setup(hosting: bool) -> void:
	_badge.hide()
	var g: Dictionary = Settings.data.game
	var items := [["Start hosting" if hosting else "Start match", _start.bind(hosting)]]
	var choices := choices_for(g.mode)
	for key in choices:
		items.append([choice_text(key, g[key]), func(): pass])
	items.append(["Sky:  %s, %s" % [Climate.TIME_NAMES[g.time].to_lower(), Climate.WEATHER_NAMES[g.weather].to_lower()], _sky.bind(hosting)])
	items.append(["Back", _root])
	_fill(items)
	_steps(choices, 1, hosting)
	_show_map()
	if hosting:
		var a := Net.address()
		_say("Empty places are filled by bots. Friends on your network can join from any device%s." % (", or by typing " + a if a else ""))
	else:
		_say(ArenaMatch.HINTS.waves if g.mode == "waves" else "You against bots. All ten guns are unlocked.")


## Today's mix of map, rules, guns and sky.
func _daily() -> void:
	_badge.hide()
	var day := Daily.today()
	var c := Daily.plan(day)
	_fill([["Start", func():
		Net.config = c
		Game.start_match(c)], ["Back", _root]])
	_show_map(c.map)
	var row: int = Profile.daily.row if Profile.daily.day >= day - 1 else 0
	var won: bool = Profile.daily.day >= day
	_say("%s\nBots: %s.\n%s%s" % [Daily.words(c), ArenaMatch.SKILLS[c.skill].to_lower(),
		"You have won today's. A new one comes at midnight." if won else "Win it for %d extra coins." % Daily.pay(day, Profile.daily.day, Profile.daily.row),
		"  %d days in a row." % row if row > 1 else ""])


## The chosen map, so that nobody has to know the places by name.
func _show_map(id: String = Settings.data.game.map) -> void:
	var path := "res://assets/loading/%s.webp" % id
	if _map:
		_map.queue_free()
	_map = PanelContainer.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.03, 0.036, 0.045, 0.86)
	card.set_content_margin_all(12)
	_map.add_theme_stylebox_override("panel", card)
	var wide := roundf(get_viewport_rect().size.x * 0.62 - UiKit.insets(self).x - 484)
	# Between the choices and the squad, so that it covers neither.
	_map.position = Vector2(UiKit.insets(self).x + 460, 300)
	add_child(_map)
	var rows := UiKit.column(4)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(rows)
	if ResourceLoader.exists(path):
		var view := TextureRect.new()
		view.texture = load(path)
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.custom_minimum_size = Vector2(wide, roundf(wide * 0.5625))
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(view)
	rows.add_child(UiKit.gap(4))
	rows.add_child(UiKit.text(ArenaMatch.MAPS[id].title, 28, UiKit.INK, 0.45))
	rows.add_child(UiKit.wrap(UiKit.text(ArenaMatch.MAPS[id].place, 18, UiKit.DIM), wide))


func _steps(choices: Dictionary, first: int, hosting := false) -> void:
	var rows := _col.get_children().filter(func(c): return not c.is_queued_for_deletion())
	for i in choices.size():
		var key: String = choices.keys()[i]
		var b: Button = rows[i + first]
		b.pressed.connect(func():
			var list: Array = choices[key]
			Settings.put("game", key, list[(list.find(Settings.data.game[key]) + 1) % list.size()])
			b.text = choice_text(key, Settings.data.game[key])
			if key == "map":
				_show_map()
			if key == "mode":
				var now := choices_for(Settings.data.game.mode)
				if now.keys() != choices.keys():
					_setup(hosting)
					_col.get_children().filter(func(c): return not c.is_queued_for_deletion())[now.keys().find("mode") + first].grab_focus.call_deferred()
				_say(ArenaMatch.HINTS[Settings.data.game.mode]))


## Time of day and weather for the next match. The host's choice counts for everyone in it.
func _sky(hosting: bool) -> void:
	var items := []
	for key in SKY:
		items.append([choice_text(key, Settings.data.game[key]), func(): pass])
	items.append(["Back", _setup.bind(hosting)])
	_fill(items)
	_steps(SKY, 0)
	_say("Everyone in the match sees the same sky, rain and lightning. At Normal pace a whole day lasts 24 minutes.")


func _start(hosting: bool) -> void:
	var c := ArenaMatch.checked(Settings.data.game)
	c.seed = randi() & 0x7fffffff
	Net.config = c
	if hosting and Net.host() != OK:
		_say("Could not open a game on this device. Another copy may already be hosting.")
		return
	Game.start_match(c)


## Straight in, on the map and under the sky chosen for matches.
func _practice() -> void:
	var c := ArenaMatch.checked(Settings.data.game.merged({"mode": "practice", "arms": "all"}, true))
	c.seed = randi() & 0x7fffffff
	Net.config = c
	Game.start_match(c)


func _join() -> void:
	Net.listen(true)
	_games()


func _games() -> void:
	var items := []
	for a in Net.found:
		var f: Dictionary = Net.found[a]
		items.append(["%s's match     %s   %d playing" % [f.name, ArenaMatch.MAPS.get(f.map, {"title": "?"}).title, f.players], _connect.bind(a)])
	items.append(["Join the address below", func(): _connect(_address.text)])
	items.append(["Back", _root])
	_fill(items)
	_address = _field("Host address, such as 192.168.1.20 or name:5000", str(Settings.data.game.address))
	_say("Looking for matches on this network. You can also type the host's address.")


func _connect(a: String) -> void:
	a = a.strip_edges()
	if a.is_empty():
		_say("Type the host's address first. It is shown on the host's screen.")
		return
	Settings.put("game", "address", a)
	if Net.join(a) != OK:
		_say("That address does not look right.")
		return
	_say("Connecting to %s" % a)


func _field(hint: String, value: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.text = value
	e.max_length = 64
	e.custom_minimum_size = Vector2(420, 52)
	e.add_theme_font_size_override("font_size", 22)
	_col.add_child(e)
	return e


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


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
		if is_inside_tree() and p is LockerPanel:
			_root()
		elif is_inside_tree() and is_instance_valid(_focus):
			_focus.grab_focus())
