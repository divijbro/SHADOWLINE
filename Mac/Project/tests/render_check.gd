extends Node
## Draws every level and fails if any view is blank, black or blown out. Run it once per renderer:
## Godot --path . --rendering-method gl_compatibility -- --tool=render_check --safe-mode --windowed
## --expect=METHOD also fails the run if another renderer was used.

const VIEWS := {0: [[1.5, 2.0, 17, 3, 2], [0, 2, -38, 0, 6]], 1: [[14, 1.7, 61, 0, 3], [5, 1.7, 46, -25, 8]], 2: [[24, 1.7, 26, 40, 3], [46, 1.7, 33, -75, 2]], 3: [[0, 2, 14, 0, 4], [8, 1.7, -62, 140, 8]],
	"arena_hall": [[14, 1.7, 6, -60, 0], [22, 5.7, 18, -90, -8]], "arena_yard": [[0, 1.9, 24, 0, 2], [-22, 1.9, -6, -90, 0]], "arena_lake": [[-3, 2.6, 13.5, -8, 1], [12.5, 2.0, 24.0, 40, 3]],
	"arena_port": [[0, 1.7, 9.6, 0, 8], [-30, 1.7, -17, -75, 8]]}


func _ready() -> void:
	add_child(Offscreen.new())
	SaveGame.path = "user://render_check.save"
	SaveGame.begin()
	var fails := 0
	var method: String = Settings.hardware.method
	if Settings.args.has("expect") and Settings.args.expect != method:
		print("FAIL expected %s, running %s" % [Settings.args.expect, method])
		fails += 1
	for i in VIEWS:
		if i is String:
			await Game.start_match({"map": i, "fighters": 2})
			for u in Game.level.arena.units.values():
				u.stand_by()
		else:
			await Game.start_mission(i)
		var p := Game.level.player
		p.invulnerable = true
		p.controls_on = false
		p.set_physics_process(false)
		for v in VIEWS[i]:
			p.global_position = Vector3(v[0], v[1] - 1.66, v[2])
			p.reset_physics_interpolation()
			p.yaw = deg_to_rad(v[3])
			p.pitch = deg_to_rad(v[4])
			await get_tree().create_timer(1.0).timeout
			var img := get_viewport().get_texture().get_image()
			img.resize(96, 54, Image.INTERPOLATE_BILINEAR)
			var sum := 0.0
			var black := 0
			var white := 0
			var n := 96 * 54
			for y in 54:
				for x in 96:
					var l := img.get_pixel(x, y).get_luminance()
					sum += l
					black += int(l < 0.012)
					white += int(l > 0.97)
			var ok := sum / n > 0.035 and sum / n < 0.7 and black < n * 0.6 and white < n * 0.2
			fails += int(not ok)
			print("%s %s  mean %.3f  black %d%%  white %d%%" % ["ok  " if ok else "FAIL", i if i is String else "mission %d" % (i + 1), sum / n, 100 * black / n, 100 * white / n])
	print("RENDER %s %s on %s, preset %s, scale %.2f, window %s" % ["PASS" if fails == 0 else "FAIL", method, Settings.hardware.gpu, Settings.active_name, Settings.render_scale(), get_window().size])
	SaveGame.erase()
	get_tree().quit(mini(fails, 1))
