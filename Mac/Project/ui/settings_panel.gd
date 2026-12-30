class_name SettingsPanel
extends PanelBase
## Graphics, audio, controls and game settings. Every row works with mouse, keyboard, pad and touch.

var _tab := "Graphics"
var _tabs: HBoxContainer
var _waiting := ""
var _waiting_pad := false
var _wait_button: Button


func _init() -> void:
	heading = "Settings"


func build_head(v: VBoxContainer) -> void:
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 14)
	v.add_child(_tabs)
	for t in ["Graphics", "Audio", "Controls", "Game"]:
		_tabs.add_child(UiKit.button(t, _switch.bind(t), 22))


func _switch(t: String) -> void:
	_tab = t
	build()


func build() -> void:
	for c in body.get_children():
		c.queue_free()
	for b in _tabs.get_children():
		b.modulate = Color.WHITE if b.text == _tab else Color(1, 1, 1, 0.55)
	call("_build_" + _tab.to_lower())


func _row(name: String, control: Control, note := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.custom_minimum_size.y = 50
	var l := UiKit.text(name, 21)
	l.custom_minimum_size.x = 330
	h.add_child(l)
	control.custom_minimum_size.x = 340
	h.add_child(control)
	if note:
		var n := UiKit.text(note, 16, UiKit.DIM)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.size_flags_vertical = Control.SIZE_FILL
		h.add_child(n)
	body.add_child(h)


func _cycle(name: String, section: String, key: String, options: Array, note := "") -> void:
	var b := UiKit.button("", func(): pass, 21)
	var show := func():
		for o in options:
			if (o[0] is String) == (Settings.data[section][key] is String) and o[0] == Settings.data[section][key]:
				b.text = o[1]
				return
		b.text = str(Settings.data[section][key])
	var turn := func(by: int):
		var i := 0
		for j in options.size():
			if options[j][0] == Settings.data[section][key]:
				i = j
		Settings.put(section, key, options[posmod(i + by, options.size())][0])
		show.call()
	b.pressed.connect(turn.bind(1))
	b.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_left"):
			turn.call(-1)
			b.accept_event()
		elif e.is_action_pressed("ui_right"):
			turn.call(1)
			b.accept_event())
	show.call()
	_row(name, b, note)


func _toggle(name: String, section: String, key: String, note := "") -> void:
	_cycle(name, section, key, [[false, "Off"], [true, "On"]], note)


