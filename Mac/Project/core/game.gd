extends Node
## Application flow: menu, async level loading, pause, failure, debrief and ending.

enum Mode { BOOT, MENU, LOADING, PLAYING, PAUSED, DOWN, DEBRIEF, ENDING, PHOTO }

const MENU_SCENE := "res://levels/arena_town.tscn"
var mode := Mode.BOOT
var level: Level
var mission: Dictionary = {}
var load_seconds := 0.0
var _host: Node
var _ui: CanvasLayer
var _top: CanvasLayer
var _hud: Hud
var _touch: TouchControls
var _screen: Control
var _fade: ColorRect
var _post: ColorRect
var _chat: ChatBox
var _last_view := Vector3.ZERO
var _hurt := 0.0
var _menu_time := 0.0
var _busy := false
var _note: Label
var _toast: Label
var _toasts: Array = []
var last_grade: Dictionary = {}
var message := ""
var _arena_hud: ArenaHud
var _prepared := ConfigFile.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.player_down.connect(_on_down)
	Events.mission_completed.connect(_on_complete)
	Events.settings_changed.connect(_refresh_mouse)
	Profile.unlocked.connect(_on_unlocked)
	Input.joy_connection_changed.connect(func(_id: int, on: bool):
		if not on and mode == Mode.PLAYING and Settings.last_device == "pad":
			pause())


