extends Node
## Automated checks for the core systems. Uses its own save and settings files, never the player's.
## Run: Godot --headless --path . -- --tool=unit      Exit code 0 only if every check passes.
## --only=WORD runs the tests with that word in their name. --part=1/3 runs a third of them, to share the work between runs.

const SAVE := "user://unit_test.save"
const CFG := "user://unit_test.cfg"
var _passed := 0
var _failed: Array[String] = []


func _ready() -> void:
	SaveGame.path = SAVE
	SaveGame.erase()
	var only: String = Settings.args.get("only", "")
	var part: PackedStringArray = str(Settings.args.get("part", "1/1")).split("/")
	var n := 0
	for m in get_method_list():
		if m.name.begins_with("test_") and (only.is_empty() or only in m.name):
			n += 1
			if n % int(part[1]) != int(part[0]) % int(part[1]):
				continue
			var before := _failed.size()
			await call(m.name)
			print("%s %s" % ["ok  " if _failed.size() == before else "FAIL", m.name.trim_prefix("test_").replace("_", " ")])
	if _passed == 0:
		_failed.append("no checks ran")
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
	_write(CFG, "[graphics]\npreset=\"no_such\"\nview=\"wide\"\nbrightness=2\n[audio]\nmaster=[1]\n")
	Settings.load_file(CFG)
	equal(Settings.data.graphics.preset, "auto", "unknown preset")
	equal(Settings.data.graphics.view, 60.0, "wrong type")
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


func test_single_effects_override_the_preset() -> void:
	var g: Dictionary = Settings.DEFAULTS.graphics.duplicate()
	var a: Dictionary = Settings.PRESETS.desktop_high.duplicate()
	Settings._apply_choices(a, g)
	equal(a, Settings.PRESETS.desktop_high, "nothing chosen leaves the preset alone")
	g.fx_ao = 0
	g.fx_textures = 0
	g.fx_aa = 4
	g.fx_shadows = 0
	g.fx_reflections = 1
	Settings._apply_choices(a, g)
	check(not a.ssao and not a.hd_textures and a.taa and a.msaa == 0, "single choices apply")
	check(not a.sun_shadows and a.lamp_shadows == 0 and a.probes and not a.ssr, "shadow and reflection levels apply")
	check(a.glow and a.volumetric, "everything else stays as the preset had it")
	g.fx_aa = 5
	g.fx_upscaler = 2
	Settings._apply_choices(a, g)
	check(a.smaa and not a.taa and not a.fxaa and a.msaa == 0 and a.upscaler == 2, "SMAA and an upscaler can be chosen by themselves")
	g.fx_upscaler = 99
	Settings._apply_choices(a, g)
	check(a.upscaler < Settings.UPSCALERS.size(), "a damaged choice stays in range")
	check(0 in Settings.upscalers(), "plain enlarging always works")
	check(Settings.UPSCALERS.size() == Settings.UPSCALER_NAMES.size(), "every upscaler has a name")
	for p: String in Settings.PRESETS:
		check(not (Settings.PRESETS[p].smaa and Settings.PRESETS[p].fxaa), p + " uses one kind of edge smoothing")
	for p in ["mobile_low", "mobile_medium", "mobile_high", "desktop_low", "desktop_medium"]:
		check(not Settings.PRESETS[p].hd_textures, p + " keeps to the small textures")


func test_chat_text_is_cleaned_and_limited() -> void:
	equal(Net.clean_text("  hello\n\tthere  "), "hellothere", "control characters go")
	equal(Net.clean_text("\u202egnitrever\u200b"), "gnitrever", "marks that reverse or hide text go")
	equal(Net.clean_text("a".repeat(500)).length(), Net.CHAT_LENGTH, "length is limited")
	equal(Net.clean_text("\u0928\u092e\u0938\u094d\u0924\u0947 \ud83d\ude42".substr(0, 6)), "\u0928\u092e\u0938\u094d\u0924\u0947", "other scripts are kept")
	Net._talk.clear()
	for i in 5:
		check(Net.may_talk(7, i * 0.5), "message %d goes through" % (i + 1))
	check(not Net.may_talk(7, 3.0), "a flood is stopped")
	check(Net.may_talk(8, 3.0), "one person's flood does not silence another")
	check(Net.may_talk(7, 12.0), "talking is possible again after a pause")
	Net._talk.clear()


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
	equal(Settings.next_dynamic_scale(0.62, 1.0, t, 0.62), 0.62, "computers keep a sharper picture")
	# A computer that has grown hot: full size takes 25% too long. Eight minutes of play.
	var was := [Settings.dynamic_scale, Settings._calm, Settings._retry, Settings._too_much]
	Settings.dynamic_scale = 1.0
	var late := 0
	var changes := 0
	for i in 400:
		var frame := maxf(t * 1.25 * Settings.dynamic_scale * Settings.dynamic_scale, t)
		late += int(frame > t * 1.12)
		changes += int(Settings.adapt(frame, t, 0.62))
	check(late <= 8, "a hot computer runs late for a few seconds only (%d of 400 looks)" % late)
	check(changes <= 30 and Settings.dynamic_scale > 0.8, "and the picture stays steady and sharp (%d changes, now %.2f)" % [changes, Settings.dynamic_scale])
	# Then it cools down, and the full size comes back.
	for i in 400:
		Settings.adapt(t, t, 0.62)
	equal(Settings.dynamic_scale, 1.0, "a cooled computer gets the full size back")
	Settings.dynamic_scale = was[0]
	Settings._calm = was[1]
	Settings._retry = was[2]
	Settings._too_much = was[3]
	Settings.hold()
	for i in 40:
		Settings._process(0.5)
	check(Settings._adapt_wait > 100.0 and Settings._frame_avg < 0.05, "loading leaves the resolution alone, however slow")
	Settings._frame_avg = 0.4
	Settings.settle()
	Settings._process(0.3)
	check(Settings._frame_avg < 0.05, "slow frames from loading do not count")
	Settings._process(1.0)
	Settings._process(0.3)
	check(Settings._frame_avg > 0.02, "slow frames in play do")
	check(not Settings.adaptive_on(), "measuring tools never change resolution on their own")


func test_scale_fits_the_screen() -> void:
	equal(Hardware.fitting_scale("desktop_high", 1.0, Vector2i(1920, 1080)), 1.0, "1080p on High is drawn in full")
	check(Hardware.fitting_scale("desktop_high", 1.0, Vector2i(2560, 1664), "Apple M5") < 0.8 and Hardware.fitting_scale("desktop_high", 1.0, Vector2i(2560, 1664), "Apple M5 Pro") == 1.0, "a MacBook Air draws a little smaller than its sharp screen, a Pro does not")
	check(Hardware.fitting_scale("desktop_low", 0.75, Vector2i(3840, 2160)) < 0.5, "4K on Low is drawn smaller")
	check(Hardware.fitting_scale("mobile_high", 0.8, Vector2i(2732, 2048)) < 0.7, "a large tablet is held to the budget")
	for p in Settings.PRESETS:
		for w in [Vector2i(640, 360), Vector2i(1280, 720), Vector2i(7680, 4320), Vector2i.ZERO]:
			var s := Hardware.fitting_scale(p, Settings.PRESETS[p].scale, w)
			check(s >= 0.35 and s <= 1.0, "%s at %s stays in range" % [p, w])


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
		[_hw("Apple M1", 8, 8192), "desktop_medium"], [_hw("Apple M4", 10, 16384), "desktop_medium"], [_hw("Apple M5", 10, 16384), "desktop_high"], [_hw("Apple M5", 10, 8192), "desktop_medium"], [_hw("Apple M4 Pro", 14, 24576), "desktop_high"], [_hw("Apple M3 Max", 14, 36864), "desktop_ultra"],
		[_hw("NVIDIA GeForce RTX 4090", 24, 65536), "desktop_ultra"], [_hw("NVIDIA GeForce GTX 1650", 8, 16384), "desktop_medium"],
		[_hw("Intel(R) UHD Graphics 620", 8, 8192), "desktop_low"], [_hw("Intel(R) Iris(R) Xe Graphics", 8, 16384), "desktop_low"],
		[_hw("NVIDIA GeForce RTX 4090", 2, 65536), "desktop_low"], [_hw("NVIDIA GeForce RTX 4090", 24, 4096), "desktop_low"],
		[_hw("NVIDIA GeForce RTX 4090", 24, 65536, {"method": "gl_compatibility"}), "desktop_low"],
		[_hw("Apple A16 GPU", 6, 5700, {"mobile": true, "method": "mobile"}), "mobile_high"], [_hw("Mali-G57", 8, 3800, {"mobile": true, "method": "mobile"}), "mobile_medium"], [_hw("Mali-G52", 8, 2900, {"mobile": true, "method": "mobile"}), "mobile_low"],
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
		equal(d.graphics.presets.size(), 3 if p in ["ipad", "android"] else 4, p + " offers its own graphics profiles")
		for q in d.graphics.presets + d.graphics.changes.keys():
			check(Settings.PRESETS.has(q), "%s profile %s exists" % [p, q])
		for q in d.graphics.changes:
			for k in d.graphics.changes[q]:
				check(Settings.PRESETS[q].has(k), "%s changes a real option: %s" % [p, k])
		if d is Dictionary and p in ["ipad", "android"]:
			var seen := {}
			for b in d.touch.buttons:
				seen[b.action] = true
				check(Settings.ACTIONS.has(b.action) and b.x >= 0 and b.x <= 1 and b.y >= 0 and b.y <= 1, "%s button %s is valid" % [p, b.action])
			for a in ["fire", "interact", "jump", "crouch", "pause", "focus", "torch", "decoy"]:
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


func test_ranks() -> void:
	equal(Profile.grade({"time": 100.0}, 300.0).rank, "S", "a clean, quick run")
	equal(Profile.grade({"time": 100.0, "spotted": 2}, 300.0).rank, "A", "spotted twice")
	equal(Profile.grade({"time": 600.0, "spotted": 1}, 300.0).rank, "B", "spotted and twice the par time")
	equal(Profile.grade({"time": 9999.0, "spotted": 20, "downs": 9}, 300.0), {"score": 0, "rank": "C"}, "never below zero")


func test_challenges() -> void:
	for mode: String in ArenaMatch.MODES:
		for s in 40:
			var got := Challenges.pick(mode, "all", s)
			if mode == "practice":
				check(got.is_empty(), "practice has no goals")
				continue
			var ids := {}
			for c in got:
				ids[c.id] = true
				if mode == "guns":
					check(c.id != "frags", "no grenade goal where there are no grenades")
				if mode != "zones":
					check(c.id != "zones", "no zone goal without zones")
			if ids.size() != Challenges.COUNT:
				check(false, "%s seed %d gives three different goals" % [mode, s])
	equal(Challenges.pick("teams", "all", 5), Challenges.pick("teams", "all", 5), "one seed always gives the same goals")
	var level := Level.new()
	var m := ArenaMatch.new()
	for c: Dictionary in Challenges.ALL:
		check(m.mine.has(c.id), "a match counts " + c.id)
		check(not Challenges.text(c).contains("%"), c.id + " reads well")
	level.free()
	m.free()
	var list: Array[Dictionary] = [{"id": "kinds", "text": "%d", "need": 2, "pay": 5, "done": false}]
	equal(Challenges.reached(list, {"kinds": {1: true}}).size(), 0, "one gun is not two")
	equal(Challenges.reached(list, {"kinds": {1: true, 2: true}}).size(), 1, "two guns are")
	equal(Challenges.reached(list, {"kinds": {1: true, 2: true, 3: true}}).size(), 0, "a goal pays once")


