extends Node
## Fighters and guns under plain studio light, to judge their shape. Args: --tool=parade --out=FOLDER [--set=guns|people|both]


func _ready() -> void:
	var out: String = Settings.args.get("out", "user://parade")
	var which: String = Settings.args.get("set", "both")
	DirAccess.make_dir_recursive_absolute(out)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(1600, 900)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)
	for l in [[Vector3(-0.7, 2.6, 0), 1.6, Color(1.0, 0.95, 0.88)], [Vector3(-0.4, -0.8, 0), 0.8, Color(0.7, 0.82, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		view.add_child(d)
	var cam := Camera3D.new()
	view.add_child(cam)
	if which != "guns":
		cam.fov = 30
		cam.look_at_from_position(Vector3(0, 1.35, -5.4), Vector3(0, 0.95, 0))
		for i in 5:
			var b := FighterBody.new(FighterBody.BLUE if i % 2 else FighterBody.RED, i)
			b.position.x = (i - 2) * 1.05
			b.rotation.y = [0.0, 1.57, 0.5, 3.14, -0.6][i]
			view.add_child(b)
			b.carry([2, 3, 6, 5, 1][i])
			b.speed = Vector2(0, 0)
		await _save(view, out + "/people.png")
		for c in view.get_children():
			if c is FighterBody:
				c.queue_free()
	if which != "people":
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 2.0
		cam.look_at_from_position(Vector3(-3, 0, 0), Vector3.ZERO)
		for i in 10:
			var g := GunModel.instance(i)
			g.position = Vector3(0, 0.75 - (i / 2) * 0.38, -1.25 if i % 2 == 0 else 0.35)
			view.add_child(g)
		await _save(view, out + "/guns.png")
	get_tree().quit()


func _save(view: SubViewport, path: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
	print("shot ", path)
