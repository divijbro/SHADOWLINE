extends Node
## Takes the same pictures every time, so two versions of the graphics can be compared side by side.
## Args: --tool=look --out=FOLDER --set=hall|yard|lake|cover|stores|menu [--sky=TIME:WEATHER,...] [--clock=SECONDS]  (with --fixed-fps 60 and --render-scale=1)

const VIEWS := {
	"town": [[0, 2.9, 24.5, 0, 4], [-5, 5.9, -2.2, 200, -4], [-13.8, 6.4, 16.0, -80, 2], [-30, 2.9, 22.0, -5, 4], [-10, 5.9, -7.0, -75, 6], [-25.0, 2.9, 17.5, -70, 0], [15.4, 5.9, -10.2, -50, 0], [0, 5.9, -20, 180, 3], [30, 2.9, 24.5, 80, 2]],
	"boathouse": [[-23.0, 2.2, 7.0, -30, -6], [-17.0, 2.2, 6.0, 150, -6]],
	"school": [[-24.8, 5.9, -16.4, -70, -2], [-15.4, 5.9, -17.6, 50, -2]],
	"crates": [[-9.5, 4.2, 21.8, 125, -14]],
	"cases": [[-7.8, 1.9, -11.6, 60, -12]],
	"rooms": [[-21.5, 1.75, -1.0, -10, -4], [-17.6, 1.75, 1.0, 150, -4]],
	"fuel": [[0.8, 2.9, 8.5, 0, -8], [8.1, 2.9, 15.0, 180, -8]],
	"aerial": [[-40, 32, 44, -40, -32], [36, 26, -30, 130, -30]],
	"hall": [[21.0, 5.7, 17.4, 200, 6], [14, 1.7, 6, -60, 0], [22, 5.7, 18, -90, -8], [13, 1.7, 25, 23, 0]],
	"cover": [[3.6, 1.7, -13.0, 312, -4], [-11.5, 1.7, -1.5, 75, 6], [-12.0, 1.7, 20.5, 52, -6], [-23.5, 1.7, -14.8, 200, 6], [-18.5, 1.7, 6.5, 40, 0], [-31.0, 1.7, -3.0, 235, 8]],
	"stores": [[12.0, 1.7, 11.0, -40, -4], [10.0, 1.7, 4.0, 60, 0], [22.0, 1.7, 6.0, 110, 0]],
	"lake": [[-3, 2.6, 13.5, -8, 1], [-22.5, 1.9, -9.0, -80, 2], [12.5, 2.0, 24.0, 40, 3], [-6, 2.7, -6.0, 20, 2], [-26.0, 2.4, 8.0, -70, 0], [0, -0.45, -14.0, 20, 5], [10.5, 2.2, 6.5, -62, 1], [-27.0, 2.2, 6.0, -90, 0], [-20.6, 2.2, 6.0, 90, 0]],
	"port": [[-24, 1.7, 17.5, -40, 6], [-30, 1.7, -17, -75, 8], [0, 4.4, -1.6, 180, -4], [0, 1.7, 9.6, 0, 8], [-9, 1.7, 13, -100, 0], [24, 1.7, 0.5, 60, 4], [-16, 1.7, -14, -110, 2], [-12.5, 4.4, -3.5, -90, -2], [1.5, 1.8, 10.2, 8, 12]],
	"yard": [[0, 1.9, 24, 0, 2], [-22, 1.9, -6, -90, 0], [10, 1.8, -14, 150, 3], [-27.0, 1.9, 0.0, -90, 0], [-20.6, 1.9, 0.0, 90, 0]],
}
var _out := ""


