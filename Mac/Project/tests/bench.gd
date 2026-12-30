extends Node
## Measures frame time, memory and load time at fixed heavy viewpoints. Offscreen: display
## presentation and vsync are excluded. Args: --tool=bench --preset=P --out=FILE.json

const VIEWS := {0: [[1.5, 2.0, 17, 3, 2], [5, 1.7, -20, 150, 2], [0, 2, -38, 0, 6]], 1: [[14, 1.7, 61, 0, 3], [5, 1.7, 46, -25, 8]], 2: [[24, 1.7, 26, 40, 3]], 3: [[0, 2, 14, 0, 4], [8, 1.7, -62, 140, 8]]}


func _ready() -> void:
	var off := Offscreen.new()
	add_child(off)
	SaveGame.path = "user://bench.save"
	SaveGame.begin()
	var rows := []
	var all := PackedFloat64Array()
	var tails := 0.0
	for i in VIEWS:
		await Game.start_mission(i)
		var p := Game.level.player
		p.invulnerable = true
		p.controls_on = false
		p.set_physics_process(false)
		var load := Game.load_seconds
		for v in VIEWS[i]:
			p.global_position = Vector3(v[0], v[1] - 1.66, v[2])
			p.reset_physics_interpolation()
			p.yaw = deg_to_rad(v[3])
			p.pitch = deg_to_rad(v[4])
			await get_tree().create_timer(1.2).timeout
			var ms := PackedFloat64Array()
			var prev := Time.get_ticks_usec()
			var until := prev + 2000000
			while prev < until:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				ms.append((now - prev) / 1000.0)
				prev = now
			# Read a pixel back: this blocks until the GPU has finished every submitted frame.
			get_viewport().get_texture().get_image()
			var tail := (Time.get_ticks_usec() - prev) / 1000.0
			all.append_array(ms)
			tails += tail
			ms.sort()
			var sum := tail
			for m in ms:
				sum += m
			rows.append({"mission": i + 1, "avg_ms": snappedf(sum / ms.size(), 0.01), "p95_ms": snappedf(ms[int(ms.size() * 0.95)], 0.01), "fps": snappedf(1000.0 * ms.size() / sum, 0.1), "load_s": snappedf(load, 0.01),
				"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "video_mb": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576), "static_mb": int(OS.get_static_memory_usage() / 1048576)})
			print(rows.back())
	all.sort()
	var total := tails
	for m in all:
		total += m
	var out := {"preset": Settings.active_name, "method": Settings.hardware.method, "gpu": Settings.hardware.gpu, "os": OS.get_name() + " " + OS.get_version(), "window": [get_window().size.x, get_window().size.y], "scale": Settings.render_scale(), "avg_fps": snappedf(1000.0 * all.size() / total, 0.1), "p95_ms": snappedf(all[int(all.size() * 0.95)], 0.01), "views": rows}
	print("BENCH %s %s %dx%d @%.2f  avg %.1f fps  p95 %.1f ms" % [out.preset, out.method, out.window[0], out.window[1], out.scale, out.avg_fps, out.p95_ms])
	if Settings.args.has("out"):
		var f := FileAccess.open(Settings.args.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
	SaveGame.erase()
	get_tree().quit()
