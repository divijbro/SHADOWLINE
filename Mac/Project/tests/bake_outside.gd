extends Node
## Photographs Switchyard's valley all the way round, for the windows of Turbine Hall next door.
## tools/assets/outside.py turns the pictures into one. Args: --tool=bake_outside --out=FOLDER [--part=0,1]  (with --fixed-fps 60)


func _ready() -> void:
	var out: String = Settings.args.get("out", "user://outside")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	await Game.start_match({"map": "arena_yard", "fighters": 2, "mode": "teams", "day": 0, "time": "midday", "weather": "cloudy", "seed": 7})
	Game._ui.visible = false
	await get_tree().create_timer(1.0).timeout
	Game.level.living.set_process(false)
	for n in Game.level.living.find_children("*", "GeometryInstance3D", true, false):
		n.visible = false
	Game.level.player.visible = false
	# The land alone: no buildings, wires or cabins, and nothing drawn over the picture.
	for n in Game.level.get_children():
		if n.name.begins_with("Chunk") or n.name.begins_with("Dark") or n.name.begins_with("Cable") or n is Fighter:
			n.visible = false
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	var env: Environment = Game.level.env
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.62
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 2000.0
	Game.level.add_child(cam)
	cam.make_current()
	for i: int in str(Settings.args.get("part", "0,1,2,3,4,5,6,7")).split(",", false).size():
		var turn := int(str(Settings.args.get("part", "0,1,2,3,4,5,6,7")).split(",")[i])
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(14.0), -turn * TAU / 8.0, 0.0)), Vector3(0, 17, 0))
		for k in 2:
			env.background_color = [Color.BLACK, Color.WHITE][k]
			RenderingServer.render_loop_enabled = true
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%d_%d.png" % [out, turn, k])
			RenderingServer.render_loop_enabled = false
	get_tree().quit()
