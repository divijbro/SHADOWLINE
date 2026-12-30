extends Node
## Captures stills. Args: --tool=shots --level=N|menu --out=DIR --views="x,y,z,yaw,pitch;..." [--power=a,b]


func _ready() -> void:
	var a := Settings.args
	add_child(Offscreen.new())
	var out: String = a.get("out", "user://shots")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	SaveGame.path = "user://shots.save"
	SaveGame.begin()
	var lv: String = a.get("level", "1")
	if lv == "menu":
		await Game.to_menu()
	else:
		await Game.start_mission(int(lv) - 1)
	await get_tree().create_timer(1.0).timeout
	for c in str(a.get("power", "")).split(",", false):
		Events.circuit_changed.emit(c, true)
	if a.has("clean"):
		Game._ui.visible = false
	var i := 0
	var views := str(a.get("views", "")).split(";", false)
	if views.is_empty():
		views = PackedStringArray(["here"])
	for v in views:
		if v != "here":
			var n := v.split_floats(",")
			var p := Game.level.player
			p.controls_on = false
			p.invulnerable = true
			p.set_physics_process(false)
			p.global_position = Vector3(n[0], n[1] - 1.66, n[2])
			p.reset_physics_interpolation()
			p.yaw = deg_to_rad(n[3])
			p.pitch = deg_to_rad(n[4])
			p.torch_on = n.size() > 5 and n[5] > 0.0
		await get_tree().create_timer(1.3).timeout
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%02d.png" % [out, lv, i])
		print("shot %s_%02d  fps %d  draws %d  prims %d" % [lv, i, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		i += 1
	get_tree().quit()
