extends Node
## Takes the same pictures every time, so two versions of the graphics can be compared side by side.
## Args: --tool=look --out=FOLDER --set=hall|yard|cover|stores|menu  (with --fixed-fps 60 and --render-scale=1)

const VIEWS := {
	"hall": [[14, 1.7, 6, -60, 0], [22, 5.7, 18, -90, -8], [13, 1.7, 25, 23, 0]],
	"cover": [[3.6, 1.7, -13.0, 312, -4], [-11.5, 1.7, -1.5, 75, 6], [-12.0, 1.7, 20.5, 52, -6], [-23.5, 1.7, -14.8, 200, 6], [-18.5, 1.7, 6.5, 40, 0], [-31.0, 1.7, -3.0, 235, 8]],
	"stores": [[12.0, 1.7, 11.0, -40, -4], [10.0, 1.7, 4.0, 60, 0], [22.0, 1.7, 6.0, 110, 0]],
	"yard": [[0, 1.9, 24, 0, 2], [-22, 1.9, -6, -90, 0], [10, 1.8, -14, 150, 3]],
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
	await Game.start_match({"map": "arena_" + {"cover": "yard", "stores": "hall"}.get(set_name, set_name), "fighters": 4, "mode": "teams"})
	Game._ui.visible = false
	var p := Game.level.player
	p.invulnerable = true
	p.controls_on = false
	p.set_physics_process(false)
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


func _shot(id: String) -> void:
	await get_tree().create_timer(1.5).timeout
	RenderingServer.render_loop_enabled = true
	# Occlusion is worked out a frame behind, so the first frames after a jump may miss things.
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	print("shot ", id)
	RenderingServer.render_loop_enabled = false