func _slider(name: String, section: String, key: String, lo: float, hi: float, step: float, format: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Settings.data[section][key]
	s.custom_minimum_size = Vector2(250, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(1, 1, 1, 0.18)
	groove.content_margin_top = 2
	groove.content_margin_bottom = 2
	var filled := groove.duplicate()
	filled.bg_color = UiKit.AMBER
	s.add_theme_stylebox_override("slider", groove)
	s.add_theme_stylebox_override("grabber_area", filled)
	s.add_theme_stylebox_override("grabber_area_highlight", filled)
	var l := UiKit.text(format.call(s.value), 19, UiKit.DIM)
	s.focus_entered.connect(func(): l.add_theme_color_override("font_color", UiKit.AMBER))
	s.focus_exited.connect(func(): l.add_theme_color_override("font_color", UiKit.DIM))
	s.value_changed.connect(func(v: float):
		Settings.put(section, key, v)
		l.text = format.call(v))
	h.add_child(s)
	h.add_child(l)
	_row(name, h)


func _build_graphics() -> void:
	var presets := [["auto", "Automatic"]]
	for p: String in Settings.offered():
		presets.append([p, Settings.PRESET_NAMES[p]])
	_cycle("Quality preset", "graphics", "preset", presets, "Recommended here: %s" % Settings.PRESET_NAMES[Settings.recommended()])
	_cycle("Resolution scale", "graphics", "scale", [[0.0, "From preset"], [0.25, "25%"], [0.35, "35%"], [0.5, "50%"], [0.6, "60%"], [0.75, "75%"], [0.85, "85%"], [1.0, "100%"]], "Lower is faster. Text and menus stay sharp.")
	_cycle("Adaptive resolution", "graphics", "adaptive", [[-1, "From preset"], [0, "Off"], [1, "On"]], "Lowers resolution when a device is hot or falling behind.")
	_cycle("Frame rate limit", "graphics", "fps_cap", [[-1, "From preset"], [30, "30"], [60, "60"], [90, "90"], [120, "120"], [0, "Unlimited"]])
	_toggle("Vertical sync", "graphics", "vsync")
	if not OS.has_feature("mobile"):
		_toggle("Full screen", "graphics", "fullscreen")
	_slider("Field of view", "graphics", "view", 50, 85, 1, func(v): return "%d" % v)
	_slider("Brightness", "graphics", "brightness", 0.6, 1.8, 0.05, func(v): return "%d%%" % roundi(v * 100))
	var looks := []
	for i in Settings.LOOKS.size():
		looks.append([i, Settings.LOOKS[i][0]])
	_cycle("Colour look", "graphics", "look", looks)
	_toggle("Show frame rate and memory", "graphics", "show_fps")
	body.add_child(UiKit.gap(12))
	body.add_child(UiKit.text("Single effects", 24, UiKit.AMBER, 0.2))
	var rd: bool = Settings.hardware.get("has_rd", false)
	var full: bool = Settings.hardware.method == "forward_plus"
	var on_off := [[-1, "From preset"], [0, "Off"], [1, "On"]]
	var ups := [[-1, "From preset"]]
	for i in Settings.upscalers():
		ups.append([i, Settings.UPSCALER_NAMES[i]])
	if ups.size() > 2:
		_cycle("Upscaling", "graphics", "fx_upscaler", ups, "How a picture drawn below full resolution is enlarged.")
	_cycle("Textures", "graphics", "fx_textures", [[-1, "From preset"], [0, "Standard (1K)"], [2, "Sharp (2K)"], [1, "High resolution (up to 4K)"]], "High resolution needs about 0.3 GB more graphics memory. Leave it on Standard with 8 GB of memory.")
	_cycle("Surface detail", "graphics", "fx_surface", [[-1, "From preset"], [0, "Low"], [1, "Medium"], [2, "High"]], "Fine grain and depth on walls and floors.")
	_cycle("Shadows", "graphics", "fx_shadows", [[-1, "From preset"], [0, "Lowest"], [1, "Low"], [2, "Medium"], [3, "High"], [4, "Highest"]])
	var aa := [[-1, "From preset"], [0, "Off"], [2, "MSAA 2x"], [3, "MSAA 4x"]]
	if rd:
		aa.insert(2, [1, "FXAA (fastest)"])
		aa.insert(3, [5, "SMAA"])
	if full:
		aa.append([4, "TAA"])
	_cycle("Antialiasing", "graphics", "fx_aa", aa)
	_cycle("Reflections", "graphics", "fx_reflections", [[-1, "From preset"], [0, "Off"], [1, "Rooms"]] + ([[2, "Rooms and screen"]] if full else []))
	_cycle("Weather particles", "graphics", "fx_weather", [[-1, "From preset"], [0, "Few"], [1, "Some"], [2, "Many"]], "Rain and snow hide the same at every setting.")
	_cycle("Clouds", "graphics", "fx_clouds", [[-1, "From preset"], [0, "Flat"], [1, "Shaded"], [2, "Deep"], [3, "Deepest"]])
	_cycle("Water", "graphics", "fx_water", [[-1, "From preset"], [0, "Simple"], [1, "Mirrored"]])
	_cycle("Light shafts", "graphics", "fx_shafts", [[-1, "From preset"], [0, "Off"], [1, "Light"], [2, "Full"]])
	_cycle("Grass", "graphics", "fx_grass", [[-1, "From preset"], [0, "Off"], [1, "Sparse"], [2, "Medium"], [3, "Dense"]], "Grass is ankle high and never hides anyone.")
	_cycle("Bloom", "graphics", "fx_bloom", on_off)
	if full:
		_cycle("Ambient occlusion", "graphics", "fx_ao", on_off)
		_cycle("Bounced light", "graphics", "fx_gi", [[-1, "From preset"], [0, "Baked only"], [1, "Screen"], [2, "Real time"]], "Real time needs a strong graphics card.")
		_cycle("Volumetric haze", "graphics", "fx_haze", on_off)
	if rd:
		_cycle("Depth of field", "graphics", "fx_dof", on_off, "Only in the menu and after you are taken down.")
	_cycle("Motion blur", "graphics", "fx_motion_blur", on_off)
	_cycle("Sharpening", "graphics", "fx_sharpen", [[-1, "From preset"], [0, "Off"], [1, "Light"], [2, "Strong"]])
	_cycle("Film grain", "graphics", "fx_grain", on_off)
	var hw := Settings.hardware
	body.add_child(UiKit.gap(8))
	body.add_child(UiKit.text("%s, %s, %d cores, %.0f GB, %s" % [hw.gpu, hw.cpu, hw.cores, hw.memory_mb / 1024.0, hw.method], 16, UiKit.DIM))
	if not OS.has_feature("mobile"):
		var safe: bool = hw.method == "gl_compatibility"
		var b := UiKit.button("Restart with standard renderer" if safe else "Restart in safe mode", func():
			Game.restart_with(PackedStringArray() if safe else PackedStringArray(["--rendering-method", "gl_compatibility", "--", "--safe-mode"])), 21)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(b)


func _build_audio() -> void:
	for k in [["Master", "master"], ["Music", "music"], ["Effects", "effects"], ["Ambience", "ambience"], ["Interface", "interface"]]:
		_slider(k[0], "audio", k[1], 0, 1, 0.05, func(v): return "%d%%" % roundi(v * 100))
	_toggle("Subtitles", "audio", "subtitles", "Radio is text only, so turning this off hides the story.")


func _build_controls() -> void:
	var pct := func(v): return "%d%%" % roundi(v * 100)
	if not OS.has_feature("mobile"):
		_cycle("Mouse look", "controls", "mouse_mode", [["auto", "Automatic"], ["captured", "Captured"], ["absolute", "Virtual machine"]], "Choose Virtual machine if the view spins or will not turn in a VM or remote desktop.")
		_slider("Mouse and arrow-key speed", "controls", "sensitivity", 0, 1, 0.02, pct)
	_slider("Controller look speed", "controls", "pad_sensitivity", 0, 1, 0.02, pct)
	if Settings.is_touch():
		_slider("Touch look speed", "controls", "touch_sensitivity", 0, 1, 0.02, pct)
		_slider("Touch button size", "controls", "touch_scale", 0.75, 1.4, 0.05, pct)
	_toggle("Invert vertical look", "controls", "invert_y")
	_toggle("Toggle sprint", "controls", "toggle_sprint")
	_toggle("Toggle crouch", "controls", "toggle_crouch")
	_toggle("Toggle aim", "controls", "toggle_aim", "Press once to aim and again to stop, instead of holding.")
	_toggle("Aiming help", "controls", "aim_help", "For touch and controllers only. The view slows over an enemy you can see and gently keeps up with them.")
	_slider("Look speed while aiming", "controls", "aim_sensitivity", 0.1, 1, 0.02, pct)
	_toggle("Head movement", "controls", "head_bob")
	_toggle("Vibration", "controls", "vibration")
	body.add_child(UiKit.gap(12))
	body.add_child(UiKit.text("Crosshair", 24, UiKit.AMBER, 0.2))
	_cycle("Crosshair shape", "game", "cross_style", [[0, "Cross and dot"], [1, "Cross"], [2, "Dot"], [3, "Circle and dot"], [4, "None"]], "It turns red over an enemy. Aiming shows the gun's own sight instead.")
	_cycle("Crosshair colour", "game", "cross_color", [[0, "White"], [1, "Green"], [2, "Cyan"], [3, "Yellow"], [4, "Pink"]])
	_slider("Crosshair size", "game", "cross_size", 0.5, 2.0, 0.1, pct)
	_toggle("Crosshair shows spread", "game", "cross_moves", "It opens when you move, jump or keep firing.")
	body.add_child(UiKit.gap(12))
	body.add_child(UiKit.text("Controller", 24, UiKit.AMBER, 0.2))
	for a in Settings.pad_actions():
		var pb := UiKit.button(Settings.pad_text(Settings.pad_binding(a)), func(): pass, 21)
		pb.set_meta("pad_action", a)
		pb.pressed.connect(func():
			_waiting_pad = true
			_wait_button = pb
			pb.text = "Press a button or trigger"
			# The press that chose this row must not also become the binding.
			await get_tree().create_timer(0.25).timeout
			_waiting = a)
		_row(Settings.ACTION_NAMES[a], pb, "If the button is taken, the two actions swap." if a == "jump" else "")
	if OS.has_feature("mobile"):
		_reset_row()
		return
	body.add_child(UiKit.gap(12))
	body.add_child(UiKit.text("Key bindings", 24, UiKit.AMBER, 0.2))
	Settings.last_device = "keys"
	for a in Settings.ACTIONS:
		var b := UiKit.button(Settings.binding_text(a), func(): pass, 21)
		b.pressed.connect(func():
			_waiting = a
			_waiting_pad = false
			_wait_button = b
			b.text = "Press a key or mouse button")
		_row(Settings.ACTION_NAMES[a], b)
	_reset_row()


func _reset_row() -> void:
	var r := UiKit.button("Reset bindings", func():
		Settings.reset_bindings()
		build(), 21)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(r)


func _build_game() -> void:
	var e := LineEdit.new()
	e.text = Net.player_name()
	e.max_length = 16
	e.add_theme_font_size_override("font_size", 21)
	e.text_changed.connect(func(t: String):
		Settings.data.game.name = Net.clean_name(t)
		Settings.save_file())
	_row("Your name", e, "Shown to other people in a match.")
	_toggle("Tips", "game", "tips", "Short tips in your first matches. Each one shows once.")
	_toggle("Radar", "game", "radar", "A small map of the ground around you. Enemies show when they fire.")
	_toggle("Chat", "game", "chat", "Messages from other people in a match.")
	_cycle("Bots", "game", "skill", [[0, ArenaMatch.SKILLS[0]], [1, ArenaMatch.SKILLS[1]], [2, ArenaMatch.SKILLS[2]], [3, ArenaMatch.SKILLS[3]]], "How fast and how well bots shoot. Applies from the next match.")


func _input(event: InputEvent) -> void:
	if _waiting and _waiting_pad:
		_take_pad(event)
		return
	if _waiting == "" or not event.is_pressed() or event is InputEventJoypadButton or event is InputEventScreenTouch:
		return
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if not (event is InputEventKey and event.physical_keycode == KEY_ESCAPE):
			Settings.rebind(_waiting, event)
		_wait_button.text = Settings.binding_text(_waiting)
		_waiting = ""


func _take_pad(event: InputEvent) -> void:
	var stop: bool = (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if event is InputEventJoypadButton and not event.pressed:
		return
	if not stop and not Settings.rebind_pad(_waiting, event):
		return
	get_viewport().set_input_as_handled()
	_waiting = ""
	_waiting_pad = false
	for b in body.find_children("*", "Button", true, false):
		if b.has_meta("pad_action"):
			b.text = Settings.pad_text(Settings.pad_binding(b.get_meta("pad_action")))
