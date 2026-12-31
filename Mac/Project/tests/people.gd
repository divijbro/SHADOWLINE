extends Node3D
## A studio for looking at the fighters. Args: --tool=people --out=FOLDER [--set=poses|faces|uniforms|walk|fall]
## Needs --fixed-fps 60. Poses are held by feeding each fighter a constant speed.

var _out := ""
var _cam := Camera3D.new()


func _ready() -> void:
	_out = Settings.args.get("out", "user://people")
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	RenderingServer.global_shader_parameter_set("baked_strength", 0.0)
	Game._ui.visible = false
	Game._fade.color.a = 0.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.35, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.8, 0.95)
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 2.6, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(30, 30)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.25, 0.26, 0.27)
	floor_mesh.material_override = grey
	add_child(floor_mesh)
	add_child(_cam)
	_cam.current = true
	_cam.fov = 38
	match Settings.args.get("set", "poses"):
		"faces":
			for i in 5:
				_one(i, Vector3((i - 2) * 0.62, 0, 0), 2, Vector2.ZERO, 0.0, 0.25)
			await _shot("faces", Vector3(0, 1.62, -2.6), Vector3(0, 1.45, 0))
			await _shot("faces_side", Vector3(-2.4, 1.6, -1.5), Vector3(0, 1.4, 0))
		"uniforms":
			for i in 10:
				var b := _one(i, Vector3((2 - i % 5) * 0.95, 0, i / 5 * 20.0), 2, Vector2.ZERO)
				b.wear([i, 0])
			await _shot("uniforms_a", Vector3(0, 1.35, -4.3), Vector3(0, 1.0, 0))
			await _shot("uniforms_b", Vector3(0, 1.35, 15.7), Vector3(0, 1.0, 20))
		"walk":
			var b := _one(0, Vector3.ZERO, 2, Vector2(0, 5.0))
			b._calm = 9.0
			for i in 6:
				await _shot("run_%d" % i, Vector3(-3.4, 1.2, 0), Vector3(0, 0.95, 0), 0.10)
		"fall":
			# Hit from the front, from behind, from one side, and thrown by a blast.
			var all: Array = range(4).map(func(k): return _one(k, Vector3((k - 1.5) * 2.0, 0, 0), 2, Vector2.ZERO))
			await get_tree().create_timer(0.5).timeout
			for k in 4:
				all[k].fall(true, [Vector3.BACK, Vector3.FORWARD, Vector3(1, 0, 0.4), Vector3.BACK][k], 1.0 if k == 3 else 0.0)
			for i in 6:
				await _shot("fall_%d" % i, Vector3(-3.0, 2.6, -8.0), Vector3(0, 0.5, 0.4), 0.13)
		_:
			var speeds := [Vector2.ZERO, Vector2(0, 1.6), Vector2(0, 5.2), Vector2(4.0, 0), Vector2(0, -2.5), Vector2.ZERO, Vector2(0, 2.0)]
			for i in 7:
				_one(i, Vector3((3 - i) * 1.15, 0, 0), [2, 0, 1, 7, 4, 8, 5][i], speeds[i], 1.0 if i >= 5 else 0.0, 0.5 if i == 0 else 0.0)
			await _shot("front", Vector3(0, 1.4, -6.6), Vector3(0, 0.95, 0))
			await _shot("side", Vector3(-6.5, 1.6, -4.8), Vector3(0, 0.95, 0))
			await _shot("back", Vector3(2.5, 1.8, 7.8), Vector3(0, 0.95, 0))
	get_tree().quit()


func _one(i: int, at: Vector3, gun: int, speed: Vector2, crouch := 0.0, look := 0.0) -> FighterBody:
	var b := FighterBody.new(FighterBody.RED if i % 2 else FighterBody.BLUE, i, [i if Settings.args.has("outfits") else 0, i if Settings.args.has("outfits") else 0])
	# A fighter's body moves about its parent, as it does in a match.
	var stand := Node3D.new()
	add_child(stand)
	stand.position = at
	stand.add_child(b)
	b.carry(gun)
	b.speed = speed
	b.crouch = crouch
	b.pitch = look
	return b


func _shot(id: String, from: Vector3, to: Vector3, wait := 1.3) -> void:
	_cam.look_at_from_position(from, to)
	await get_tree().create_timer(wait).timeout
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	RenderingServer.render_loop_enabled = false
	print("shot ", id)
