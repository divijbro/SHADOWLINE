class_name ChatBox
extends Control
## Match chat: recent messages on the left, and a line to type in. Enter opens it and sends.

const SHOWN := 7
const FADE := 9.0
## Ready to send with one key or one tap. The first also calls the closest bots of the team over.
const QUICK: Array[String] = ["Need help here", "On my way", "Thanks", "Nice shot", "Good game", "One more match?"]
var level: Level
var muted := {}  # names in lower case. Lasts until the game closes
var _lines: Array = []  # [name, text, color, seconds]
var _entry: LineEdit
var _button: Button
var _quick: GridContainer
var _card: PanelContainer


func _ready() -> void:
	UiKit.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	_entry = LineEdit.new()
	_entry.max_length = Net.CHAT_LENGTH
	_entry.placeholder_text = "Message everyone, or /mute a name"
	_entry.add_theme_font_size_override("font_size", 20)
	_entry.visible = false
	_entry.context_menu_enabled = false
	_entry.text_submitted.connect(_send)
	add_child(_entry)
	_button = UiKit.button("Chat", open, 20)
	add_child(_button)
	_quick = GridContainer.new()
	_quick.columns = 2
	_quick.add_theme_constant_override("h_separation", 22)
	_card = PanelContainer.new()
	_card.visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.012, 0.016, 0.022, 0.72)
	back.set_content_margin_all(12)
	back.content_margin_left = 18
	_card.add_theme_stylebox_override("panel", back)
	_card.add_child(_quick)
	add_child(_card)
	Net.chatted.connect(func(who: String, text: String, tone: Color):
		if not muted.has(who.to_lower()):
			add_line(who, text, tone))


func bind(l: Level) -> void:
	level = l
	_lines.clear()
	close()


func typing() -> bool:
	return _entry.visible


func open() -> void:
	if not Settings.data.game.chat or not is_instance_valid(level) or not is_instance_valid(level.player):
		return
	_entry.visible = true
	_entry.text = ""
	_entry.grab_focus()
	level.player.controls_on = false
	_offer()


func close() -> void:
	if _entry == null or not _entry.visible:
		return
	_entry.release_focus()
	_entry.visible = false
	_card.visible = false
	if is_instance_valid(level) and is_instance_valid(level.player):
		level.player.controls_on = Game.mode == Game.Mode.PLAYING


## The phrases. By touch they are buttons, and the keyboard comes up only when the line itself is tapped.
func _offer() -> void:
	for c in _quick.get_children():
		_quick.remove_child(c)
		c.queue_free()
	var touch := Settings.is_touch()
	for i in QUICK.size():
		var b := UiKit.button(QUICK[i] if touch else "%d   %s" % [i + 1, QUICK[i]], quick.bind(i), 20 if touch else 17)
		b.custom_minimum_size.y = 46 if touch else 26
		b.mouse_filter = MOUSE_FILTER_STOP if touch else MOUSE_FILTER_IGNORE
		b.focus_mode = FOCUS_ALL if touch else FOCUS_NONE
		_quick.add_child(b)
	if touch:
		_quick.add_child(UiKit.button("Close", close, 20))
	_card.reset_size()
	_card.visible = true


func quick(i: int) -> void:
	var m := level.arena if is_instance_valid(level) else null
	if i == 0 and m:
		m.call_over()
	_send(QUICK[i])


func _send(text: String) -> void:
	if not _command(text.strip_edges()):
		Net.say(text)
	close()


## Hides or shows what somebody writes, for buttons.
func mute(who: String, on: bool) -> void:
	if on:
		muted[who.to_lower()] = true
	else:
		muted.erase(who.to_lower())


## "/mute Name" hides what that person writes, on this device only. "/unmute Name" shows it again.
func _command(text: String) -> bool:
	var word := text.get_slice(" ", 0).to_lower()
	if word not in ["/mute", "/unmute"]:
		return false
	var who := text.substr(word.length()).strip_edges()
	var here := level.arena.roster.values().filter(func(r): return not r.bot and str(r.name).to_lower() == who.to_lower()) if is_instance_valid(level) and level.arena else []
	if word == "/unmute":
		add_line("Chat", "You will see %s again" % who if muted.erase(who.to_lower()) else "Nobody called %s is muted" % who, UiKit.AMBER)
	elif here:
		muted[who.to_lower()] = true
		add_line("Chat", "%s is muted. Type /unmute %s to undo it" % [here[0].name, here[0].name], UiKit.AMBER)
	else:
		add_line("Chat", "Type /mute and the name of someone in this match", UiKit.AMBER)
	return true


func add_line(who: String, text: String, tone: Color) -> void:
	if not Settings.data.game.chat:
		return
	_lines.append([who, text, tone, FADE])
	if _lines.size() > 40:
		_lines.pop_front()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or modulate.a < 0.5:
		return
	if typing():
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and _entry.text == "" and event.unicode >= 49 and event.unicode < 49 + QUICK.size():
			quick(event.unicode - 49)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("chat") and not event.is_echo() and Game.mode == Game.Mode.PLAYING:
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	for l in _lines:
		l[3] -= delta
	if typing():
		if Game.mode != Game.Mode.PLAYING:
			close()
		elif is_instance_valid(level) and is_instance_valid(level.player):
			# Coming back into the match hands control back, so hold it until the message is done.
			level.player.controls_on = false
	var ins := UiKit.insets(self)
	ins.x += _shift()
	var w := minf(size.x * 0.40, 560.0)
	_entry.position = Vector2(ins.x, _base())
	_entry.size = Vector2(w, 40)
	_card.visible = typing() and _entry.text == ""
	# Beside the line, over the lower middle, where neither health nor ammunition is.
	_card.position = Vector2(ins.x, _base() + 48.0) if Settings.is_touch() else Vector2(ins.x + w + 12.0, _base() - 34.0)
	_button.visible = Settings.is_touch() and Settings.data.game.chat and not typing()
	_button.position = Vector2(size.x * 0.5 + 250.0, ins.y - 6.0)
	queue_redraw()


## The typing line sits above the health bar, or in the upper half where an on-screen keyboard leaves room.
func _base() -> float:
	return size.y * (0.40 if Settings.is_touch() else 0.72)


## On a touch screen the gun list shows on the left, so chat starts beside it.
func _shift() -> float:
	return 375.0 if Settings.is_touch() else 0.0


func _draw() -> void:
	if not Settings.data.game.chat:
		return
	var ins := UiKit.insets(self)
	ins.x += _shift()
	var y := _base() - 14.0
	var f := UiKit.font(0.2)
	var n := 0
	for i in range(_lines.size() - 1, -1, -1):
		var l: Array = _lines[i]
		var a := 1.0 if typing() else clampf(l[3], 0.0, 1.0)
		if a <= 0.0 or n >= SHOWN:
			break
		var wide: float = f.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0
		ArenaHud.put(self, Vector2(ins.x, y), l[0], 18, Color(l[2], a))
		ArenaHud.put(self, Vector2(ins.x + wide, y), l[1], 18, Color(UiKit.INK, a), HORIZONTAL_ALIGNMENT_LEFT, minf(size.x * 0.5, 760.0))
		y -= 27.0
		n += 1