func test_one_gun_matches() -> void:
	equal(ArenaMatch.checked({"arms": "nukes"}).arms, "all", "unknown gun rules allow everything")
	equal(ArenaMatch.checked({"mode": "guns", "arms": "snipers"}).arms, "all", "a gun game keeps its own order")
	for id: String in ArenaMatch.ARMS:
		check(id == "all" or Arsenal.index_of(ArenaMatch.ARMS[id][1]) >= 0, id + " names a real gun")
	for s in 30:
		for c in Challenges.pick("teams", "snipers", s):
			check(c.id not in ["frags", "kinds"], "goals can be reached with one gun")
	await Game.start_match({"map": "arena_hall", "mode": "teams", "arms": "snipers", "fighters": 3, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var sniper := Arsenal.index_of("longline")
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
			equal(u.gun, sniper, "bots carry the sniper")
	p.select(0)
	equal([p.gun, p.grenades], [sniper, 0], "so does the player, without grenades")
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	m._safe.clear()
	m.health[foe] = 50.0
	m.units[foe].dead = false
	m.strike(m.me, foe, 60.0, sniper, false, Vector3.ZERO)
	equal([m.roster[m.me].kills, m.roster[m.me].step, p.gun], [1, 0, sniper], "a takedown scores and the gun stays")


func test_fuel_barrels() -> void:
	for map: String in ArenaMatch.MAPS:
		check(Fuel.PLACES[map].size() >= 4, map + " has fuel barrels")
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 4, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	equal(m.fuel.size(), Fuel.PLACES.arena_yard.size(), "the barrels stand in the match")
	for b in m.fuel:
		for s in Game.level.spawns:
			check(s.origin.distance_to(b.global_position) > 4.0, "no barrel next to a starting place")
	var b := m.fuel[0]
	# One side of a barrel is a wall, so stand people on the open side.
	var out := Vector3.ZERO
	for k in 16:
		var d := Vector3.BACK.rotated(Vector3.UP, k * TAU / 16)
		var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * 0.6 + d * 0.4, b.global_position + Vector3.UP * 0.6 + d * 5.0, 1)
		if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			out = d
			break
	check(out != Vector3.ZERO, "a barrel can be reached")
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	var friend: int = m.roster.keys().filter(func(u): return u != m.me and not m.enemies(m.me, u))[0]
	m._safe.clear()
	for uid in [foe, friend]:
		m.health[uid] = 100.0
		m.units[uid].dead = false
		m.units[uid].global_position = b.global_position + Vector3.UP * 30.0
	p.global_position = b.global_position + out * 12.0
	await get_tree().physics_frame
	var from := b.global_position + Vector3.UP * 0.5 + out * 4.5
	await get_tree().physics_frame
	var got: Array = ArenaPlayer.trace(p, m, 2, from, PackedVector3Array([-out]))[1]
	equal([got.size(), got[0][0] if got else 0], [1, -1], "a shot at a barrel hits the barrel")
	m.units[foe].global_position = b.global_position + out * 1.4
	m.units[friend].global_position = b.global_position + out * 2.0
	m.hit_fuel(m.me, -1, 10.0)
	check(b.full, "one light hit is not enough")
	m.hit_fuel(m.me, -1, Fuel.STRENGTH)
	check(not b.full and not b.visible, "enough damage blows it up")
	check(not m.health.has(foe), "the enemy beside it goes down")
	equal(m.health.get(friend, 0.0), 100.0, "a team mate is not hurt")
	equal(m.roster[m.me].kills, 1, "whoever shot it gets the point")
	m.hit_fuel(m.me, -1, 500.0)
	m.hit_fuel(m.me, -99, 500.0)
	equal(m.roster[m.me].kills, 1, "an empty place cannot blow up again")
	check(not m.is_fuel(0) and not m.is_fuel(-99) and m.is_fuel(-1), "only real barrels count")
	b.due = 0.0
	m.units[foe].global_position = Vector3(0, -40, 0)
	m.units[friend].global_position = Vector3(0, -40, 0)
	m._run_fuel(0.1)
	check(b.full and b.visible, "a new barrel comes back")
	# Bots notice an enemy beside a barrel, but the weakest never use it.
	var bot: Fighter = m.units[friend]
	bot.global_position = b.global_position + out * 4.9
	m.units[foe].global_position = b.global_position + out * 1.2
	await get_tree().physics_frame
	bot.gun = 2
	for level in [0, 3]:
		bot.skill = level
		bot._mark = null
		var used := false
		for i in 30:
			bot._mark_wait = 0.0
			used = used or bot._use_mark(0.1, m.units[foe])
		check(not used, "a bot does not blow itself up at skill %d" % level)
	var far := Vector3.ZERO
	for k in 64:
		var place := b.global_position + Vector3.BACK.rotated(Vector3.UP, k * TAU / 64) * 9.0
		var sight := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.6, b.global_position + Vector3.UP * 0.5, 1)
		if p.get_world_3d().direct_space_state.intersect_ray(sight).get("collider") == b:
			far = place
			break
	check(far != Vector3.ZERO, "the barrel can be seen from nine metres")
	bot.global_position = far
	bot.skill = 3
	var seen := false
	for i in 30:
		bot._mark_wait = 0.0
		seen = seen or bot._use_mark(0.1, m.units[foe])
	check(seen, "a good bot shoots the barrel beside its enemy")


func test_practice_range() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "practice", "fighters": 6, "goal": 10, "minutes": 3, "skill": 3})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	check(m.practice() and m.config.minutes == 30 and m.goals.is_empty(), "practice is set up")
	for uid in m.roster:
		if uid != m.me:
			check(m.enemies(m.me, uid), "every bot is a target")
	var coins := Profile.coins
	var kills: int = Profile.career.kills
	var bots := m.units.values().filter(func(u): return u is Fighter)
	var began := {}
	for b in bots:
		began[b] = b.global_position
	p.grenades = 0
	# Stand one bot right in front of the player, who would be shot at in any other mode.
	bots[0].global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * 4.0
	for i in 360:
		await get_tree().physics_frame
	equal(p.health, Arsenal.HEALTH, "nobody shoots back")
	equal(p.grenades, int(Arsenal.FRAG.mag), "grenades come back")
	var moved := bots.filter(func(b): return b != bots[0] and b.global_position.distance_to(began[b]) > 3.0).size()
	check(moved > 0 and moved < bots.size(), "some walk and some stand (%d of %d moved)" % [moved, bots.size()])
	for i in 12:
		for b in bots:
			m._safe[b.uid] = 0.0
			if m.health.has(b.uid):
				m.strike(m.me, b.uid, 999.0, 2, false, p.global_position)
			else:
				m._spawn(b.uid)
	check(m.roster[m.me].kills > m.config.goal and not m.over, "practice does not end at a score")
	check(Profile.coins == coins and m.earned == 0 and Profile.career.kills == kills, "practice pays nothing and is not counted")


func test_who_got_you() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 4, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var foe: int = m.units.keys().filter(func(u): return m.enemies(m.me, u))[0]
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	m.units[foe].global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(6.0, 0, 0)
	m._safe.clear()
	m.health[foe] = 84.0
	m.strike(foe, m.me, 999.0, 2, true, m.units[foe].global_position)
	check(p.dead and m.fallen.by == foe and m.fallen.gun == 2 and m.fallen.head, "the match remembers who and how")
	equal(m.fallen.left, 84.0, "and how much health they had left")
	check(absf(m.fallen.far - 6.0) < 0.5, "and from how far")
	for i in 90:
		await get_tree().process_frame
	var to: Vector3 = m.units[foe].aim_point() - p.cam.global_position
	check((Basis(Vector3.UP, p.yaw) * Vector3.FORWARD).dot(Vector3(to.x, 0, to.z).normalized()) > 0.95, "the view turns to them")
	m._spawn(m.me)
	m._safe.clear()
	m.strike(m.me, m.me, 999.0, 2, false, p.global_position)
	check(p.dead and m.fallen.is_empty(), "nobody is blamed for your own mistake")


func test_team_calls() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 6, "minutes": 5, "skill": 3})
	var m := Game.level.arena
	var bots := m.units.values().filter(func(u): return u is Fighter)
	var side := bots.filter(func(b): return not m.enemies(m.me, b.uid))
	var other: Fighter = bots.filter(func(b): return m.enemies(m.me, b.uid))[0]
	for b in bots:
		b.stand_by()
	var spot := Vector3(3, 0, 4)
	var came := 0
	for i in 40:
		for b in [side[1], other]:
			b.global_position = side[0].global_position + Vector3(2, 0, 0)
			b._unseen = 99.0
			b._ear = 0.0
			b._hold = 0.0
			b.health = Arsenal.HEALTH
		side[0]._call_out(spot)
		came += int(side[1]._unseen < 2.0 and side[1]._last_seen.distance_to(spot) < 9.0)
		if other._unseen < 2.0:
			check(false, "the other team does not hear it")
	check(came > 12 and came < 40, "good bots usually answer a call (%d of 40)" % came)
	# A live grenade at someone's feet makes them run, whatever they were doing.
	equal(side[0]._from_grenade(), Vector3.ZERO, "nothing to run from")
	Grenade.throw(m, other.uid, side[0].global_position + Vector3(1.0, 0.3, 0), Vector3.ZERO)
	check(side[0]._from_grenade().length() > 0.9, "an enemy grenade is run from")
	Grenade.throw(m, side[1].uid, other.global_position + Vector3(0, 0.3, 40.0), Vector3.ZERO)
	side[1].global_position += Vector3(80, 0, 0)
	side[1]._unseen = 99.0
	side[1]._ear = 0.0
	side[0]._call_out(spot)
	equal(side[1]._unseen, 99.0, "a call does not carry across the map")


func test_announcer() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 4, "goal": 20, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var a := Announcer.new()
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	equal(a.run(0.1, m), [], "nothing to say at the start")
	m.roster[m.me].kills = 2
	equal(a.run(0.1, m), [], "two points are not a lead yet")
	m.roster[m.me].kills = 3
	equal(a.run(0.1, m), ["Your team took the lead", true], "the first lead")
	m.roster[foe].kills = 5
	equal(a.run(0.1, m), [], "not again straight away")
	equal(a.run(Announcer.REST, m), ["They took the lead", false], "losing it")
	m.roster[foe].kills = 18
	equal(a.run(0.1, m), ["They need 2 more to win", false], "close to the end")
	equal(a.run(0.1, m), [], "said once")
	m.time_left = 59.0
	equal(a.run(0.1, m)[0], "One minute left", "the clock")
	m.time_left = 9.0
	equal(a.run(0.1, m)[0], "Ten seconds left", "the last seconds")
	m.config.mode = "practice"
	equal(Announcer.new().run(0.1, m), [], "practice stays quiet")


func test_aiming_help() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 2, "minutes": 5, "skill": 0, "time": "midday", "weather": "clear"})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var foe: Fighter = m.units.values().filter(func(u): return u is Fighter)[0]
	foe.stand_by()
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	foe.global_position = p.global_position + ahead * 6.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.set_physics_process(false)
	p.set_process(false)
	var aim := func(off: float) -> void:
		var to: Vector3 = foe.aim_point() - p.cam.global_position
		p.yaw = atan2(-to.x, -to.z) + deg_to_rad(off)
		p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		p._place_camera(0.001)
	var device := Settings.last_device
	Settings.last_device = "keys"
	aim.call(3.0)
	p._find_help()
	equal(p._help, 0.0, "a mouse gets no help")
	Settings.last_device = "pad"
	p._find_help()
	check(p._helped == foe and p._help > 0.2, "a controller gets some (%.2f)" % p._help)
	var before := p.yaw
	p._looked = 0.0
	p._held = false
	p.velocity = Vector3.ZERO
	p._follow_help(0.1)
	equal(p.yaw, before, "the view never moves on its own")
	p._looked = 1.0
	p._follow_help(0.1)
	var step := absf(rad_to_deg(angle_difference(before, p.yaw)))
	check(step > 0.05 and step < 1.5, "it follows gently (%.2f degrees)" % step)
	before = p.yaw
	p._look(Vector2(0.1, 0.0))
	check(absf(angle_difference(before, p.yaw)) < 0.099, "and the view turns slower")
	aim.call(25.0)
	p._find_help()
	equal(p._help, 0.0, "nothing for an enemy off to the side")
	aim.call(0.0)
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(4, 6, 0.4)
	wall.add_child(box)
	Game.level.add_child(wall)
	wall.global_transform = Transform3D(Basis(Vector3.UP, p.yaw), p.global_position + ahead * 3.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._find_help()
	equal(p._help, 0.0, "nothing through a wall")
	wall.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._find_help()
	check(p._help > 0.5, "back when the wall is gone")
	Settings.data.controls.aim_help = false
	p._find_help()
	equal(p._help, 0.0, "it can be turned off")
	Settings.data.controls.aim_help = true
	Settings.last_device = device


## Seconds to take down a full-health fighter with body shots that all land, at the gun's best distance.
func test_gun_balance() -> void:
	for g in Arsenal.GUNS:
		var each: float = g.damage * g.get("pellets", 1)
		var shots := ceili(Arsenal.HEALTH / each)
		check(shots <= g.mag, "%s can do it with one magazine" % g.name)
		check(shots >= 2, "%s never does it in one shot" % g.name)
		var t: float = (shots - 1) / g.rate
		if g.get("burst", 0):
			t += floorf((shots - 1.0) / g.burst) * maxf(g.gap - 1.0 / g.rate, 0.0)
		check(t >= 0.75 and t <= 1.4, "%s takes %.2f s, in line with the others" % [g.name, t])


func test_gun_mastery() -> void:
	equal([0, 9, 10, 119, 120, 5000].map(Career.mastery), [0, 0, 1, 2, 3, 4], "ranks come at their numbers")
	equal(Career.checked_guns({"kestrel": 12, "wasp": -3, "nonsense": 5, "k7": "many", "pulse": INF}), {"kestrel": 12}, "damaged numbers are dropped")
	equal(Career.checked_guns(null), {}, "nothing saved")
	var keep := [Profile.path, Profile.coins, Profile.career, Profile.guns]
	Profile.path = "user://unit_guns.cfg"
	Profile.career = Career.FRESH.duplicate()
	Profile.guns = {"kestrel": 8}
	equal(Profile.practised("kestrel"), 0, "nine is not ten")
	equal(Profile.practised("kestrel"), 1, "bronze at ten")
	equal(Profile.practised("kestrel"), 0, "only once")
	Profile.earn(0)
	Profile.read()
	equal(Profile.guns, {"kestrel": 11}, "mastery survives a reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.coins = keep[1]
	Profile.career = keep[2]
	Profile.guns = keep[3]


func test_bot_kinds() -> void:
	var sides := [[], []]
	for id in range(2, 10):
		sides[id % 2].append(Fighter.kind_for(id).id)
	equal(sides[0], sides[1], "both teams get the same kinds of bot")
	for k in Fighter.KINDS:
		for id: String in k.likes:
			check(Arsenal.index_of(id) >= 0, "%s likes a real gun: %s" % [k.id, id])
	for map: String in ArenaMatch.MAPS:
		await Game.start_match({"map": map, "mode": "teams", "fighters": 4, "minutes": 5, "skill": 2})
		for i in 4:
			await get_tree().physics_frame
		var m := Game.level.arena
		var bot: Fighter = m.units.values().filter(func(u): return u is Fighter)[0]
		var spawns := Game.level.spawns
		var asked := 0
		var found := 0
		for a in spawns:
			for b in spawns:
				var d := a.origin.distance_to(b.origin)
				if d < 12.0 or d > 45.0 or absf(a.origin.y - b.origin.y) > 2.0:
					continue
				bot.global_position = a.origin
				var spot := bot.way_round(b.origin)
				asked += 1
				if spot != Vector3.INF:
					found += 1
					if spot.distance_to(b.origin) < 5.0:
						check(false, "%s: a way round ends beside the enemy" % map)
		check(asked > 0 and found > asked * 0.15, "%s: ways round exist (%d of %d)" % [map, found, asked])
		bot.global_position = spawns[0].origin
		equal(bot.way_round(spawns[0].origin + Vector3.BACK * 3.0), Vector3.INF, "nobody goes round someone three metres away")


func test_spawn_views() -> void:
	for map: String in ArenaMatch.MAPS:
		await Game.start_match({"map": map, "mode": "teams", "fighters": 2, "minutes": 5, "skill": 0})
		var m := Game.level.arena
		await get_tree().physics_frame
		var turned := 0
		for s: Transform3D in Game.level.spawns:
			var yaw: float = m._open_side(s)
			turned += int(absf(angle_difference(yaw, s.basis.get_euler().y)) > 0.01)
			var from := s.origin + Vector3.UP * 1.5
			var hit := Game.level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 4.0, 1))
			check(hit.is_empty(), "%s: nobody starts facing a wall at %s" % [map, s.origin])
		print("  %s: %d of %d starting places turned to the open side" % [map, turned, Game.level.spawns.size()])


