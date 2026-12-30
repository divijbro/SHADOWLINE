extends Node
## Pictures of one explosion as it grows and fades, with bullet marks in front: --tool=blast_look --out=DIR


func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps 60; only the saved frames are drawn
	await Game.start_match({"map": "arena_town", "mode": "teams", "fighters": 2, "minutes": 5, "seed": 3, "time": "midday", "weather": "clear"})
	var p := Game.level.player as ArenaPlayer
	var m := Game.level.arena
	p.place(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(7.5, 1.25, 23.4)))
	p.yaw = PI * 0.5
	for i in 40:
		await get_tree().process_frame
	m.fx.blast(p.global_position + Vector3(-7, 0.6, 0))
	await get_tree().process_frame
	var eye := p.cam.global_position
	var ends := PackedVector3Array()
	for k in 6:
		ends.append(Vector3(eye.x - 3.0 - k * 0.3, p.global_position.y, eye.z + 0.4 - (k % 3) * 0.3))
	m.fx.shots(eye, ends, Arsenal.gun(2))
	for i in 100:
		RenderingServer.render_loop_enabled = i in [0, 1, 2, 11, 12, 29, 30, 69, 70]
		await get_tree().process_frame
		if i in [2, 12, 30, 70]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/blast_%02d.png" % [Settings.args.get("out", "user://"), i])
	print("BLAST PASS")
	get_tree().quit()