## How far the picture slid since the last frame, for motion blur. Half a frame of exposure, limited.
func _camera_motion(delta: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or mode != Mode.PLAYING or not Settings.active.motion_blur:
		_last_view = Vector3.ZERO
		return Vector2.ZERO
	var ahead := -cam.global_basis.z
	var out := Vector2.ZERO
	if _last_view != Vector3.ZERO and _last_view.dot(ahead) > 0.8:
		var local := cam.global_basis.inverse() * _last_view
		out = Vector2(-local.x, local.y) / tan(deg_to_rad(cam.fov * 0.5)) * 0.25
	_last_view = ahead
	return (out * clampf(0.016 / maxf(delta, 0.001), 0.25, 1.0)).limit_length(0.03)


func boot(host: Node) -> void:
	_host = host
	var pl := CanvasLayer.new()
	pl.layer = 1
	host.add_child(pl)
	_post = ColorRect.new()
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://assets/shaders/post.gdshader")
	_post.material = pm
	pl.add_child(_post)
	_ui = CanvasLayer.new()
	_ui.layer = 10
	host.add_child(_ui)
	_top = CanvasLayer.new()
	_top.layer = 20
	host.add_child(_top)
	_fade = ColorRect.new()
	_fade.color = Color(0.012, 0.015, 0.02, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_fade)
	_note = UiKit.text("Preparing graphics for this device.\nThis happens once and can take a minute.", 24, UiKit.INK)
	_note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.visible = false
	_top.add_child(_note)
	_toast = UiKit.shadowed(UiKit.text("", 20, UiKit.AMBER, 0.2))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.offset_top = 64.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	_top.add_child(_toast)
	_hud = Hud.new()
	_hud.visible = false
	_ui.add_child(_hud)
	_arena_hud = ArenaHud.new()
	_arena_hud.visible = false
	_ui.add_child(_arena_hud)
	_chat = ChatBox.new()
	_chat.visible = false
	_ui.add_child(_chat)
	_touch = TouchControls.new()
	_touch.visible = false
	_ui.add_child(_touch)
	get_window().content_scale_factor = float(Settings.platform_profile.get("ui", {}).get("scale", 1.0))
	if Settings.args.has("tool"):
		var script: GDScript = load("res://tests/%s.gd" % Settings.args.tool)
		if script == null or not script.can_instantiate():
			push_error("Tool script failed to load: " + str(Settings.args.tool))
			get_tree().quit(1)
			return
		host.add_child(script.new())
	elif Settings.args.has("mission"):
		SaveGame.path = "user://direct.save"
		SaveGame.begin()
		start_mission(int(Settings.args.mission) - 1)
	else:
		to_menu()


# --- transitions ---------------------------------------------------------------------------

func fade(to: float, seconds := 0.45) -> void:
	var t := create_tween()
	t.tween_property(_fade, "color:a", to, seconds).set_trans(Tween.TRANS_SINE)
	await t.finished


## The first time a scene is drawn on a device, its driver compiles shaders, which can freeze the
## picture for many seconds. Say so on screen before it starts, once per scene, preset and renderer.
func _announce_first_draw(scene: String) -> String:
	var key := "%s %s %s" % [scene.get_file().get_basename(), Settings.active_name, Settings.hardware.method]
	if _prepared.get_sections().is_empty():
		_prepared.load("user://prepared.cfg")
	if _prepared.get_value(ProjectSettings.get_setting("application/config/version"), key, false):
		return ""
	_note.visible = true
	for f in 3:
		await get_tree().process_frame
	return key


func _settle(key: String) -> void:
	for f in 6:
		await get_tree().process_frame
	_note.visible = false
	if key:
		_prepared.set_value(ProjectSettings.get_setting("application/config/version"), key, true)
		if not Settings.args.has("tool"):
			_prepared.save("user://prepared.cfg")


func show_screen(s: Control) -> void:
	clear_screen()
	_screen = s
	# Menus must take clicks and keys while the match behind them is paused.
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(s)
	s.modulate.a = 0.0
	create_tween().tween_property(s, "modulate:a", 1.0, 0.25)


func clear_screen() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null


func _load(path: String) -> PackedScene:
	var began := Time.get_ticks_msec()
	# The headless renderer's storage is not thread-safe, so tests load on the main thread.
	if DisplayServer.get_name() == "headless":
		return load(path)
	ResourceLoader.load_threaded_request(path, "", false)
	var progress := []
	while ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if _screen is LoadingScreen:
			_screen.progress = progress[0]
		await get_tree().process_frame
	var out: PackedScene = ResourceLoader.load_threaded_get(path)
	load_seconds = (Time.get_ticks_msec() - began) / 1000.0
	return out


func _swap(scene: PackedScene) -> void:
	if is_instance_valid(level):
		level.queue_free()
		await get_tree().process_frame
	level = scene.instantiate()
	_host.add_child(level)


func to_menu() -> void:
	if _busy:
		return
	_busy = true
	Settings.hold()
	mode = Mode.LOADING
	get_tree().paused = false
	await fade(1.0)
	_hud.visible = false
	_arena_hud.visible = false
	Net.after = {}
	Net.leave()
	_touch.visible = false
	clear_screen()
	var first := await _announce_first_draw(MENU_SCENE)
	var s: PackedScene = await _load(MENU_SCENE)
	await _swap(s)
	level.show_off()
	var cam := Camera3D.new()
	cam.name = "MenuCamera"
	cam.far = 420.0
	cam.fov = 52.0
	level.add_child(cam)
	cam.make_current()
	_menu_time = 0.0
	mode = Mode.MENU
	_process(0.0)
	await _settle(first)
	Settings.settle()
	show_screen(MainMenu.new())
	_busy = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await fade(0.0, 1.0)


func new_game() -> void:
	SaveGame.begin()
	start_mission(0)


## `run` in memory carries the count of times down past a reload; everything else comes from the save.
func continue_game() -> void:
	var i := int(SaveGame.state.mission)
	var c: Dictionary = SaveGame.state.checkpoint
	await start_mission(i, c if c.get("mission", "") == Campaign.by_index(i).id else {})


func start_mission(i: int, checkpoint: Dictionary = {}) -> void:
	if _busy:
		return
	SaveGame.state.mission = i
	SaveGame.state.unlocked = maxi(int(SaveGame.state.unlocked), i)
	if checkpoint.is_empty():
		SaveGame.state.run = {"time": 0.0, "spotted": 0, "downs": 0, "disabled": 0}
	await _launch(Campaign.by_index(i), checkpoint)


## The Long Night uses the campaign's upgrades but never writes to its save.
func start_survival() -> void:
	if _busy:
		return
	SaveGame.read()
	SaveGame.state.run = {}
	await _launch(Campaign.SURVIVAL, {})


func busy() -> bool:
	return _busy


func in_match() -> bool:
	return is_instance_valid(level) and level.arena != null


## Loads a map and starts a match. With bots alone, on a host, and on every connected player's device.
func start_match(config: Dictionary) -> void:
	if _busy:
		return
	var c := ArenaMatch.checked(config)
	var map: Dictionary = ArenaMatch.MAPS[c.map]
	await _launch({"id": c.map, "arena": c, "title": map.title, "place": map.place, "scene": "res://levels/%s.tscn" % c.map,
		"brief": ArenaMatch.brief(c)}, {})


## The host has gone and somebody else is taking over: a screen to wait on.
func look_for_host(who: String) -> void:
	mode = Mode.LOADING
	get_tree().paused = false
	_hud.visible = false
	_arena_hud.visible = false
	_touch.visible = false
	var ls := LoadingScreen.new()
	ls.mission = mission.merged({"brief": "The host left. The match goes on with %s as host." % who}, true)
	show_screen(ls)


func match_over() -> void:
	if mode not in [Mode.PLAYING, Mode.PAUSED, Mode.LOADING]:
		return
	mode = Mode.DEBRIEF
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play("checkpoint", 0.0)
	var star := level.arena.star()
	if star and (not Settings.args.has("tool") or Settings.args.has("star")):
		show_star(star)
	else:
		show_screen(MatchScreen.new())


## Tool runs go straight to the results, unless they ask with --star.
func show_star(uid: int) -> void:
	_arena_hud.visible = false
	_touch.visible = false
	level.add_child(StarTurn.new(level.arena, uid))
	show_screen(StarScreen.new(level.arena, uid))


func surviving() -> bool:
	return mission.get("survival", false)


func _launch(m: Dictionary, checkpoint: Dictionary) -> void:
	# A second click on a menu button must not start a second load.
	if _busy:
		return
	_busy = true
	Settings.hold()
	mode = Mode.LOADING
	get_tree().paused = false
	await fade(1.0)
	_hud.visible = false
	_arena_hud.visible = false
	_touch.visible = false
	mission = m
	var ls := LoadingScreen.new()
	ls.mission = mission
	show_screen(ls)
	await fade(0.0, 0.3)
	var shown := Time.get_ticks_msec()
	var s: PackedScene = await _load(mission.scene)
	ls.progress = 1.0
	# Leave the briefing up long enough to read, unless this is a retry or a tool run.
	if checkpoint.is_empty() and not Settings.args.has("mission") and not Settings.args.has("tool"):
		while Time.get_ticks_msec() - shown < (1500 if m.has("arena") else 5000) and not ls.skipped:
			await get_tree().process_frame
	await fade(1.0, 0.35)
	var first := await _announce_first_draw(mission.scene)
	await _swap(s)
	if m.has("arena"):
		level.start_match(m.arena)
	else:
		level.start(mission, checkpoint)
	level.player.cam.make_current()
	clear_screen()
	_hurt = 0.0
	if in_match():
		_arena_hud.bind(level)
		_chat.bind(level)
		_arena_hud.visible = true
	else:
		_hud.bind(level)
		_hud.visible = true
	_touch.bind(level.player)
	mode = Mode.PLAYING
	_busy = false
	# Let shaders and shadow maps settle behind the fade.
	await _settle(first)
	if mode != Mode.PLAYING:
		return
	Settings.settle()
	level.player.grab_mouse()
	if not in_match():
		_hud.title(mission.title, mission.place)
	await fade(0.0, 0.9)


func pause() -> void:
	if mode != Mode.PLAYING:
		return
	mode = Mode.PAUSED
	# A shared match carries on for everyone else.
	get_tree().paused = not Net.online
	level.player.controls_on = false
	_touch.release_all()
	_touch.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_screen(PauseMenu.new())


func photo() -> void:
	if mode != Mode.PAUSED:
		return
	mode = Mode.PHOTO
	show_screen(PhotoMode.new())
	if not Settings.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Settings.uses_absolute_mouse() else Input.MOUSE_MODE_CAPTURED


func leave_photo() -> void:
	if mode != Mode.PHOTO:
		return
	mode = Mode.PAUSED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_screen(PauseMenu.new())


func _on_unlocked(id: String) -> void:
	_toasts.append(Profile.ACHIEVEMENTS[id][0])
	if _toasts.size() == 1:
		_show_toasts()


func _show_toasts() -> void:
	while _toasts:
		_toast.text = "Achievement: " + _toasts[0]
		var t := create_tween()
		t.tween_property(_toast, "modulate:a", 1.0, 0.3)
		t.tween_interval(2.6)
		t.tween_property(_toast, "modulate:a", 0.0, 0.6)
		await t.finished
		_toasts.pop_front()


func resume() -> void:
	if mode != Mode.PAUSED:
		return
	clear_screen()
	get_tree().paused = false
	mode = Mode.PLAYING
	Settings.settle()
	level.player.controls_on = not (in_match() and level.player.dead)
	level.player.grab_mouse()


func retry() -> void:
	if surviving():
		await start_survival()
		return
	var i := int(SaveGame.state.mission)
	var downs := int(SaveGame.state.run.get("downs", 0))
	SaveGame.read()
	SaveGame.state.run.downs = maxi(int(SaveGame.state.run.get("downs", 0)), downs)
	if int(SaveGame.state.mission) == i:
		await continue_game()
	else:
		await start_mission(i)


func _on_down() -> void:
	if mode != Mode.PLAYING:
		return
	mode = Mode.DOWN
	SaveGame.state.stats.downs = int(SaveGame.state.stats.downs) + 1
	var downs: int = SaveGame.state.stats.downs
	await get_tree().create_timer(1.6).timeout
	if mode != Mode.DOWN:
		return
	if surviving():
		_end_survival()
		return
	var tally: int = int(SaveGame.state.run.get("downs", 0))
	SaveGame.read()
	SaveGame.state.stats.downs = downs
	SaveGame.state.run.downs = tally
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_screen(DownScreen.new())


func _end_survival() -> void:
	var d := level.director as SurvivalDirector
	var s := SurvivalScreen.new()
	s.wave = d.wave
	s.kills = d.kills
	s.score = d.score
	s.record = Profile.finish_survival(d.wave, d.score)
	SaveGame.read()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_screen(s)


func _on_complete(id: String) -> void:
	if mode != Mode.PLAYING:
		return
	mode = Mode.DEBRIEF
	level.player.controls_on = false
	level.player.invulnerable = true
	var i := int(SaveGame.state.mission)
	if id not in SaveGame.state.completed:
		SaveGame.state.completed.append(id)
		SaveGame.state.points = int(SaveGame.state.points) + 2
	SaveGame.state.checkpoint = {}
	last_grade = Profile.finish_mission(mission, SaveGame.state.run)
	if SaveGame.state.found.size() >= 5:
		Profile.unlock("collector")
	var last := i >= Campaign.MISSIONS.size() - 1
	if not last:
		SaveGame.state.mission = i + 1
		SaveGame.state.unlocked = maxi(int(SaveGame.state.unlocked), i + 1)
	SaveGame.write()
	await get_tree().create_timer(6.5 if last else 1.2).timeout
	await fade(1.0, 1.2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.visible = false
	_touch.visible = false
	if last:
		mode = Mode.ENDING
		Profile.unlock("by_hand")
		Audio.music("finale")
		show_screen(EndingScreen.new())
	else:
		var d := DebriefScreen.new()
		d.mission = mission
		show_screen(d)
	fade(0.0, 0.8)


func next_mission() -> void:
	start_mission(int(SaveGame.state.mission))


func quit() -> void:
	await fade(1.0)
	get_tree().quit()


func restart_with(extra: PackedStringArray) -> void:
	OS.set_restart_on_exit(true, extra)
	get_tree().quit()


func _refresh_mouse() -> void:
	if mode == Mode.PLAYING and is_instance_valid(level) and level.player:
		level.player.grab_mouse()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and mode == Mode.PLAYING:
		if not Settings.args.has("tool") and not Settings.args.has("mission"):
			pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == Mode.PLAYING: pause()
		elif mode == Mode.PHOTO: leave_photo()
		elif mode == Mode.PAUSED: resume()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if mode == Mode.PLAYING:
			pause()
		elif mode == Mode.PHOTO:
			leave_photo()
		elif mode == Mode.PAUSED and not (_screen and _screen.has_method("back") and _screen.back()):
			resume()


func _process(delta: float) -> void:
	if mode == Mode.PLAYING:
		SaveGame.state.stats.time = float(SaveGame.state.stats.time) + delta
	if mode == Mode.MENU and is_instance_valid(level):
		_menu_time += delta
		var cam: Camera3D = level.get_node_or_null("MenuCamera")
		if cam:
			var a := _menu_time * 0.05
			cam.global_position = Vector3(-9.4 + sin(a) * 0.35, 2.5 + sin(a * 0.7) * 0.12, 16.4 - cos(a * 0.6) * 0.3)
			cam.look_at(Vector3(-7.6, 3.2, 6.0))
	if _host == null:
		return
	_touch.visible = mode == Mode.PLAYING and Settings.is_touch()
	_arena_hud.modulate.a = 1.0 if mode == Mode.PLAYING else 0.0
	_chat.visible = in_match() and mode == Mode.PLAYING
	_hud.modulate.a = 0.0 if mode in [Mode.PAUSED, Mode.PHOTO] or _screen is SurvivalScreen or _screen is DownScreen else 1.0
	if _post:
		_post.visible = (mode in [Mode.PLAYING, Mode.DOWN, Mode.MENU, Mode.PAUSED, Mode.PHOTO] or _screen is StarScreen) and (Settings.active_name != "mobile_low" or (is_instance_valid(level) and level.living and level.living.under > 0.0))
		var hidden := 0.0
		var hurt := 0.0
		if is_instance_valid(level) and is_instance_valid(level.player):
			hidden = 0.0 if in_match() else 1.0 - level.player.visibility()
			hurt = clampf(1.0 - level.player.health / (level.player.max_health() * 0.55), 0.0, 1.0)
			if level.player is ArenaPlayer and level.player.watching:
				hurt = 0.0  # the view is somebody else's
		_hurt = lerpf(_hurt, hurt, clampf(delta * 4.0, 0.0, 1.0))
		var m: ShaderMaterial = _post.material
		m.set_shader_parameter("hurt", _hurt)
		m.set_shader_parameter("hidden", hidden)
		var look: Array = Settings.LOOKS[clampi(int(Settings.data.graphics.look), 0, Settings.LOOKS.size() - 1)]
		m.set_shader_parameter("saturation", look[1])
		m.set_shader_parameter("contrast", look[2])
		m.set_shader_parameter("split", look[3])
		m.set_shader_parameter("grain", 0.022 if Settings.active.grain else 0.0)
		m.set_shader_parameter("sharpen", Settings.active.sharpen)
		m.set_shader_parameter("motion", _camera_motion(delta))
		var sky: LivingSky = level.living if is_instance_valid(level) else null
		var cam := get_viewport().get_camera_3d()
		var rays: Dictionary = sky.rays(cam) if sky and cam and Settings.active.rays > 0 else {}
		m.set_shader_parameter("ray_steps", Settings.active.rays if rays else 0)
		if rays:
			m.set_shader_parameter("sun_at", rays.at)
			m.set_shader_parameter("sun_ray", Vector3(rays.color.r, rays.color.g, rays.color.b))
		m.set_shader_parameter("underwater", sky.under if sky else 0.0)
		m.set_shader_parameter("clock", sky.clock if sky else 0.0)
