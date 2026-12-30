extends Node
## Automated checks for the core systems. Uses its own save and settings files, never the player's.
## Run: Godot --headless --path . -- --tool=unit      Exit code 0 only if every check passes.

const SAVE := "user://unit_test.save"
const CFG := "user://unit_test.cfg"
var _passed := 0
var _failed: Array[String] = []


func _ready() -> void:
	SaveGame.path = SAVE
	SaveGame.erase()
	for m in get_method_list():
		if m.name.begins_with("test_"):
			var before := _failed.size()
			await call(m.name)
			print("%s %s" % ["ok  " if _failed.size() == before else "FAIL", m.name.trim_prefix("test_").replace("_", " ")])
	for f in _failed:
		print("  FAIL ", f)
	print("UNIT %s: %d checks passed, %d failed" % ["PASS" if _failed.is_empty() else "FAIL", _passed, _failed.size()])
	SaveGame.erase()
	if FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	get_tree().quit(0 if _failed.is_empty() else 1)


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed.append(what)


func equal(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, wanted %s" % [what, got, want])


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- saves ---------------------------------------------------------------------------------

func test_save_round_trip() -> void:
	SaveGame.begin()
	SaveGame.state.points = 4
	SaveGame.state.completed = ["last_light"]
	SaveGame.state.checkpoint = {"mission": 1, "index": 2, "world": {"a": {"dead": true}}}
	check(SaveGame.write(), "write succeeds")
	SaveGame.state = {}
	check(SaveGame.read(), "read succeeds")
	equal(SaveGame.state.points, 4, "points survive")
	equal(SaveGame.state.completed, ["last_light"], "completed missions survive")
	equal(SaveGame.state.checkpoint.world.a.dead, true, "checkpoint world survives")
	check(not FileAccess.file_exists(SAVE + ".tmp"), "no temporary file left behind")


func test_save_damaged_file_uses_backup() -> void:
	SaveGame.begin()
	SaveGame.state.points = 1
	SaveGame.write()
	SaveGame.state.points = 2
	SaveGame.write()
	var text := FileAccess.get_file_as_string(SAVE)
	_write(SAVE, text.substr(0, text.length() / 2))
	check(SaveGame.read(), "backup is read when the save is cut short")
	equal(SaveGame.state.points, 1, "backup holds the previous save")
	_write(SAVE, text.replace("points", "p0ints"))
	SaveGame.read()
	equal(SaveGame.state.points, 1, "an edited save fails its checksum")


func test_save_both_files_damaged() -> void:
	_write(SAVE, "not json")
	_write(SAVE + ".bak", "")
	check(not SaveGame.read(), "read reports failure")
	check(not SaveGame.has_campaign(), "the game falls back to a fresh state")


func test_save_migration() -> void:
	var m := SaveGame.migrate({"version": 0, "mission": 2.0, "points": 3.0, "completed": "wrong type", "stats": {"time": 5.0}})
	equal(m.version, SaveGame.VERSION, "version is updated")
	equal(m.mission, 2, "numbers are kept")
	equal(m.completed, [], "a wrong type falls back to its default")
	equal(m.stats.downs, 0, "missing statistics are filled in")


func test_progression() -> void:
	SaveGame.begin()
	check(not SaveGame.buy("range"), "cannot buy without points")
	SaveGame.state.points = 3
	check(SaveGame.buy("range") and SaveGame.buy("range"), "two levels for one and two points")
	equal(SaveGame.state.points, 0, "points are spent")
	equal(SaveGame.next_cost("range"), -1, "maximum level has no price")
	check(SaveGame.collect("memo") and not SaveGame.collect("memo"), "a find counts once")


# --- settings ------------------------------------------------------------------------------

func test_settings_damaged_file() -> void:
	var keep: Dictionary = Settings.data.duplicate(true)
	_write(CFG, "[graphics]\npreset=\"no_such\"\nfov=\"wide\"\nbrightness=2\n[audio]\nmaster=[1]\n")
	Settings.load_file(CFG)
	equal(Settings.data.graphics.preset, "auto", "unknown preset")
	equal(Settings.data.graphics.fov, 78.0, "wrong type")
	equal(Settings.data.graphics.brightness, 2, "an integer is accepted for a number")
	equal(Settings.data.audio.master, 0.85, "array in place of a volume")
	_write(CFG, "]]]] broken")
	Settings.load_file(CFG)
	equal(Settings.data, Settings.DEFAULTS, "unreadable file gives defaults")
	Settings.data = keep


func test_launch_options() -> void:
	var a := Settings.parse_args(PackedStringArray(["--safe-mode", "--preset=mobile_low", "--views=a=b", "stray"]))
	equal(a, {"safe-mode": "true", "preset": "mobile_low", "views": "a=b"}, "parsing")
	var keep := Settings.args
	Settings.args = {"safe-mode": "true", "preset": "desktop_ultra"}
	equal(Settings.resolve_preset(), "mobile_low", "safe mode wins over a preset")
	Settings.args = {"preset": "desktop_ultra"}
	equal(Settings.resolve_preset(), "desktop_ultra", "forced preset")
	Settings.args = {"preset": "nonsense"}
	check(Settings.PRESETS.has(Settings.resolve_preset()), "a wrong preset name is ignored")
	Settings.args = {"mouse": "absolute"}
	check(Settings.uses_absolute_mouse(), "absolute mouse option")
	Settings.args = keep


func test_presets_are_complete() -> void:
	equal(Settings.PRESETS.keys(), Array(Hardware.PRESETS), "preset list matches the detector's")
	for p in Settings.PRESETS:
		equal(Settings.PRESETS[p].keys(), Settings.PRESETS.desktop_ultra.keys(), p + " has every option")


func test_adaptive_resolution() -> void:
	var t := 1.0 / 30.0
	check(Settings.next_dynamic_scale(1.0, t * 1.5, t) < 1.0, "drops when frames are late")
	check(Settings.next_dynamic_scale(0.7, t, t) > 0.7, "recovers when frames are on time")
	equal(Settings.next_dynamic_scale(0.5, 1.0, t), 0.5, "never below half")
	equal(Settings.next_dynamic_scale(1.0, 0.001, t), 1.0, "never above the preset")


func test_rebinding_events() -> void:
	check(Settings.make_event("mouse:1") is InputEventMouseButton, "mouse")
	check(Settings.make_event("pad:0") is InputEventJoypadButton, "pad")
	check(Settings.make_event("axis:5") is InputEventJoypadMotion, "trigger")
	check(Settings.make_event(KEY_W) is InputEventKey, "key")
	for a in Settings.ACTIONS:
		check(InputMap.has_action(a) and InputMap.action_get_events(a).size() > 0, a + " is bound")


# --- hardware and virtual machines ---------------------------------------------------------

func _hw(gpu: String, cores := 8, mem := 16384, extra := {}) -> Dictionary:
	var d := {"gpu": gpu, "cores": cores, "memory_mb": mem, "method": "forward_plus", "gpu_type": 0}
	d.merge(extra, true)
	return d


func test_hardware_recommendation() -> void:
	for row in [
		[_hw("Apple M1", 8, 8192), "desktop_medium"], [_hw("Apple M5", 10, 16384), "desktop_medium"], [_hw("Apple M3 Max", 14, 36864), "desktop_ultra"],
		[_hw("NVIDIA GeForce RTX 4090", 24, 65536), "desktop_ultra"], [_hw("NVIDIA GeForce GTX 1650", 8, 16384), "desktop_medium"],
		[_hw("Intel(R) UHD Graphics 620", 8, 8192), "desktop_low"], [_hw("Intel(R) Iris(R) Xe Graphics", 8, 16384), "desktop_low"],
		[_hw("NVIDIA GeForce RTX 4090", 2, 65536), "desktop_low"], [_hw("NVIDIA GeForce RTX 4090", 24, 4096), "desktop_low"],
		[_hw("NVIDIA GeForce RTX 4090", 24, 65536, {"method": "gl_compatibility"}), "desktop_low"],
		[_hw("Apple A16 GPU", 6, 5700, {"mobile": true, "method": "mobile"}), "mobile_high"], [_hw("Mali-G57", 8, 3800, {"mobile": true, "method": "mobile"}), "mobile_low"],
	]:
		equal(Hardware.recommend(row[0]), row[1], row[0].gpu + " %d cores %d MB" % [row[0].cores, row[0].memory_mb])
	equal(Hardware.recommend({}), "desktop_low", "unknown machine")


func test_virtual_gpus() -> void:
	for gpu in ["llvmpipe (LLVM 15.0.7, 256 bits)", "SVGA3D; build: RELEASE; LLVM;", "VirtualBox Graphics Adapter (WDDM)", "Parallels Display Adapter (WDDM)", "virgl (Apple M2)", "Microsoft Basic Render Driver", "Apple Paravirtual device", "Microsoft Hyper-V Video", "Google SwiftShader"]:
		check(Hardware.is_virtual(_hw(gpu)), gpu + " is detected")
		equal(Hardware.recommend(_hw(gpu, 32, 65536)), "mobile_low", gpu + " gets the lightest preset")
	check(Hardware.is_virtual(_hw("Unnamed", 8, 8192, {"gpu_type": RenderingDevice.DEVICE_TYPE_CPU})), "a CPU renderer is detected by type")
	for gpu in ["Apple M5", "NVIDIA GeForce RTX 3060", "AMD Radeon RX 6600", "Intel(R) Arc(TM) A770 Graphics"]:
		check(not Hardware.is_virtual(_hw(gpu)), gpu + " is not mistaken for virtual")
	var hw := Settings.hardware
	var args := Settings.args
	Settings.args = {}
	Settings.hardware = _hw("llvmpipe")
	var scale: float = Settings.data.graphics.scale
	Settings.data.graphics.scale = 0.0
	check(Settings.render_scale() <= 0.4, "a virtual GPU starts at a low resolution scale")
	if Settings.data.controls.mouse_mode == "auto":
		check(Settings.uses_absolute_mouse(), "a virtual GPU turns on the absolute mouse mode")
	Settings.args = {"render-scale": "0.01"}
	equal(Settings.render_scale(), 0.2, "scale is clamped")
	Settings.data.graphics.scale = scale
	Settings.hardware = hw
	Settings.args = args


func test_renderer_fallback_is_configured() -> void:
	for k in ["fallback_to_vulkan", "fallback_to_d3d12", "fallback_to_opengl3"]:
		check(ProjectSettings.get_setting("rendering/rendering_device/" + k, false), k)


func test_absolute_mouse_edges() -> void:
	var size := Vector2(1000, 500)
	equal(Player.edge_turn(Vector2(500, 250), size), Vector2.ZERO, "centre is still")
	equal(Player.edge_turn(Vector2(0, 250), size), Vector2(-1, 0), "left edge turns left")
	check(Player.edge_turn(Vector2(999, 499), size).x > 0.9, "corner turns right")
	equal(Player.edge_turn(Vector2(3, 3), Vector2(1, 1)), Vector2.ZERO, "tiny window")


func test_stick_shape() -> void:
	equal(Player.shape_stick(Vector2(0.1, 0.1)), Vector2.ZERO, "dead zone")
	check(is_equal_approx(Player.shape_stick(Vector2(1, 0)).x, 1.0), "full tilt")
	check(Player.shape_stick(Vector2(0.5, 0)).x < 0.3, "fine control in the middle")


# --- rules ---------------------------------------------------------------------------------

func test_perception() -> void:
	equal(Perception.sight_rate(10, 60, 1.0, false, 1), 0.0, "outside the cone")
	equal(Perception.sight_rate(26, 0, 1.0, false, 1), 0.0, "out of reach")
	equal(Perception.sight_rate(15, 20, 0.04, false, 1), 0.0, "hidden in the dark")
	check(Perception.sight_rate(2, 10, 0.04, false, 1) > 1.0, "noticed at arm's reach even in the dark")
	check(Perception.sight_rate(8, 0, 1.0, false, 1) > Perception.sight_rate(8, 0, 0.3, false, 1), "light matters")
	check(Perception.sight_rate(8, 0, 0.5, false, 2) > Perception.sight_rate(8, 0, 0.5, false, 0), "difficulty matters")
	check(Perception.hears(9, 10, false) and not Perception.hears(9, 10, true), "walls muffle sound")


func test_campaign_matches_levels() -> void:
	var ids := {}
	for m in Campaign.MISSIONS:
		check(not ids.has(m.id), m.id + " is unique")
		ids[m.id] = true
		var level: Node = (load(m.scene) as PackedScene).instantiate()
		var found := {}
		var doors := {}
		for n in level.find_children("*", "", true, false):
			if n is Interactive or n is Zone:
				found[n.id] = true
			if n is Door:
				doors[n.id] = true
		for o in m.objectives:
			for t in o.get("targets", []):
				check(found.has(t), "%s / %s: target %s is in the level" % [m.id, o.id, t])
			for key in ["on_start", "on_done"]:
				var e: Dictionary = o.get(key, {})
				for d in e.get("unlock", []) + e.get("open", []):
					check(doors.has(d), "%s / %s: door %s is in the level" % [m.id, o.id, d])
				for d in e.get("enable", []):
					check(found.has(d), "%s / %s: device %s is in the level" % [m.id, o.id, d])
		level.free()


## Terrain once rose 1,800 m at the edge of the map, which drew a hard-edged wall across the sky.
func test_terrain_stays_below_the_sky() -> void:
	for id in ["menu", "last_light", "shadowline"]:
		var level: Node = (load("res://levels/%s.tscn" % id) as PackedScene).instantiate()
		var top := -INF
		var low := INF
		for n in level.find_children("Terrain*", "MeshInstance3D", true, false):
			top = maxf(top, n.mesh.get_aabb().end.y)
			low = minf(low, n.mesh.get_aabb().position.y)
		check(top > 10.0 and top < 450.0 and low > -250.0, "%s: ground runs from %.0f to %.0f m" % [id, low, top])
		level.free()


func test_platform_profiles() -> void:
	for p in ["mac", "ipad", "windows", "android"]:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://platform/%s.json" % p))
		check(d is Dictionary and d.has("ui"), p + " profile is readable")
		if d is Dictionary and p in ["ipad", "android"]:
			var seen := {}
			for b in d.touch.buttons:
				seen[b.action] = true
				check(Settings.ACTIONS.has(b.action) and b.x >= 0 and b.x <= 1 and b.y >= 0 and b.y <= 1, "%s button %s is valid" % [p, b.action])
			for a in ["fire", "interact", "jump", "crouch", "pause", "focus", "torch"]:
				check(seen.has(a), "%s has a %s button" % [p, a])
			# Buttons must not overlap on the smallest supported screen.
			var s := Vector2(1280, 720) / float(d.ui.scale) if p == "android" else Vector2(1024, 768) / float(d.ui.scale)
			for i in d.touch.buttons.size():
				for j in i:
					var a: Dictionary = d.touch.buttons[i]
					var b: Dictionary = d.touch.buttons[j]
					var gap: float = (Vector2(a.x, a.y) * s).distance_to(Vector2(b.x, b.y) * s) - a.r - b.r
					check(gap > 0.0, "%s: %s and %s overlap by %.0f" % [p, a.action, b.action, -gap])


# --- in a running level --------------------------------------------------------------------

func test_combat_and_failure() -> void:
	SaveGame.begin()
	await Game.start_mission(0)
	var p := Game.level.player
	p.controls_on = false
	var s: Sentinel
	for m in get_tree().get_nodes_in_group("machine"):
		if m is Sentinel:
			s = m
			break
	s.set_physics_process(false)
	p.armed = true
	p.charge = 100.0
	p.set_physics_process(false)
	p.global_position = s.global_position + Vector3(0, 0, 4)
	p.yaw = 0.0
	p.pitch = 0.0
	for f in 3:
		await get_tree().physics_frame
	p._place_camera(1.0)
	p._cool = 0.0
	p.fire()
	equal(p.charge, 75.0, "a pulse costs charge")
	check(s.stun > 0.0 and not s.dead, "the first pulse stuns")
	p.fire()
	equal(p.charge, 75.0, "the tool needs time between pulses")
	p._cool = 0.0
	p.fire()
	check(s.dead, "the second pulse shuts it down")
	p._cool = 0.0
	p.charge = 5.0
	p.fire()
	equal(p.charge, 5.0, "an empty tool does not fire")
	Settings.data.game.difficulty = 1
	var before := p.health
	Bolt.launch(Game.level, p.global_position + Vector3(0, 1.0, 3), Vector3(0, 0, -1), RID())
	for f in 30:
		await get_tree().physics_frame
	equal(p.health, before - 17.0, "a bolt hurts")
	p.invulnerable = true
	p.hurt(50, Vector3.ZERO)
	equal(p.health, before - 17.0, "invulnerable takes no damage")
	p.invulnerable = false
	p.hurt(500, Vector3.ZERO)
	equal(p.state, Player.State.DOWN, "no resilience left means down")
	await get_tree().create_timer(2.5).timeout
	equal(Game.mode, Game.Mode.DOWN, "the retry screen follows")
	await Game.retry()
	equal(Game.mode, Game.Mode.PLAYING, "retry returns to play")
	check(Game.level.player.health > 0.0, "retry restores the player")


func test_first_draw_message() -> void:
	if Game.mode != Game.Mode.PLAYING:
		await Game.start_mission(0)
	check(not Game._note.visible, "the message is gone once play starts")
	var again: String = await Game._announce_first_draw(Campaign.MISSIONS[0].scene)
	equal(again, "", "the message is shown only once per level")
	Game._note.visible = false


func test_pause_and_resume() -> void:
	if Game.mode != Game.Mode.PLAYING:
		await Game.start_mission(0)
	Game.pause()
	check(get_tree().paused and Game.mode == Game.Mode.PAUSED, "pausing stops the world")
	Game.resume()
	check(not get_tree().paused and Game.mode == Game.Mode.PLAYING, "resuming starts it")
