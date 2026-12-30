extends Node
## Graphics benchmark: eight fixed tests, each measured for average speed, evenness and memory.
## Offscreen: display presentation and vertical sync are excluded.
## Args: --tool=bench --preset=P [--seconds=2] [--pictures=FOLDER] [--only=outdoor,indoor] --out=FILE.json

## Test: [map, x, y, z, yaw, pitch, what is set up in front of the camera]
const TESTS := {
	"outdoor": ["arena_yard", 10.0, 1.8, -14.0, 150.0, 3.0, ""],
	"shadows": ["arena_yard", 0.0, 1.9, 24.0, 0.0, 2.0, ""],
	"indoor": ["arena_hall", 14.0, 1.7, 6.0, -60.0, 0.0, ""],
	"lighting": ["arena_hall", 22.0, 5.7, 18.0, -90.0, -8.0, ""],
	"materials": ["arena_hall", 13.0, 1.7, 31.5, -90.0, -4.0, "materials"],
	"transparent": ["arena_hall", 13.0, 1.7, 31.5, -90.0, -4.0, "glass"],
	"particles": ["arena_hall", 13.0, 1.7, 31.5, -90.0, -4.0, "particles"],
	"characters": ["arena_hall", 13.0, 1.7, 31.5, -90.0, -4.0, "fighters"],
}


func _ready() -> void:
	add_child(Offscreen.new())
	SaveGame.path = "user://bench.save"
	SaveGame.begin()
	var seconds := float(Settings.args.get("seconds", 2.0))
	var rows := []
	var all := PackedFloat64Array()
	var total := 0.0
	var peak := 0
	var map := ""
	var load_s := 0.0
	var idle := float(Settings.args.get("settle", 1.2))
	for id in TESTS:
		if Settings.args.has("only") and not id in str(Settings.args.only).split(","):
			continue
		var t: Array = TESTS[id]
		if t[0] != map:
			map = t[0]
			var began := Time.get_ticks_msec()
			await Game.start_match({"map": map, "fighters": 2})
			load_s = (Time.get_ticks_msec() - began) / 1000.0
			for u in Game.level.arena.units.values():
				u.stand_by()
			Game._ui.visible = false
		var p := Game.level.player
		p.invulnerable = true
		p.controls_on = false
		p.set_physics_process(false)
		p.set_tool_shown(false)
		p.global_position = Vector3(t[1], t[2] - 1.66, t[3])
		p.reset_physics_interpolation()
		p.yaw = deg_to_rad(t[4])
		p.pitch = deg_to_rad(t[5])
		var stage := _stage(t[6], p.global_position, Basis(Vector3.UP, p.yaw))
		await get_tree().create_timer(idle).timeout
		var ms := PackedFloat64Array()
		var prev := Time.get_ticks_usec()
		var until := prev + int(seconds * 1000000)
		while prev < until or ms.size() < 3:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			ms.append((now - prev) / 1000.0)
			prev = now
		# Read a pixel back: this blocks until the GPU has finished every submitted frame.
		var img := get_viewport().get_texture().get_image()
		var tail := (Time.get_ticks_usec() - prev) / 1000.0
		if Settings.args.has("pictures"):
			DirAccess.make_dir_recursive_absolute(Settings.args.pictures)
			img.save_png("%s/%s.png" % [Settings.args.pictures, id])
		all.append_array(ms)
		ms.sort()
		var sum := tail
		for m in ms:
			sum += m
		total += sum
		var video := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)
		peak = maxi(peak, video)
		var mid := ms[ms.size() / 2]
		rows.append({"test": id, "fps": snappedf(1000.0 * ms.size() / sum, 0.1), "median_ms": snappedf(mid, 0.01), "p95_ms": snappedf(ms[int(ms.size() * 0.95)], 0.01), "evenness": snappedf(mid / maxf(ms[int(ms.size() * 0.95)], 0.001), 0.01), "load_s": snappedf(load_s, 0.01),
			"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "triangles": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"textures_mb": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576), "video_mb": video, "static_mb": int(OS.get_static_memory_usage() / 1048576), "process_mb": _resident()})
		print(rows.back())
		stage.queue_free()
	all.sort()
	var out := {"preset": Settings.active_name, "method": Settings.hardware.method, "gpu": Settings.hardware.gpu, "os": OS.get_name() + " " + OS.get_version(), "window": [get_window().size.x, get_window().size.y], "scale": Settings.render_scale(), "avg_fps": snappedf(1000.0 * all.size() / total, 0.1), "p95_ms": snappedf(all[int(all.size() * 0.95)], 0.01), "peak_video_mb": peak, "tests": rows}
	print("BENCH %s %s %dx%d @%.2f  avg %.1f fps  p95 %.1f ms  video %d MB" % [out.preset, out.method, out.window[0], out.window[1], out.scale, out.avg_fps, out.p95_ms, peak])
	if Settings.args.has("out"):
		var f := FileAccess.open(Settings.args.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
	SaveGame.erase()
	get_tree().quit()


## Everything the process holds, where the system says. Zero elsewhere: use Activity Monitor or adb.
func _resident() -> int:
	for line in FileAccess.get_file_as_string("/proc/self/status").split("\n") if OS.get_name() in ["Linux", "Android"] else PackedStringArray():
		if line.begins_with("VmRSS"):
			return int(line.to_int() / 1024.0)
	return 0


func _stage(kind: String, at: Vector3, turn: Basis) -> Node3D:
	var root := Node3D.new()
	Game.level.add_child(root)
	root.global_transform = Transform3D(turn, at)
	match kind:
		"materials":
			var ids := ["concrete", "floor", "metal_bare", "metal_dark", "paint_teal", "paint_orange", "rust", "copper", "rock", "fabric", "rubber", "ceramic", "armor", "cloth_field"]
			for i in ids.size():
				var m := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.34
				s.height = 0.68
				s.material = Kit.material(ids[i])
				m.mesh = s
				m.position = Vector3((i % 7 - 3) * 0.80, 1.0 + (i / 7) * 0.85, -3.6)
				root.add_child(m)
		"glass":
			for i in 8:
				var m := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(2.4, 2.2, 0.03)
				b.material = load("res://assets/materials/glass.tres")
				m.mesh = b
				m.position = Vector3((i % 3 - 1) * 0.7, 1.3, -2.0 - i * 0.6)
				root.add_child(m)
			var w := MeshInstance3D.new()
			var pl := PlaneMesh.new()
			pl.size = Vector2(6, 9)
			pl.material = load("res://assets/materials/water.tres")
			w.mesh = pl
			w.position = Vector3(0, 0.1, -5)
			root.add_child(w)
		"particles":
			for i in 10:
				Effects.smoke(root, root.to_global(Vector3((i % 5 - 2) * 0.9, 0.3, -3.0 - i * 0.35)))
			for i in 12:
				Effects.sparks(root, root.to_global(Vector3((i % 6 - 2.5) * 0.7, 1.6, -3.5)), 40)
		"fighters":
			for i in 12:
				var f := FighterBody.new(FighterBody.RED if i % 2 else FighterBody.BLUE, i)
				f.position = Vector3((i % 6 - 2.5) * 0.95, 0, -3.2 - (i / 6) * 1.6)
				f.rotation.y = PI + (i - 6) * 0.12
				f.speed = Vector2(0, 0.0 if i % 3 == 0 else 4.0)
				root.add_child(f)
				f.carry(i % Arsenal.GUNS.size())
	return root