func _ready() -> void:
	_out = Settings.args.get("out", "user://look")
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	var set_name: String = Settings.args.get("set", "hall")
	if set_name == "menu":
		await Game.to_menu()
		await _shot("menu")
		for q in Game._ui.find_children("*", "MainMenu", true, false) + ([Game._screen] if Game._screen is MainMenu else []):
			q._daily()
			await _shot("menu_daily")
			q._setup(false)
			await _shot("menu_match")
			q._sky(false)
			await _shot("menu_sky")
			break
		Profile.coins = 640
		Profile.owned = {"outfit": ["field", "olive"], "finish": ["factory"]}
		var locker := LockerPanel.new()
		Game._ui.add_child(locker)
		locker._turn = 0.5
		for pick in [[1, 0], [2, 7], [4, 3]]:
			locker._try_on("finish", Wardrobe.FINISHES[pick[1]])
			locker._doll.wear(pick)
			await _shot("locker_%d" % pick[0])
		get_tree().quit()
		return
	await Game.start_match({"map": "arena_" + {"cover": "yard", "rooms": "yard", "cases": "yard", "crates": "town", "school": "town", "boathouse": "lake", "stores": "hall", "aerial": "town", "fuel": "town"}.get(set_name, set_name), "fighters": 4, "mode": "teams", "day": 0, "time": _sky(0)[0], "weather": _sky(0)[1], "seed": 7})
	Game._ui.visible = false
	var p := Game.level.player
	p.invulnerable = true
	p.controls_on = false
	p.set_physics_process(false)
	if Settings.args.has("bare"):  # places only, for the loading pictures
		p._tool_shown = false
	var bots: Array = Game.level.arena.units.values().filter(func(u): return u is Fighter)
	for b in bots:
		b.stand_by()
	if Settings.args.has("no-occlusion"):
		get_viewport().use_occlusion_culling = false
	if Settings.args.has("lod"):
		get_viewport().mesh_lod_threshold = float(Settings.args.lod)
	var i := 0
	for v in VIEWS[set_name]:
		if Settings.args.has("view") and int(Settings.args.view) != i:
			i += 1
			continue
		p.global_position = Vector3(v[0], v[1] - 1.66, v[2])
		p.reset_physics_interpolation()
		p.yaw = deg_to_rad(v[3])
		p.pitch = deg_to_rad(v[4])
		if Settings.args.has("sky"):
			for k in str(Settings.args.sky).split(",").size():
				var living := Game.level.living
				living.plan.time = _sky(k)[0]
				living.plan.weather = _sky(k)[1]
				living.target = -1.0
				living._painted = -100.0
				living.clock = float(Settings.args.get("clock", 40.0))
				await _shot("%s_%d_%s_%s" % [set_name, i, _sky(k)[0], _sky(k)[1]])
		else:
			await _shot("%s_%d" % [set_name, i])
		i += 1
	if Settings.args.has("view"):
		get_tree().quit()
		return
	# Fighters up close, in front of the last view.
	p.visible = false
	var fwd := -p.global_basis.z.rotated(Vector3.UP, 0.0)
	fwd = Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var right := fwd.cross(Vector3.UP)
	for k in mini(bots.size(), 3):
		bots[k].set_physics_process(false)
		bots[k].global_position = p.global_position + fwd * (3.4 + k * 0.5) + right * (k - 1) * 1.25
		bots[k].reset_physics_interpolation()
		bots[k].body.rotation.y = p.yaw + PI + (k - 1) * 0.6 if "body" in bots[k] else 0.0
	await _shot(set_name + "_fighters")
	get_tree().quit()


## The k-th sky asked for on the command line, as [time, weather].
func _sky(k: int) -> Array:
	var one: String = str(Settings.args.get("sky", "golden:clear")).split(",")[k]
	return [one.get_slice(":", 0), one.get_slice(":", 1)]


func _shot(id: String) -> void:
	await get_tree().create_timer(1.5).timeout
	if Settings.args.has("timing"):
		print(Time.get_ticks_msec(), " waited")
	RenderingServer.render_loop_enabled = true
	# Occlusion is worked out a frame behind, so the first frames after a jump may miss things.
	for i in 4:
		await get_tree().process_frame
		if Settings.args.has("timing"):
			print(Time.get_ticks_msec(), " frame ", i)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	print("shot ", id)
	RenderingServer.render_loop_enabled = false