func test_assists() -> void:
	var keep := [Profile.path, Profile.coins, Profile.career.duplicate()]
	Profile.path = "user://unit_assist.cfg"
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 4, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	m._safe.clear()
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	var friend: int = m.roster.keys().filter(func(u): return u != m.me and not m.enemies(m.me, u))[0]
	m.strike(m.me, foe, 100.0, 2, false, Vector3.ZERO)
	m.strike(friend, foe, 160.0, 2, false, Vector3.ZERO)
	equal([m.mine.assists, m.roster[friend].kills, m.earned], [1, 1, Wardrobe.PAY.assist], "enough damage before a team mate finishes is an assist")
	m._spawn(foe)
	m._safe.clear()
	m.strike(m.me, foe, 40.0, 2, false, Vector3.ZERO)
	m.strike(friend, foe, 260.0, 2, false, Vector3.ZERO)
	equal(m.mine.assists, 1, "a scratch is not an assist, and an earlier life does not count")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.coins = keep[1]
	Profile.career = keep[2]


func test_tips() -> void:
	var keep := [Profile.path, Profile.tips]
	Profile.path = "user://unit_tips.cfg"
	Profile.tips = []
	await Game.start_match({"map": "arena_town", "mode": "teams", "fighters": 2, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	for t in Coach.TIPS:
		check(Coach.words(t).length() < 64 and "%" not in Coach.words(t) and "?" not in Coach.words(t).trim_prefix("Hurt?"), "the tip about %s reads well: %s" % [t.id, Coach.words(t)])
	var coach := Coach.new()
	coach.run(1.1, p, m)
	coach.run(0.5, p, m)
	equal([coach._at.get("id", ""), coach.alpha > 0.0], ["move", true], "the first tip is about moving")
	for i in 30:
		coach.run(0.5, p, m)
	check("move" in Profile.tips, "a tip that was shown does not come back")
	p.grenades -= 1
	coach.run(0.1, p, m)
	check("frag" in Profile.tips, "throwing a grenade needs no tip any more")
	Profile.tips = []
	Profile.read()
	check("frag" in Profile.tips and "move" in Profile.tips, "seen tips are saved")
	Settings.data.game.tips = false
	coach.reset()
	coach.run(2.0, p, m)
	equal(coach.alpha, 0.0, "tips can be turned off")
	Settings.data.game.tips = true
	DirAccess.remove_absolute(Profile.path)
	Profile.path = keep[0]
	Profile.tips = keep[1]


func test_career() -> void:
	var keep := [Profile.path, Profile.coins, Profile.career]
	Profile.path = "user://unit_career.cfg"
	Profile.coins = 0
	Profile.career = Career.FRESH.duplicate()
	for n in range(1, Career.TOP):
		equal([Career.level(Career.start(n)), Career.level(Career.start(n + 1) - 1)], [n, n], "level %d covers its whole range" % n)
	equal(Profile.play(Career.start(2) - 1), 0, "no level before its time")
	equal(Profile.play(1), 2, "a level is reached")
	equal(Profile.coins, Career.start(2) + Career.bonus(2), "and pays its bonus once")
	equal(Career.progress(Profile.career.xp), 0.0, "a new level starts empty")
	Profile.read()
	equal(Profile.career.xp, Career.start(2), "the level survives a reload")
	equal(Career.checked({"xp": -5, "kills": "many", "wins": INF}), Career.FRESH, "damaged numbers start again")
	equal(Career.checked(null), Career.FRESH, "a missing career starts fresh")
	equal(Career.level(99999999), Career.TOP, "levels stop at the top")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.coins = keep[1]
	Profile.career = keep[2]


func test_wardrobe() -> void:
	var keep := [Profile.path, Profile.coins, Profile.owned, Profile.worn]
	Profile.path = "user://unit_locker.cfg"
	Profile.coins = 0
	Profile.owned = {"outfit": ["field"], "finish": ["factory"]}
	Profile.worn = {"outfit": "field", "finish": "factory"}
	for kind: String in Wardrobe.KINDS:
		var ids := []
		for item: Dictionary in Wardrobe.KINDS[kind]:
			check(item.id not in ids, item.id + " is listed once")
			ids.append(item.id)
		equal(Wardrobe.KINDS[kind][0].price, 0, "the first %s is free" % kind)
	check(Wardrobe.reward(true, 1) > Wardrobe.reward(false, 1), "headshots pay more")
	check(not Profile.buy("outfit", "olive"), "nothing is bought without coins")
	equal([Profile.coins, Profile.worn.outfit], [0, "field"], "a refused purchase changes nothing")
	Profile.earn(200)
	check(Profile.buy("outfit", "olive"), "coins buy a uniform")
	equal([Profile.coins, Profile.worn.outfit], [50, "olive"], "the price is taken once and it is worn")
	check(Profile.buy("outfit", "field") and Profile.buy("outfit", "olive"), "owned things can be swapped")
	equal(Profile.coins, 50, "swapping costs nothing")
	check(not Profile.buy("finish", "no such thing"), "unknown finishes are refused")
	equal(Profile.look(), [Wardrobe.index("outfit", "olive"), 0], "the look follows what is worn")
	Profile.read()
	equal([Profile.coins, Profile.worn.outfit, "olive" in Profile.owned.outfit], [50, "olive", true], "the locker survives a reload")
	_write(Profile.path, "[locker]\ncoins=-5\noutfit_owned=[1, \"stolen\"]\noutfit=\"gold\"\n")
	Profile.read()
	equal([Profile.coins, Profile.owned.outfit, Profile.worn.outfit], [0, ["field"], "field"], "a damaged locker falls back")
	for bad in [null, "x", [], [1], [99, 0], [-1, 0], ["1", 2.5]]:
		equal(Wardrobe.checked(bad), [0, 0], "odd looks from other machines become plain")
	equal(Wardrobe.checked([3, 2]), [3, 2], "a good look is kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.coins = keep[1]
	Profile.owned = keep[2]
	Profile.worn = keep[3]
	var eye := Vector3(0, 1.6, 0)
	check(ArenaPlayer.is_head(eye, Vector3.FORWARD, Vector3(0.1, 1.6, -20)), "a shot through the head counts")
	check(not ArenaPlayer.is_head(eye, Vector3.FORWARD, Vector3(0.3, 1.6, -20)), "a shot past the head does not")
	check(not ArenaPlayer.is_head(eye, Vector3.FORWARD, Vector3(0, 1.6, 20)), "nor one behind the shooter")


func test_profile() -> void:
	var keep := [Profile.path, Profile.records, Profile.achieved, Profile.survival]
	Profile.path = "user://unit_profile.cfg"
	Profile.records = {}
	Profile.achieved = []
	Profile.survival = {"wave": 0, "score": 0}
	var m: Dictionary = Campaign.MISSIONS[0]
	check(Profile.finish_mission(m, {"time": 90.0, "spotted": 3, "disabled": 1}).best, "the first run is a record")
	check(not Profile.finish_mission(m, {"time": 90.0, "spotted": 5, "disabled": 1}).best, "a worse run is not")
	equal(Profile.records[m.id].rank, "A", "the better rank is kept")
	check(not "unseen" in Profile.achieved, "spotted runs do not count as unseen")
	Profile.finish_mission(m, {"time": 90.0, "spotted": 0, "downs": 0, "disabled": 0})
	for a in ["unseen", "pacifist", "top_rank"]:
		check(a in Profile.achieved, a + " is earned")
	check(Profile.finish_survival(4, 500) and not Profile.finish_survival(3, 400), "survival record")
	Profile.read()
	equal(Profile.records[m.id].rank, "S", "records survive a reload")
	equal(Profile.survival, {"wave": 4, "score": 500}, "survival survives a reload")
	_write(Profile.path, "[profile]\nrecords=[1]\nachieved={\"x\": 1}\n[survival]\nwave=\"many\"\n")
	Profile.read()
	equal([Profile.records, Profile.achieved, Profile.survival.wave], [{}, [], 0], "a damaged profile falls back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.records = keep[1]
	Profile.achieved = keep[2]
	Profile.survival = keep[3]


func test_controller_remapping() -> void:
	Settings.pad_bindings = {}
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_B
	check(Settings.rebind_pad("jump", e), "a button is accepted")
	equal([Settings.pad_binding("jump"), Settings.pad_binding("crouch")], ["pad:%d" % JOY_BUTTON_B, "pad:%d" % JOY_BUTTON_A], "taken buttons swap")
	check(InputMap.action_has_event("jump", e) and not InputMap.action_has_event("crouch", e), "the game listens to the new layout")
	check(InputMap.action_get_events("jump").any(func(x): return x is InputEventKey), "the keyboard still works")
	var x := InputEventJoypadMotion.new()
	x.axis = JOY_AXIS_LEFT_X
	x.axis_value = 1.0
	check(not Settings.rebind_pad("jump", x), "sticks cannot be bound")
	var seen := {}
	for a in Settings.pad_actions():
		check(not seen.has(Settings.pad_binding(a)), a + " has its own button")
		seen[Settings.pad_binding(a)] = true
	Settings.save_file(CFG)
	Settings.pad_bindings = {}
	Settings.load_file(CFG)
	equal(Settings.pad_binding("jump"), "pad:%d" % JOY_BUTTON_B, "the layout is saved")
	Settings.reset_bindings()
	equal(Settings.pad_binding("jump"), "pad:%d" % JOY_BUTTON_A, "reset")


func test_survival_waves() -> void:
	var last := 0
	for w in range(1, 40):
		var r := SurvivalDirector.roster(w)
		check(r.x + r.y >= last and r.x + r.y <= 10, "wave %d has a sensible size" % w)
		last = r.x + r.y
	equal(SurvivalDirector.roster(1), Vector2i(1, 0), "the first wave is one machine")


func _still(p: Player) -> void:
	p.controls_on = false
	p.set_physics_process(false)


func test_listener_and_decoy() -> void:
	SaveGame.begin()
	await Game.start_mission(1)
	var p := Game.level.player
	_still(p)
	p.invulnerable = true
	var l: Listener
	for m in get_tree().get_nodes_in_group("machine"):
		if m is Listener:
			l = m
		else:
			m.queue_free()
	check(l != null, "the mission has a listener")
	p.global_position = l.global_position + Vector3(0, 0, 5)
	p.exposure = 1.0
	for f in 90:
		await get_tree().physics_frame
	equal(l.detection, 0.0, "it does not see a lit, silent player")
	Events.noise_made.emit(p.global_position, 2.0)
	equal(l.detection, 0.0, "a crouched step five metres away is too quiet")
	Events.noise_made.emit(p.global_position, 11.0)
	check(l.detection > 0.3 and l.mode == Sentinel.Mode.LOOK, "it hears a sprint and comes to look")
	for i in 3:
		Events.noise_made.emit(p.global_position, 11.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	equal(l.mode, Sentinel.Mode.HUNT, "repeated noise makes it hunt")
	var away := p.global_position + Vector3(0, 0, 4)
	Events.noise_made.emit(away, 17.0)
	check(l.prey().is_equal_approx(away), "a louder noise elsewhere draws it off the player")
	p.decoys = 1
	p._place_camera(1.0)
	p.throw_decoy()
	equal(p.decoys, 0, "throwing uses a decoy")
	var d: Decoy
	for c in Game.level.get_children():
		if c is Decoy:
			d = c
	check(d != null, "a decoy is in the air")
	var heard := [0]
	var count := func(_at: Vector3, r: float):
		if r == Decoy.EARSHOT:
			heard[0] += 1
	Events.noise_made.connect(count)
	for f in 720:
		await get_tree().physics_frame
	Events.noise_made.disconnect(count)
	equal(heard[0], Decoy.CHIRPS, "it lands and chirps")
	check(not is_instance_valid(d), "then it burns out")
	p.throw_decoy()
	equal(p.decoys, 0, "none left to throw")
	p.decoys = 3
	equal(p.save_state().decoys, 3, "decoys are saved")


func test_photo_mode() -> void:
	if Game.mode != Game.Mode.PLAYING:
		await Game.start_mission(0)
	Game.pause()
	Game.photo()
	check(get_tree().paused and Game.mode == Game.Mode.PHOTO, "the world stays frozen")
	check(get_viewport().get_camera_3d() != Game.level.player.cam, "a free camera takes over")
	Game.leave_photo()
	await get_tree().process_frame
	await get_tree().process_frame
	check(get_viewport().get_camera_3d() == Game.level.player.cam and Game.mode == Game.Mode.PAUSED, "leaving returns to the pause menu")
	Game.resume()


func test_survival_run() -> void:
	SaveGame.begin()
	SaveGame.state.points = 7
	SaveGame.write()
	var before := FileAccess.get_file_as_string(SAVE)
	await Game.start_survival()
	var d := Game.level.director as SurvivalDirector
	check(d != null, "survival has its own director")
	var p := Game.level.player
	_still(p)
	p.invulnerable = true
	for f in 400:
		await get_tree().physics_frame
	equal(d.wave, 1, "the first wave arrives")
	equal(d.alive(), 1, "with one machine")
	for m in get_tree().get_nodes_in_group("machine"):
		m.shut_down()
	for f in 10:
		await get_tree().physics_frame
	equal(d.kills, 1, "shutdowns are counted")
	check(d._rest > 0.0, "clearing a wave gives a rest")
	check(get_tree().get_nodes_in_group("interactive").any(func(x): return x is Pickup), "supplies arrive")
	d._rest = 0.05
	d.wave = 8
	for f in 20:
		await get_tree().physics_frame
	equal(d.alive(), SurvivalDirector.roster(9).x + SurvivalDirector.roster(9).y, "later waves are bigger")
	p.invulnerable = false
	p.hurt(5000, Vector3.ZERO)
	await get_tree().create_timer(2.5).timeout
	check(Game._screen is SurvivalScreen, "the result screen follows")
	equal(FileAccess.get_file_as_string(SAVE), before, "the campaign save is untouched")
	equal(SaveGame.state.points, 7, "and so is the campaign in memory")


func test_first_draw_message() -> void:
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


# --- matches -------------------------------------------------------------------------------

func test_arsenal() -> void:
	equal(Arsenal.GUNS.size(), 10, "there are ten guns")
	var ids := {}
	for i in Arsenal.GUNS.size():
		var g := Arsenal.gun(i)
		ids[g.id] = true
		check(Audio.stream(g.sound) != null, g.name + " has a sound")
		var made := GunModel.get_gun(i)
		check(made.mesh.get_surface_count() > 0 and made.muzzle.z > 0.1, g.name + " has a model that points forwards")
		check(Arsenal.damage_at(g, 0.0) >= Arsenal.damage_at(g, 150.0), g.name + " never gets stronger with distance")
		check(Arsenal.damage_at(g, 5.0, true) >= Arsenal.damage_at(g, 5.0), g.name + " rewards a headshot")
		check(Arsenal.ceiling(g) < Arsenal.HEALTH, "%s cannot take full health in one shot" % g.name)
		var ttk := Arsenal.time_to_kill(g, minf(g.best, g.near))
		check(ttk < 1.3, "%s wins a fight at its own range in %.2f s" % [g.name, ttk])
	equal(ids.size(), 10, "every gun is different")
	var fov_was: float = Settings.data.graphics.view
	for wide in [60.0, 78.0, 105.0]:
		Settings.data.graphics.view = wide
		for g in Arsenal.GUNS:
			for step in 2:
				var seen: float = wide - ArenaPlayer.zoom_for(g, step)
				check(seen >= 8.9 and seen < wide, "%s aims to a sensible view from %d degrees" % [g.name, wide])
	Settings.data.graphics.view = fov_was
	equal(Arsenal.gun(-1).id, "pulse", "stepping back from the first gun reaches the last")
	equal(Arsenal.blast_at(Arsenal.GUNS[8], 5.0), 0.0, "a blast stops at its radius")
	var rng := RandomNumberGenerator.new()
	for d in Arsenal.scatter(Basis.IDENTITY, 4.0, 50, rng):
		check(rad_to_deg(d.angle_to(Vector3.FORWARD)) < 4.01, "pellets stay inside the spread")


func test_match_settings_are_checked() -> void:
	var c := ArenaMatch.checked({"map": "../../secret", "mode": "x", "fighters": 900, "goal": -4, "minutes": 0, "skill": 99})
	equal(c.map, "arena_hall", "unknown maps fall back")
	equal(c.mode, "teams", "unknown modes fall back")
	equal(c.fighters, Net.MAX_PLAYERS, "fighters are capped")
	check(c.goal >= 5 and c.minutes >= 1 and c.skill <= 3, "numbers are kept in range")
	equal(Net.clean_name("  "), "Player", "an empty name becomes Player")
	equal(Net.clean_name("A" + char(7) + "B" + "x".repeat(40)).length(), 16, "names are cut and cleaned")
	check(not Net.clean_name("A" + char(10) + "B").contains(char(10)), "names stay on one line")


func test_match_rules() -> void:
	await Game.start_match({"map": "arena_hall", "mode": "teams", "fighters": 4, "goal": 5, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	equal(m.roster.size(), 4, "bots fill the places")
	equal(m.units.size(), 4, "everyone has a body")
	check(m.roster.values().filter(func(r): return r.team == 0).size() == 2, "teams are even")
	check(_level_spawns_ok(), "spawn points are clear of walls")
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	for i in 12:
		p.select(i)
		check(p.gun == i % 10 and p.ammo[p.gun] > 0, "gun %d is owned and loaded" % (i % 10))
	var foe := 0
	var friend := 0
	for uid in m.roster:
		if uid != m.me:
			if m.enemies(m.me, uid): foe = uid
			else: friend = uid
	m._safe[foe] = 1.0
	m.strike(m.me, foe, 50.0, 2, false, Vector3.ZERO)
	equal(m.health[foe], Arsenal.HEALTH, "fresh arrivals are protected for a moment")
	m._safe.clear()
	m.strike(m.me, friend, 50.0, 2, false, Vector3.ZERO)
	equal(m.health[friend], Arsenal.HEALTH, "team-mates cannot be hurt")
	m.strike(m.me, foe, 60.0, 2, false, Vector3.ZERO)
	equal(m.health[foe], Arsenal.HEALTH - 60.0, "hits take health")
	m.strike(m.me, foe, 200.0, 2, true, Vector3.ZERO)
	check(m.units[foe].dead and m.roster[m.me].kills == 1 and m.roster[foe].deaths == 1, "a takedown is counted for both")
	m.strike(m.me, foe, 200.0, 2, true, Vector3.ZERO)
	equal(m.roster[m.me].kills, 1, "nobody can be taken down twice")
	for f in int((ArenaMatch.RESPAWN + 0.5) * 60.0):
		await get_tree().physics_frame
	check(not m.units[foe].dead and m.health[foe] == Arsenal.HEALTH, "they come back at full health")
	# Claims from another machine
	m.roster[foe].bot = false
	m.roster[foe].peer = 77
	m._safe.clear()
	m._budget[foe] = 500.0
	m.on_hits(77, 2, [[m.me, 5000.0, false]])
	equal(m.health[m.me], Arsenal.HEALTH, "impossible damage is refused")
	m.on_hits(78, 2, [[m.me, 20.0, false]])
	equal(m.health[m.me], Arsenal.HEALTH, "strangers are ignored")
	m.on_hits(77, 2, [["x"], 5, null])
	m.on_hits(77, 99, [[m.me, 20.0, false]])
	m.on_hits(77, 2, [[m.me, NAN, false]])
	equal(m.health[m.me], Arsenal.HEALTH, "malformed claims are ignored")
	m.units[foe].global_position = m.units[m.me].global_position  # nothing between them
	m.on_hits(77, 2, [[m.me, 20.0, false]])
	equal(m.health[m.me], Arsenal.HEALTH - 20.0, "an honest hit counts")
	m._budget[foe] = 10.0
	m.on_hits(77, 2, [[m.me, 20.0, false]])
	equal(m.health[m.me], Arsenal.HEALTH - 20.0, "nobody can hit faster than guns allow")
	var before: Vector3 = m.units[foe].global_position
	m.on_state(77, PackedFloat32Array([NAN, 0, 0, 0, 0, 0, 0, 0]))
	m.on_state(77, PackedFloat32Array([1, 2]))
	equal(m.units[foe].global_position, before, "broken positions are ignored")
	m.roster[m.me].kills = 5
	m._check_end()
	check(m.over and m.did_win() and Game._screen is MatchScreen, "reaching the goal ends the match and shows the result")
	# The vote for the next map
	equal(m.next_map(), m.config.map, "without votes the same map comes again")
	m.vote(m.me, "arena_port")
	equal([m.next_map(), m.votes_for("arena_port")], ["arena_port", 1], "one vote decides when nobody else votes")
	m.vote(m.me, "arena_lake")
	equal([m.next_map(), m.votes_for("arena_port")], ["arena_lake", 0], "a second vote takes the place of the first")
	m.vote(m.me, "res://secret.tscn")
	m.vote(4242, "arena_town")
	for u in m.roster:
		if m.roster[u].bot:
			m.vote(u, "arena_town")
	equal(m.next_map(), "arena_lake", "unknown maps, strangers and bots do not count")
	m.vote(foe, "arena_town")
	check(m.next_map() in ["arena_lake", "arena_town"], "a tie still gives one of the two")
	m.vote(m.me, "arena_lake")
	m.vote(foe, "arena_town")
	equal(m.next_map(), m.config.map, "voting for the same map again takes the vote back")


func test_gun_game() -> void:
	var c := ArenaMatch.checked({"mode": "guns", "goal": 100})
	equal(c.goal, 10, "a gun game always ends after ten guns")
	var seen := {}
	for id in ArenaMatch.LADDER:
		check(Arsenal.index_of(id) >= 0, id + " is a real gun")
		seen[id] = true
	equal(seen.size(), Arsenal.GUNS.size(), "every gun gets its turn once")
	await Game.start_match({"map": "arena_hall", "mode": "guns", "fighters": 3, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
	var foes: Array = m.roster.keys().filter(func(u): return u != m.me)
	var first := Arsenal.index_of(ArenaMatch.LADDER[0])
	equal(p.gun, first, "the match starts with the first gun")
	p.select(first + 3)
	equal(p.gun, first, "the gun cannot be changed by hand")
	for u in foes:
		equal(m.units[u].gun, first, "bots start with the same gun")
	var down := func(by: int, to: int, gun: int):
		m._safe.clear()
		m.health[to] = 100.0
		m.units[to].dead = false
		m.strike(by, to, 100.0, gun, false, Vector3.ZERO)
	down.call(m.me, foes[0], first)
	equal(m.roster[m.me].step, 1, "a takedown moves on")
	equal(p.gun, Arsenal.index_of(ArenaMatch.LADDER[1]), "and hands out the next gun")
	check(p.ammo[p.gun] == p.current().mag, "which comes loaded")
	down.call(m.me, foes[0], first)
	equal(m.roster[m.me].step, 1, "a late hit from the old gun does not skip one")
	down.call(foes[1], m.me, first)
	equal(m.units[foes[1]].gun, Arsenal.index_of(ArenaMatch.LADDER[1]), "bots move on too")
	down.call(foes[1], foes[1], first)
	equal(m.roster[foes[1]].step, 0, "falling costs one gun")
	m.roster[foes[0]].bot = false
	m.roster[foes[0]].peer = 77
	m._safe.clear()
	m.health[m.me] = 100.0
	m.units[foes[0]].dead = false
	m._budget[foes[0]] = 500.0
	m.on_hits(77, Arsenal.index_of("sluice"), [[m.me, 20.0, false]])
	m.units[foes[0]].global_position = m.units[m.me].global_position
	equal(m.health[m.me], 100.0, "hits from a gun they do not have are refused")
	m.on_hits(77, first, [[m.me, 20.0, false]])
	equal(m.health[m.me], 80.0, "hits from the right gun count")
	for i in 12:
		if not m.over:
			down.call(m.me, foes[0], p.gun)
	check(m.over and m.did_win() and m.roster[m.me].step == 10, "finishing the last gun wins")


func test_supplies_and_grenades() -> void:
	for map in ArenaMatch.MAPS:
		await Game.start_match({"map": map, "mode": "teams", "fighters": 2, "goal": 5, "minutes": 5, "skill": 0})
		var l := Game.level
		check(l.supplies.size() >= 4 and l.arena.supplies.size() == l.supplies.size(), "%s has medical kits" % map)
		var nav := l.get_world_3d().navigation_map
		for f in 5:
			await get_tree().physics_frame
		for at in l.supplies:
			var near := NavigationServer3D.map_get_closest_point(nav, at)
			check(near.distance_to(at) < 0.8, "%s: a medical kit can be reached at %s (off by %.2f m)" % [map, at, near.distance_to(at)])
		check(Radar.ground(l) != null, "%s has a radar picture" % map)
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	for u in m.units.values():
		u.stand_by()
	m.set_physics_process(false)
	m.health[m.me] = 60.0
	p.grenades = 0
	p.global_position = m.supplies[0].global_position
	m._run_supplies(0.02)
	equal(m.health[m.me], 60.0 + Supply.HEAL, "a medical kit heals")
	equal(p.grenades, 1, "and hands back a grenade")
	check(not m.supplies[0].visible, "then it is gone")
	m._run_supplies(0.02)
	equal(m.health[m.me], 60.0 + Supply.HEAL, "for everyone")
	m._run_supplies(Supply.AGAIN)
	check(m.supplies[0].visible, "until it comes back")
	m.health[m.me] = Arsenal.HEALTH
	m._run_supplies(0.02)
	check(m.supplies[0].visible, "healthy fighters leave it alone")
	check(Arsenal.FRAG.damage < Arsenal.HEALTH, "one grenade cannot take full health")
	p.grenades = 2
	p.controls_on = true
	p.throw_decoy()
	var flying := get_tree().get_nodes_in_group("grenade")
	check(p.grenades == 1 and flying.size() == 1, "a grenade is thrown")
	p.throw_decoy()
	equal(p.grenades, 1, "not two at once")
	var from: Vector3 = flying[0].global_position
	for f in 60:
		await get_tree().physics_frame
	check(is_instance_valid(flying[0]) and flying[0].global_position.distance_to(from) > 2.0, "it flies")
	for f in 90:
		await get_tree().physics_frame
	check(get_tree().get_nodes_in_group("grenade").is_empty(), "and goes off")


func test_opening_title() -> void:
	for mode in ArenaMatch.MODES:
		var line := ArenaHud.goal_line({"mode": mode, "goal": 40})
		check(line.begins_with(ArenaMatch.MODES[mode].left(4)) and not "%" in line, "%s says what wins" % mode)


func test_awards() -> void:
	var t := {1: {"heads": 5, "best": 6, "dealt": 2000.0, "far": 60.0, "helped": 0, "butts": 0}, 2: {"heads": 4, "best": 2, "dealt": 900.0, "far": 60.0, "helped": 1, "butts": 0}, 3: Awards.NEW.duplicate()}
	var got := Awards.give(t, [1, 2, 3])
	equal(got, {1: "Unstoppable, 6 in one life", 2: "Sharpshooter, 4 headshots"}, "each award goes to the best who has none yet")
	equal(Awards.give({}, [1, 2]), {}, "nobody is praised for nothing")
	equal(Awards.checked({1: "Long shot, 40 m", 9: "x", "a": "b", 2: 5}, {1: {}, 2: {}}), {1: "Long shot, 40 m"}, "odd awards from a host are left out")
	equal(Awards.checked(null, {}), {}, "an older host sends none")


func test_every_ground_has_steps() -> void:
	var seen := {}
	for map in ArenaMatch.MAPS:
		var level: Node = (load("res://levels/%s.tscn" % map) as PackedScene).instantiate()
		for b: StaticBody3D in level.find_children("*", "StaticBody3D", true, false):
			seen[str(b.get_meta("surface", "concrete"))] = true
		if map == "arena_lake":
			check(level.find_children("Static_snow", "StaticBody3D", true, false).is_empty(), "no snow on the summer map")
		level.free()
	for s in seen:
		for i in 4:
			check(Audio.stream("step_%s_%d" % [s, i]) != null, "steps on %s can be heard" % s)
	check(seen.has("metal") and seen.has("concrete"), "containers and paving sound like themselves")
	check(seen.has("wood") and seen.has("grass"), "boards and grass sound like themselves")


func test_close_strike() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 2, "goal": 5, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var foe: Fighter
	for u in m.units.values():
		u.stand_by()
		if u is Fighter:
			foe = u
	m.set_physics_process(false)
	m._safe.clear()
	p.controls_on = true
	p.pitch = 0.0
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	foe.global_position = p.global_position + ahead * 1.5
	await get_tree().physics_frame
	check(Arsenal.BUTT.damage < Arsenal.HEALTH, "one blow cannot take full health")
	p.ammo[p.gun] = 0
	p.strike()
	equal(m.health[foe.uid], Arsenal.HEALTH - 130.0, "a close strike lands, with an empty magazine too")
	p.strike()
	equal(m.health[foe.uid], Arsenal.HEALTH - 130.0, "not twice at once")
	equal(ArenaPlayer.reach_for(p, m, p.cam.global_position, -ahead), [], "nothing behind the player is hit")
	foe.global_position = p.global_position + ahead * 3.0
	equal(ArenaPlayer.reach_for(p, m, p.cam.global_position, ahead), [], "nor out of reach")
	equal(m.mine.shots, 0, "strikes leave the accuracy alone")
	foe.global_position = p.global_position + ahead * 1.5
	p._strike_wait = 0.0
	p.strike()
	equal(m.roster[p.uid].kills, 1, "the second blow takes them down")
	check(Arsenal.gun(Arsenal.BUTT_ID).name == "Close strike", "and it has its own name in the feed")


func test_strike_claims() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 2, "goal": 5, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	var foe := 0
	for u in m.units:
		m.units[u].stand_by()
		if u != m.me:
			foe = u
	m.set_physics_process(false)
	m._safe.clear()
	var peer: int = m.roster[m.me].peer
	m.units[foe].global_position = m.units[m.me].global_position + Vector3(9, 0, 0)
	m.on_hits(peer, Arsenal.BUTT_ID, [[foe, 130.0, false]])
	equal(m.health[foe], Arsenal.HEALTH, "the host refuses a strike from nine metres")
	m._struck.clear()
	m.units[foe].global_position = m.units[m.me].global_position + Vector3(1.5, 0, 0)
	m.on_hits(peer, Arsenal.BUTT_ID, [[foe, 200.0, false]])
	equal(m.health[foe], Arsenal.HEALTH, "and one that is too strong")
	m._struck.clear()
	m.on_hits(peer, Arsenal.BUTT_ID, [[foe, 130.0, false]])
	m.on_hits(peer, Arsenal.BUTT_ID, [[foe, 130.0, false]])
	equal(m.health[foe], Arsenal.HEALTH - 130.0, "accepts an honest one, and not two in a row")


## Somebody runs at 5 m/s and their places arrive late, unevenly, and one in twenty not at all.
func test_even_movement() -> void:
	for line in [[0.0, 0.0], [0.03, 0.05], [0.1, 0.05]]:
		var g := Glide.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var due := []
		var last := INF
		var worst := 0.0
		var behind := 0.0
		for i in 1200:
			var now := i / 60.0
			if i % 3 == 0 and rng.randf() >= line[1]:
				due.append([now + 0.05 + rng.randf() * line[0], now])
			for d in due.filter(func(x): return x[0] <= now):
				g.push(d[1] + 40.0, now, Vector3(d[1] * 5.0, 0, 0), 0.0, 0.0)
				due.erase(d)
			var at := g.show(now, 1.0 / 60.0)
			if at and i > 300:
				worst = maxf(worst, absf((at[0].x - last) * 60.0 - 5.0))
				behind = maxf(behind, now - at[0].x / 5.0)
			if at:
				last = at[0].x
		check(worst < 1.6, "with %d ms of shaking the pace stays even (off by %.2f m/s at worst)" % [line[0] * 1000.0, worst])
		check(behind < 0.05 + 0.09 + line[0] * 1.3, "and they are shown %.0f ms late at most" % (behind * 1000.0))


func test_faint_sun_rays_are_skipped() -> void:
	await Game.start_match({"map": "arena_lake", "mode": "teams", "fighters": 2, "minutes": 5, "day": 0, "seed": 7, "time": "golden", "weather": "clear"})
	var sky := Game.level.living
	await get_tree().process_frame
	var cam := Camera3D.new()
	Game.level.add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.global_position = Vector3(0, 6, 0)
	var sun: Vector3 = sky.state.sun_dir
	cam.look_at(cam.global_position + sun)
	check(not sky.rays(cam).is_empty(), "looking at a low sun shows its rays")
	cam.look_at(cam.global_position + sun.rotated(Vector3.UP, deg_to_rad(78.0)))
	check(sky.rays(cam).is_empty(), "far to the side they are too faint to work out")
	check(Settings.PRESETS.desktop_high.ssr and not Settings.PRESETS.desktop_high.ssr_out and Settings.PRESETS.desktop_ultra.ssr_out, "High mirrors indoors only, Ultra everywhere")


func test_smoke() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 4, "minutes": 5, "skill": 2})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	m.set_physics_process(false)
	for u in m.units.values():
		u.stand_by()
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	var f: Fighter = m.units[foe]
	var a := Vector3(0, 61, 0)
	var b := Vector3(0, 61, -20)
	Smoke.spread(m, Vector3(0, 60, -10))
	var s := m.smokes[0]
	check(not m.hidden(a, b), "smoke needs a moment to open")
	s.age = 3.0
	check(m.hidden(a, b) and m.hidden(b, a), "then it hides both sides from each other")
	check(not m.hidden(a, Vector3(12, 61, -20)), "whoever goes round it sees again")
	check(m.hidden(a, Vector3(0, 61, -10)), "somebody inside is hidden")
	check(not m.hidden(Vector3(0, 61, -10), Vector3(0, 61, -10.8)), "but not from arm's reach")
	p.global_position = Vector3(0, 60, 0)
	f.global_position = Vector3(0, 60, -20)
	f.yaw = PI
	f._foe = 0
	f._look_around(Fighter.SKILL[2])
	equal(f._foe, 0, "bots do not see through it")
	check(not m.calls.make(m.me, f.global_position, foe, 50.0), "nor can anybody be pointed out through it")
	s.age = Smoke.LIFE - 0.3
	f._look_around(Fighter.SKILL[2])
	equal(f._foe, m.me, "when it is gone they do")
	s.free()
	check(m.smokes.is_empty(), "and nothing is left of it")
	# Throwing.
	p.dead = false
	p.smokes = 1
	p._throw_wait = 0.0
	p.throw_smoke()
	equal(p.smokes, 0, "one each life")
	p._throw_wait = 0.0
	p.throw_smoke()
	var thrown := m.get_parent().find_children("*", "Grenade", true, false)
	equal(thrown.size(), 1, "and no more")
	check(not thrown[0].is_in_group("grenade"), "nobody runs from it")
	p.stock_up()
	equal(p.smokes, 1, "a medical kit gives it back")
	# A bot that is badly hurt covers itself.
	f._smokes = 1
	f.health = f.full * 0.3
	for i in 60:
		f._cloak(2.1, p)
	equal(f._smokes, 0, "bots use theirs when badly hurt")
	m.health[m.me] = Arsenal.HEALTH
	m.on_hits(77, Arsenal.SMOKE_ID, [[m.me, 50.0, false]])
	equal(m.health[m.me], Arsenal.HEALTH, "and it never hurts")


func test_match_of_the_day() -> void:
	var seen := {}
	for d in range(20000, 20060):
		var c := Daily.plan(d)
		equal(c, Daily.plan(d), "day %d is the same every time" % d)
		var next := Daily.plan(d + 1)
		check(c.map != next.map and c.mode != next.mode, "the day after differs")
		check(ArenaMatch.checked(c).daily == d and Daily.words(c).length() > 20, "and it can be played")
		seen[c.map + c.mode] = true
	check(seen.size() >= 30, "every map meets every mode in a month")
	var keep := [Profile.path, Profile.coins, Profile.career, Profile.daily]
	Profile.path = "user://unit_daily.cfg"
	Profile.daily = {"day": 0, "row": 0}
	equal([Profile.win_daily(100), Profile.win_daily(100), Profile.win_daily(99)], [100, 0, 0], "a win pays once a day")
	equal([Profile.win_daily(101), Profile.win_daily(102)], [125, 150], "days in a row pay more")
	equal(Profile.win_daily(110), 100, "a gap starts again")
	Profile.daily = {"day": 0, "row": 0}
	Profile.read()
	equal(Profile.daily, {"day": 110, "row": 1}, "it is remembered")
	Profile.daily = {"day": 0, "row": 0}
	await Game.start_match(Daily.plan(Daily.today()))
	var m := Game.level.arena
	m.set_physics_process(false)
	m.on_event("over", {"roster": m.roster, "winner": "team%d" % m.roster[m.me].team if m.teams() else "uid%d" % m.me, "awards": {}})
	equal(m.daily_pay, 100, "winning today's match pays")
	check(m.earned >= 100, "into the coins of the match")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.path = keep[0]
	Profile.coins = keep[1]
	Profile.career = keep[2]
	Profile.daily = keep[3]


func test_addresses() -> void:
	equal(Net.split_address(" 192.168.1.20 "), ["192.168.1.20", Net.PORT], "an address alone uses the game's port")
	equal(Net.split_address("play.example.com:5000"), ["play.example.com", 5000], "an address can name another")
	equal(Net.split_address("fe80::1:20"), ["fe80::1:20", Net.PORT], "the end of an IPv6 address is not a port")
	equal(Net.split_address("[fe80::1]:5000"), ["fe80::1", 5000], "unless brackets say so")
	equal(Net.split_address("10.0.0.2:99999"), ["10.0.0.2:99999", Net.PORT], "a port that cannot exist is not used")


func test_shots_through_walls() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 2, "goal": 5, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	var foe := 0
	for u in m.units:
		m.units[u].stand_by()
		if u != m.me:
			foe = u
	m._safe.clear()
	m._witness._trail.clear()
	var peer: int = m.roster[m.me].peer
	var gun := Arsenal.index_of("kestrel")
	# A wall of our own in open ground, so that the test does not depend on the map.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(8, 12, 0.3)
	wall.add_child(shape)
	Game.level.add_child(wall)
	wall.global_position = Vector3(0, 30, 0)
	var place := func(u: int, at: Vector3) -> void:
		m.units[u].global_position = at
	place.call(m.me, Vector3(0, 30, 5))
	place.call(foe, Vector3(0, 30, -5))
	await get_tree().physics_frame
	await get_tree().physics_frame
	place.call(m.me, Vector3(0, 30, 5))
	place.call(foe, Vector3(0, 30, -5))
	m.on_hits(peer, gun, [[foe, 24.0, false]])
	equal(m.health[foe], Arsenal.HEALTH, "the host refuses a shot through a wall")
	m._witness._refused.clear()
	# They stood in the open half a second ago, and only then ran behind it.
	place.call(foe, Vector3(12, 30, -5))
	m._witness.watch(m.units, 1.0)
	place.call(foe, Vector3(0, 30, -5))
	for i in 4:
		m._witness.watch(m.units, 1.0)
	m.on_hits(peer, gun, [[foe, 24.0, false]])
	equal(m.health[foe], Arsenal.HEALTH - 24.0, "but believes one at somebody who has just reached cover")
	for i in Witness.KEEP:
		m._witness.watch(m.units, 1.0)
	m.on_hits(peer, gun, [[foe, 24.0, false]])
	equal(m.health[foe], Arsenal.HEALTH - 24.0, "and forgets after a second")
	wall.queue_free()


func test_host_leaving() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 6, "skill": 0, "goal": 200})
	var m := Game.level.arena
	m.set_physics_process(false)
	var bot: int = m.roster.keys().filter(func(u): return m.roster[u].bot)[0]
	m.roster[bot].kills = 4
	m.admit(50, "Sam")
	var sam := m.uid_of(50)
	equal(m.team_score(0) + m.team_score(1), 4, "a team keeps the points of a bot whose place is taken")
	m.roster[sam].kills = 7
	m.roster[sam].deaths = 2
	var side: int = m.roster[sam].team
	m.dismiss(50)
	equal([m.humans(), m.roster.size(), m.team_score(0) + m.team_score(1)], [1, 6, 11], "a bot holds the place and the points of somebody who drops out")
	m.admit(51, "Sam")
	var r: Dictionary = m.roster[m.uid_of(51)]
	equal([r.kills, r.deaths, r.team, m.roster.size(), m.team_score(0) + m.team_score(1)], [7, 2, side, 6, 11], "who gets them back on coming back")
	m.admit(52, "Priya")
	m.roster[m.me].kills = 3
	m.time_left = 200.0
	m.earned = 55
	# As if this device were Sam's, and the host had just gone.
	var old: String = m.roster[m.me].name
	m.me = m.uid_of(51)
	Net.after = m.memory()
	var sum := m.team_score(0) + m.team_score(1)
	await Game.start_match(m.config)
	var n := Game.level.arena
	n.set_physics_process(false)
	equal([n.roster[n.me].name, n.roster[n.me].kills, n.roster[n.me].team, n.earned], ["Sam", 7, side, 55], "the new host keeps their own name, score and coins")
	equal([n.roster.size(), n.humans(), n.team_score(0) + n.team_score(1)], [6, 1, sum], "every place and every point is still there")
	check(n.time_left <= 200.0 and n.time_left > 190.0, "and the clock goes on")
	check(Net.after.is_empty(), "which is remembered once only")
	n.admit(60, "Priya")
	n.admit(61, old)
	equal([n.humans(), n.roster[n.uid_of(61)].kills, n.roster.size()], [3, 3, 6], "the others find their places again, the old host too")
	equal(n.roster.values().map(func(x): return x.name).reduce(func(a, x): return a + int(n.roster.values().filter(func(y): return y.name == x).size() > 1), 0), 0, "and nobody shares a name")
	await Game.to_menu()
	await Game.start_match({"map": "arena_yard", "mode": "waves", "waves": 8, "skill": 0})
	m = Game.level.arena
	m.set_physics_process(false)
	m.hold.recall(3)
	Net.after = m.memory()
	await Game.start_match(m.config)
	n = Game.level.arena
	equal([n.hold.number, n.hold.held], [3, 3], "Hold out goes on after the last wave held")
	await Game.to_menu()
	# Who takes over.
	var lan := [[4, "192.168.1.7", true], [2, "10.0.0.5", false], [3, "127.0.0.1", true]]
	equal(Net.usable(lan, 4, "192.168.1.2").map(func(h): return h[0]), [4, 2], "everybody on the network counts the same people, and nobody a copy on the host's own device")
	equal(Net.usable(lan, 3, "127.0.0.1").size(), 3, "that copy can reach them all")
	equal(Net.usable(lan, 9, "play.example.com"), [], "whoever came from outside can reach nobody")
	check(Net.near("172.20.1.1") and not Net.near("172.40.1.1") and not Net.near("81.2.69.160"), "only home addresses are passed on")


func test_showdown() -> void:
	equal(Rounds.verdict([2, 1], [10.0, 500.0]), 0, "more people up takes the round")
	equal(Rounds.verdict([2, 2], [300.0, 420.0]), 1, "then more health")
	equal(Rounds.verdict([0, 0], [0.0, 0.0]), -1, "and nobody, when all went down together")
	var c := ArenaMatch.checked({"mode": "rounds", "rounds": 2, "goal": 60})
	equal(c.goal, 2, "rounds are the goal")
	check(MainMenu.choices_for("rounds").has("rounds") and not MainMenu.choices_for("rounds").has("goal") and not MainMenu.choices_for("teams").has("rounds"), "the menu asks what matters")
	await Game.start_match({"map": "arena_yard", "mode": "rounds", "rounds": 2, "fighters": 6, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	var ours: int = m.roster[m.me].team
	equal([m.rounds.number, m.rounds.up(0), m.rounds.up(1)], [1, 3, 3], "everybody starts the first round")
	var ends := [m.rounds.end_of(0), m.rounds.end_of(1)]
	for u in m.units:
		check(m.units[u].global_position.distance_to(ends[m.roster[u].team]) < m.units[u].global_position.distance_to(ends[1 - m.roster[u].team]), "%s starts at the right end" % m.roster[u].name)
	var foes: Array = m.roster.keys().filter(func(u): return m.enemies(m.me, u))
	var coins := m.earned
	for u in foes:
		m._safe.erase(u)
		m.strike(m.me, u, 999.0, 0, false, Vector3.ZERO)
	check(m._due.is_empty(), "nobody comes back during a round")
	m.rounds.run(0.1)
	equal([m.points[ours], m.rounds.resting, m.over], [1, true, false], "the last side standing takes the round")
	check(m.earned >= coins + Rounds.PAY, "and is paid for it")
	m._safe.erase(m.me)
	m.strike(foes[0], m.me, 999.0, 0, false, Vector3.ZERO)
	check(m.health.has(m.me), "nobody goes down between rounds")
	m.rounds.run(Rounds.REST + 0.1)
	equal([m.rounds.number, m.rounds.up(0), m.rounds.up(1)], [2, 3, 3], "then everybody is back")
	equal(m.rounds.end_of(0), ends[1], "at the other end")
	# Somebody who comes late watches first.
	m.rounds.left = Rounds.LONG - Rounds.LATE - 1.0
	m.admit(50, "Sam")
	var sam := m.uid_of(50)
	check(not m.health.has(sam), "who joins late waits for the next round")
	m._safe.erase(m.me)
	m.strike(foes[1], m.me, 999.0, 0, false, Vector3.ZERO)
	var p := Game.level.player as ArenaPlayer
	var until := Time.get_ticks_msec() + 9000
	while not p.watching and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	check(p.watching and not m.enemies(m.me, p.watching) and not m.units[p.watching].dead, "once down, the view follows a teammate")
	for u in m.health.keys():
		if u != p.watching and not m.enemies(m.me, u):
			m._safe.erase(u)
			m.strike(foes[1], u, 999.0, 0, false, Vector3.ZERO)
	m.rounds.left = 0.05
	m.rounds.run(0.1)
	equal(m.points[1 - ours], 1, "when time is up, the side with more people up takes it")
	m.rounds.run(Rounds.REST + 0.1)
	check(m.health.has(sam), "and the late one is in")
	await get_tree().process_frame
	equal(p.watching, 0, "with the view back in one's own eyes")
	for u in m.roster.keys():
		if m.enemies(m.me, u):
			m._safe.erase(u)
			m.strike(m.me, u, 999.0, 0, false, Vector3.ZERO)
	m.rounds.run(0.1)
	check(m.over and m.did_win(), "enough rounds win the match")
	await Game.to_menu()


func test_star() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 6, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	equal(m.star(), 0, "nobody is the star of a match without takedowns")
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	m.roster[foe].kills = 9
	m.roster[m.me].kills = 4
	m.winner = "team%d" % m.roster[m.me].team
	equal(m.star(), m.me, "the star comes from the side that won")
	m.winner = "draw"
	equal(m.star(), foe, "or is the best of all after a draw")
	m.over = true
	Game.mode = Game.Mode.DEBRIEF
	Game.show_star(foe)
	await get_tree().process_frame
	var turn: StarTurn = Game.level.find_children("*", "StarTurn", false, false)[0]
	check(turn.cam.current, "the camera goes to them")
	var world := Game.level.get_world_3d().direct_space_state
	check(world.intersect_ray(PhysicsRayQueryParameters3D.create(turn.cam.global_position, turn.global_position + Vector3.UP * 1.3, 1)).is_empty(), "with nothing in the way")
	(Game._screen as StarScreen)._left = 0.01
	await get_tree().process_frame
	await get_tree().process_frame
	check(Game._screen is MatchScreen, "and then the results come")
	await Game.to_menu()


func test_quick_messages() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 6, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	var box: ChatBox = Game._chat
	box._lines.clear()
	box.open()
	check(box._card.visible, "opening the chat offers phrases")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_3
	key.unicode = 51
	box._input(key)
	equal(box._lines[-1][1], ChatBox.QUICK[2], "a number sends one")
	check(not box.typing() and not box._card.visible, "and closes the chat")
	box.open()
	box._entry.text = "at "
	box._input(key)
	check(box.typing(), "a number inside a sentence is just a number")
	box.close()
	m.calls.list.clear()
	box.quick(0)
	check(m.calls.list.has(m.me) and m.calls.list[m.me].at.distance_to(Game.level.player.global_position) < 0.1, "asking for help calls the team over")
	check(m.units.values().any(func(u): return u is Fighter and u._order_left > 0.0), "and a bot sets off")
	await Game.to_menu()


func test_attacking_together() -> void:
	await Game.start_match({"map": "arena_town", "mode": "rounds", "fighters": 8, "skill": 1})
	var m := Game.level.arena
	await get_tree().physics_frame
	await get_tree().physics_frame
	m.set_physics_process(false)
	var foes: int = 1 - m.roster[m.me].team
	m.assault._begin(foes)
	var plan: Dictionary = m.assault._plan[foes]
	check(not plan.is_empty() and plan.at.size() >= Assault.LEAST, "bots who are free plan together")
	if plan.is_empty():
		return
	check(not m.enemies(plan.foe, m.me), "against somebody on the other side")
	var who: Array = plan.at.keys()
	for u in who:
		check(m.units[u]._order_left > 0.0 and m.units[u]._order.distance_to(plan.at[u]) < 6.0, "each goes to a place to wait")
	m.assault._follow(foes, 0.1)
	check(not m.assault._plan[foes].is_empty(), "and waits for the others")
	for u in who:
		m.units[u].global_position = plan.at[u]
	m.assault._follow(foes, 0.1)
	check(m.assault._plan[foes].is_empty(), "until all are there")
	var goal: Vector3 = m.units[plan.foe].global_position
	check(who.all(func(u): return m.units[u]._order.distance_to(goal) < 8.0), "then they go in at once")
	await Game.start_match({"map": "arena_yard", "mode": "zones", "fighters": 4, "skill": 1})
	check(Game.level.arena.assault == null, "where places count, bots go for the places")
	await Game.to_menu()


func test_gun_sounds() -> void:
	for b in ["Guns", "Far"]:
		var i := AudioServer.get_bus_index(b)
		check(i > AudioServer.get_bus_index("Effects") and AudioServer.get_bus_send(i) == &"Effects", b + " follows the effects volume")
	await Game.start_match({"map": "arena_hall", "mode": "solo", "fighters": 2, "skill": 0})
	Game.level.arena.set_physics_process(false)
	for i in 40:
		await get_tree().physics_frame
	check(Audio._roofed, "a hall sounds like one")
	var cam := Game.level.player.cam
	Audio.shot_at("gun_rifle", cam.global_position - cam.global_basis.z * 0.5)
	equal(Audio._guns[wrapi(Audio._next_gun - 1, 0, 24)].bus, &"Guns", "a shot nearby is clear")
	Audio.shot_at("gun_rifle", cam.global_position + Vector3.DOWN * 9.0)
	equal(Audio._guns[wrapi(Audio._next_gun - 1, 0, 24)].bus, &"Far", "one behind a floor is dull")
	var next := Audio._next_gun
	Audio.shot_at("gun_rifle", cam.global_position + Vector3.RIGHT * 400.0)
	check(not Audio._guns[next].playing, "one from another valley is not heard")
	await Game.to_menu()


func test_muting() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "solo", "fighters": 2, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	var a := m._enlist("Sam", 50, false)
	var b := m._enlist("sam", 51, false)
	equal([m.roster[a].name, m.roster[b].name], ["Sam", "sam 2"], "two people with one name are told apart")
	var box: ChatBox = Game._chat
	box._lines.clear()
	box._send("/mute SAM")
	equal(box._lines.size(), 1, "muting answers, and is not sent to anybody")
	Game.pause()
	var menu := Game._screen as PauseMenu
	equal(menu._others().map(func(p): return p[1]), ["Sam", "sam 2"], "the pause menu lists the people, not the bots or oneself")
	menu._people()
	var mutes := menu._list.find_children("*", "Button", true, false).filter(func(x): return x.text in ["Mute", "Unmute"])
	equal(mutes.map(func(x): return x.text), ["Unmute", "Mute"], "and shows who is muted")
	mutes[1].pressed.emit()
	check(box.muted.has("sam 2"), "its button mutes")
	mutes[1].pressed.emit()
	check(not box.muted.has("sam 2"), "and takes it back")
	Net.remove(m.me)
	check(m.roster.has(m.me), "the host cannot remove themselves")
	Game.resume()
	Net.chatted.emit("Sam", "one", Color.WHITE)
	Net.chatted.emit("sam 2", "two", Color.WHITE)
	equal(box._lines.map(func(l): return l[1]).slice(1), ["two"], "only that person goes quiet")
	box._send("/unmute sam")
	Net.chatted.emit("Sam", "three", Color.WHITE)
	equal(box._lines[-1][1], "three", "and can be heard again")
	box._send("/mute nobody")
	check(box.muted.is_empty(), "a name that is not here mutes nobody")
	await Game.to_menu()


func test_hold_out() -> void:
	var c := ArenaMatch.checked({"mode": "waves", "waves": 2, "goal": 60})
	equal([c.goal, c.fighters], [2, Net.MAX_PLAYERS], "Hold out counts waves")
	equal(ArenaMatch.checked(c), c, "settings stay the same on a guest")
	check(Waves.health(1) < 130.0 and Waves.health(20) <= Arsenal.HEALTH, "attackers start weak and never pass people")
	check(Waves.size(5) > Waves.size(1) and Waves.size(1, 4) > Waves.size(1), "waves grow, and with more people")
	check(not MainMenu.choices_for("waves").has("goal") and not MainMenu.choices_for("teams").has("waves"), "the menu asks what matters")
	await Game.start_match({"map": "arena_yard", "mode": "waves", "waves": 2, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	for u in m.units.values():
		u.stand_by()
	var squad := m.roster.keys().filter(func(u): return m.roster[u].team == 0)
	equal(squad.size(), Waves.SQUAD, "bots fill the squad")
	check(m.roster[m.me].team == 0 and m.hold.up(1) == 0, "nobody attacks at first")
	equal(m.listed().size(), Waves.SQUAD, "tables list the squad alone")
	var run := func(s: float):
		var now := Game.level.arena
		for i in int(s * 10.0):
			if not now.over:
				now.hold.run(0.1)
				for u in now.units.values():
					u.stand_by()
				for u in now._safe:
					now._safe[u] = 0.0
	run.call(Waves.REST + 4.0)
	equal(m.hold.number, 1, "the first wave comes")
	equal(m.hold.up(1), Waves.at_once(1), "a few at a time")
	var foe: int = m.hold.attackers().filter(func(u): return m.health.has(u))[0]
	equal(m.health[foe], Waves.health(1), "with less health")
	equal(m.units[foe].health, m.health[foe], "and their bar agrees")
	var friend: int = squad.filter(func(u): return u != m.me)[0]
	m.strike(foe, friend, 999.0, 2, false, Vector3.ZERO)
	check(m._due.get(friend, 0.0) == Waves.BACK, "the squad comes back later than usual")
	var before := m.earned
	for i in 40:
		for u in m.hold.attackers():
			if m.health.has(u):
				m.strike(m.me, u, 999.0, 2, false, Vector3.ZERO)
		run.call(0.7)
		if m.hold.held:
			break
	equal(m.hold.held, 1, "the wave is held once all are down")
	equal(m.roster[m.me].kills, Waves.size(1), "exactly that many came")
	check(m.earned >= before + Waves.PAY and Profile.career.waves >= 1, "it pays, and the record remembers")
	check(m.health.has(friend) and not m.units[friend].dead, "everyone stands again")
	run.call(Waves.REST + 1.0)
	equal(m.hold.number, 2, "then the next one")
	m.hold._coming = 0
	for u in m.hold.attackers():
		if m.health.has(u):
			m.strike(m.me, u, 999.0, 2, false, Vector3.ZERO)
	run.call(0.2)
	check(m.over and m.did_win(), "holding every wave wins")
	await Game.start_match({"map": "arena_yard", "mode": "waves", "waves": 8, "skill": 0})
	m = Game.level.arena
	m.set_physics_process(false)
	m.hold.number = Waves.HEAVY_EVERY - 1
	run.call(Waves.REST + 0.1)
	m.hold._coming = 1
	run.call(1.0)
	var big: Fighter = m.units.get(m.hold.heavy)
	check(big != null and big.heavy and m.health[big.uid] == Waves.heavy_health(1) and big.gun == Arsenal.index_of("avalanche"), "a fourth wave ends with a heavy attacker")
	check(big.body.scale.x > 1.1 and big.head_point().y - big.global_position.y > 1.7, "who is larger, head and all")
	before = m.earned
	m.strike(m.me, big.uid, 599.0, 2, false, Vector3.ZERO)
	check(m.health.has(big.uid), "and takes a lot")
	m.strike(m.me, big.uid, 2.0, 2, false, Vector3.ZERO)
	check(not m.health.has(big.uid) and m.earned >= before + Waves.HEAVY_PAY, "and pays more")
	for u in m.hold.attackers():
		if m.health.has(u):
			m.strike(m.me, u, 999.0, 2, false, Vector3.ZERO)
	run.call(Waves.REST + 4.0)
	check(m.hold.heavy == 0 and not big.heavy and is_equal_approx(big.body.scale.x, 1.0), "the next wave has an ordinary fighter in that place")
	await Game.start_match({"map": "arena_yard", "mode": "waves", "waves": 2, "skill": 0})
	m = Game.level.arena
	m.set_physics_process(false)
	squad = m.roster.keys().filter(func(u): return m.roster[u].team == 0)
	run.call(Waves.REST + 1.0)
	foe = m.hold.attackers().filter(func(u): return m.health.has(u))[0]
	for u in squad:
		m.strike(foe, u, 999.0, 2, false, Vector3.ZERO)
	run.call(0.2)
	check(m.over and not m.did_win(), "it is lost when the whole squad is down at once")
	await Game.to_menu()


func test_flags() -> void:
	equal(ArenaMatch.checked({"mode": "flags", "flags": 5, "goal": 60}).goal, 5, "Capture the flag counts flags")
	for map in ArenaMatch.MAPS:
		await Game.start_match({"map": map, "mode": "flags", "flags": 2, "fighters": 4, "minutes": 5, "skill": 0})
		var m := Game.level.arena
		var f := m.flags
		m.set_physics_process(false)
		for u in m.units.values():
			u.stand_by()
		var me := m.me
		var side: int = m.roster[me].team
		var friend: int = m.roster.keys().filter(func(u): return u != me and not m.enemies(me, u))[0]
		var foe: int = m.roster.keys().filter(func(u): return m.enemies(me, u))[0]
		check(f.homes[0].distance_to(f.homes[1]) > 20.0, "%s: the flags stand far apart (%.0f m)" % [map, f.homes[0].distance_to(f.homes[1])])
		var far := true
		for i in 20:
			far = far and m._pick_spawn(me).origin.distance_to(f.homes[side]) >= 4.0
		check(far, "nobody starts on a flag")
		check(m.respawn() > ArenaMatch.RESPAWN, "losing a fight leaves the way open for a while")
		for u in m.units.values():
			u.global_position = Vector3(0, 60, 0)
		f.run(0.1)
		equal(f.holder, [0, 0], "nobody has one at first")
		m.units[me].global_position = f.homes[1 - side]
		f.run(0.1)
		check(f.holder[1 - side] == me and f.carrying(me) and not f.home[1 - side], "you take theirs by reaching it")
		m._safe[me] = 0.0
		m.health[me] = 200.0
		m.strike(foe, me, 100.0, 2, false, Vector3.ZERO)
		check(is_equal_approx(m.health[me], 200.0 - 100.0 * Flags.TOUGH), "whoever carries it takes less damage")
		m._safe[me] = 0.0
		m.units[me].global_position = f.homes[side].lerp(f.homes[1 - side], 0.02) + Vector3(0, 0.1, 6.0)
		m.strike(foe, me, 999.0, 2, false, Vector3.ZERO)
		f.run(0.1)
		check(f.holder[1 - side] == 0 and not f.home[1 - side], "it falls with you")
		m._spawn(me)
		m.units[me].global_position = Vector3(0, 60, 0)
		m.units[foe].global_position = f.at[1 - side]
		f.run(0.1)
		check(f.home[1 - side], "their team returns it by touching it")
		m.units[foe].global_position = Vector3(0, 60, 0)
		var coins := m.earned
		m.units[me].global_position = f.homes[1 - side]
		f.run(0.1)
		m.units[me].global_position = f.homes[side]
		f.run(0.1)
		check(m.team_score(side) == 1 and f.home[1 - side] and m.earned >= coins + Flags.PAY and m.mine.flags == 1, "carrying it home scores and pays")
		m.units[me].global_position = Vector3(0, 60, 0)
		m.units[friend].global_position = f.homes[1 - side]
		f.run(0.1)
		m._drop(friend)
		f.run(0.1)
		check(f.holder[1 - side] == 0, "someone who leaves does not take it along")
		if not f.home[1 - side]:
			for i in 210:
				f.run(0.1)
			check(f.home[1 - side], "a flag nobody touches goes home by itself")
		m.units[me].global_position = f.homes[1 - side]
		f.run(0.1)
		m.units[me].global_position = f.homes[side]
		f.run(0.1)
		check(m.over and m.did_win(), "enough flags win")
	await Game.to_menu()


func test_callouts() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 6, "minutes": 5, "skill": 2})
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	m.set_physics_process(false)
	for u in m.units.values():
		u.stand_by()
	for i in 3:
		await get_tree().physics_frame
	var me := m.me
	var friends: Array = m.roster.keys().filter(func(u): return u != me and not m.enemies(me, u))
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(me, u))[0]
	# High over the yard, so nothing is in the way.
	for u in m.units:
		m.units[u].global_position = Vector3(0, 60 + u * 6, 60)
	p.global_position = Vector3(0, 60, 0)
	m.units[foe].global_position = Vector3(0, 60, -20)
	# The camera only follows on the next drawn frame, so it is put there by hand.
	p.cam.global_position = Vector3(0, 61.6, 0)
	p.cam.look_at(m.units[foe].aim_point())
	equal(m.calls.pick(p)[1], foe, "the crosshair finds the enemy it is on")
	p.cam.look_at(Vector3(20, 70, -20))
	check(m.calls.pick(p).is_empty(), "the sky is no place to point at")
	for u in friends:
		m.units[u].global_position = Vector3(friends.find(u) * 3.0, 60, 5)
		m.units[u].driven = true
		m.units[u]._unseen = 99.0
		# Whatever they saw before the test began does not count.
		m.units[u]._foe = 0
		m.units[u]._hold = 0.0
		m.units[u].health = m.units[u].full
	check(m.calls.make(me, m.units[foe].global_position, foe, 10.0), "an enemy in sight can be marked")
	check(m.calls.on(me, foe), "and shows")
	check(friends.all(func(u): return m.units[u]._unseen < 1.0), "bots on the team learn where")
	check(not m.calls.make(me, Vector3(0, 60, 0), 0, 10.2), "not twice at once")
	m.calls.run(0.1)
	check(m.heard.has(foe), "the radar shows a marked enemy")
	m.calls.run(Callouts.FOE_TIME)
	check(not m.calls.on(me, foe), "it wears off")
	check(not m.calls.make(me, Vector3(0, 60, 0), friends[0], 20.0), "team mates cannot be marked")
	check(not m.calls.make(me, Vector3(900, 0, 0), 0, 20.0) and not m.calls.make(me, Vector3(NAN, 0, 0), 0, 20.0), "nor places out of reach")
	p.global_position = m._level.spawns[0].origin
	var at: Vector3 = m._level.spawns[1].origin
	if at.distance_to(p.global_position) > Callouts.REACH:
		at = p.global_position
	check(m.calls.make(me, at, 0, 30.0), "a place can be marked")
	equal(friends.filter(func(u): return m.units[u]._order_left > 0.0).size(), Callouts.GOING, "two bots set off")
	# Behind a wall.
	m.units[foe].global_position = Vector3(0, -40, 0)
	check(not m.calls.make(me, Vector3(0, -40, 0), foe, 40.0), "nobody is marked through the ground")
	m.units[foe].global_position = Vector3(0, 60, -20)
	p.global_position = Vector3(0, 60, 0)
	m.calls.make(me, Vector3.ZERO, foe, 50.0)
	var coins := m.earned
	m._safe.clear()
	m.strike(friends[0], foe, 9999.0, 0, false, Vector3.ZERO)
	equal(m.earned, coins + Callouts.PAY, "a marked enemy taken down by the team pays a little")
	m.calls.run(0.1)
	check(m.calls.list.is_empty(), "and the mark goes with them")
	check(InputMap.has_action("mark") and Settings.ACTION_NAMES.has("mark"), "it has a key that can be changed")
	await Game.to_menu()


func test_zones() -> void:
	for map in ArenaMatch.MAPS:
		var level: Level = (load("res://levels/%s.tscn" % map) as PackedScene).instantiate()
		var at := ArenaMatch.zone_places(level.spawns, ArenaMatch.MAPS[map].centre)
		check(absf(at[1].distance_to(at[0]) - at[1].distance_to(at[2])) < 11.0, "%s: the middle zone is fair (%.0f and %.0f m)" % [map, at[1].distance_to(at[0]), at[1].distance_to(at[2])])
		var apart := minf(at[0].distance_to(at[1]), minf(at[1].distance_to(at[2]), at[0].distance_to(at[2])))
		check(at.size() == 3 and apart > ArenaMatch.ZONE_REACH * 2.0, "%s: zones do not touch (%.0f m apart)" % [map, apart])
		level.free()
	await Game.start_match({"map": "arena_hall", "mode": "zones", "fighters": 4, "goal": 10, "minutes": 5, "skill": 0})
	var m := Game.level.arena
	m.set_physics_process(false)
	for i in 60:
		var s: Transform3D = m._pick_spawn(m.me)
		check(m.zones.all(func(z): return z.distance_to(s.origin) > ArenaMatch.ZONE_REACH), "nobody starts inside a zone")
	for u in m.units.values():
		u.stand_by()
		u.global_position = Vector3(0, 60, 0)
	m.grip = [0.0, 0.0, 0.0]
	m.owners = [-1, -1, -1]
	var side: int = m.roster[m.me].team
	var foe: int = m.roster.keys().filter(func(u): return m.enemies(m.me, u))[0]
	var run := func(s: float):
		for i in int(s * 10.0):
			if not m.over:
				m._run_zones(0.1)
	equal(m.owners, [-1, -1, -1], "zones start free")
	m.units[m.me].global_position = m.zones[1]
	run.call(ArenaMatch.ZONE_TAKE * 0.5)
	equal(m.owners[1], -1, "taking a zone needs time")
	var coins := m.earned
	run.call(ArenaMatch.ZONE_TAKE * 0.7)
	equal(m.owners[1], side, "standing in a zone takes it")
	equal(m.earned - coins, Wardrobe.PAY.zone, "and pays coins once")
	run.call(ArenaMatch.ZONE_PAY + 0.3)
	check(m.team_score(side) >= 1 and m.team_score(1 - side) == 0, "holding a zone scores")
	m.units[foe].global_position = m.zones[1]
	run.call(ArenaMatch.ZONE_TAKE * 3.0)
	equal(m.owners[1], side, "nobody takes a zone while both teams are in it")
	m.units[m.me].global_position = Vector3(0, 60, 0)
	run.call(ArenaMatch.ZONE_TAKE * 1.3)
	equal(m.owners[1], -1, "an enemy frees the zone first")
	run.call(ArenaMatch.ZONE_TAKE)
	equal(m.owners[1], 1 - side, "then takes it")
	run.call(ArenaMatch.ZONE_PAY * 10.5)
	check(m.over and not m.did_win() and m.team_score(1 - side) == 10, "enough points end the match")


func _level_spawns_ok() -> bool:
	var space := Game.level.get_world_3d().direct_space_state
	for s in Game.level.spawns:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = s.origin + Vector3.UP
		q.collision_mask = 1
		if not space.intersect_point(q).is_empty():
			print("blocked spawn ", s.origin)
			return false
	return Game.level.spawns.size() >= Net.MAX_PLAYERS


func test_yard_spawns() -> void:
	await Game.start_match({"map": "arena_yard", "mode": "solo", "fighters": 12})
	check(_level_spawns_ok(), "yard spawn points are clear of walls")
	equal(Game.level.arena.roster.size(), 12, "a full match fits")
	Game.pause()
	check(get_tree().paused, "a match against bots pauses")
	Game.resume()
	check(Game.level.player.controls_on, "and resumes")


# --- sky and weather -----------------------------------------------------------------------

func test_climate_is_the_same_everywhere() -> void:
	var p := Climate.plan({"time": "midday", "day": 12, "weather": "changing", "seed": 12345})
	var over_wire: Dictionary = bytes_to_var(var_to_bytes(ArenaMatch.checked(ArenaMatch.DEFAULT.merged(p, true))))
	for t in [0.0, 61.7, 210.3, 477.0]:
		equal(Climate.at(p, t, 0.4), Climate.at(Climate.plan(over_wire), t, 0.4), "host and guest work out the same sky at %d s" % t)
		equal(Climate.strike_at(p, t), Climate.strike_at(Climate.plan(over_wire), t), "and the same lightning at %d s" % t)
	var other := Climate.plan({"weather": "changing", "seed": 777})
	var differs := false
	for n in 12:
		differs = differs or Climate.spell(p, n) != Climate.spell(other, n)
	check(differs, "another match gets other weather")


func test_climate_refuses_nonsense() -> void:
	for bad in [{"time": "tea", "day": -5, "weather": 9, "seed": "x"}, {"time": null, "day": 1e12, "weather": "hail", "seed": -4}, {}, {"day": "fast"}]:
		var p := Climate.plan(bad)
		check(p.time in Climate.TIMES and p.weather in Climate.WEATHER_NAMES and p.day >= 0 and p.day <= 240 and p.seed >= 0, "a bad plan is repaired: %s" % bad)
		check(is_finite(Climate.at(p, 30.0).haze), "and gives a sky")


func test_climate_never_jumps() -> void:
	for seed_n in 6:
		var p := Climate.plan({"time": "golden", "day": 12, "weather": "changing", "seed": seed_n})
		var was := Climate.at(p, 0.0)
		var worst := 0.0
		for i in 2400:
			var s := Climate.at(p, (i + 1) * 0.5)
			for k in ["haze", "cover", "rain", "wind", "lift", "power", "wet", "moon", "stars", "expose"]:
				worst = maxf(worst, absf(s[k] - was[k]))
			for k in ["zenith", "horizon", "fog", "ambient"]:
				worst = maxf(worst, absf(s[k].r - was[k].r) + absf(s[k].g - was[k].g) + absf(s[k].b - was[k].b))
			was = s
		check(worst < 0.09, "half a second never changes the sky by much (seed %d, %.3f)" % [seed_n, worst])


func test_climate_times() -> void:
	for t in Climate.TIMES:
		var s := Climate.at(Climate.plan({"time": t, "day": 0, "weather": "clear"}), 500.0)
		var up: bool = t in ["morning", "midday", "golden", "sunset"]
		equal(s.sun_dir.y > 0.0, up, "the sun is %s at %s" % ["up" if up else "down", t])
		check(absf(s.hour - Climate.TIMES[t]) < 0.001, "a still sky stays at " + t)
	var night := Climate.at(Climate.plan({"time": "night", "day": 0, "weather": "clear"}), 0.0)
	check(night.moon > 0.5 and night.stars > 0.9 and night.dark > 0.9, "a clear night has a moon, stars and lamps")
	var storm := Climate.at(Climate.plan({"time": "night", "day": 0, "weather": "storm"}), 0.0)
	check(storm.stars < 0.1 and storm.rain > 0.5 and storm.wet > 0.9, "a storm hides them and soaks the ground")


func test_climate_is_fair() -> void:
	for t in Climate.TIMES:
		for w in Climate.WEATHER:
			var s := Climate.at(Climate.plan({"time": t, "day": 0, "weather": w}), 0.0)
			check(Climate.sight(s) >= 32.0, "someone 32 m away can be seen: %s, %s" % [t, w])
			check(exp(-s.haze * 40.0) > 0.25, "fog leaves shapes at 40 m: %s, %s" % [t, w])


func test_lightning() -> void:
	var p := Climate.plan({"time": "midday", "day": 0, "weather": "storm", "seed": 3})
	var seen := {}
	for i in 1200:
		var s := Climate.strike_at(p, i * 0.25)
		if s:
			seen[s.slot] = true
			check(s.ago >= 0.0 and s.far >= 300.0, "a strike is in the past and at a distance") if i % 200 == 0 else null
	check(seen.size() > 12 and seen.size() < 34, "a storm of five minutes has many strikes, but never a strobe (%d)" % seen.size())
	equal(Climate.strike_at(Climate.plan({"weather": "clear"}), 50.0), {}, "none from a clear sky")
