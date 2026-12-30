class_name Effects
extends RefCounted
## Short-lived visual effects.


static func _flat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color * energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func arc(parent: Node, a: Vector3, b: Vector3) -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _flat(Color(0.45, 0.85, 1.0), 2.2)
	mi.material_override = mat
	parent.add_child(mi)
	var dir := (b - a).normalized()
	var s := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var u := s.cross(dir)
	var n := maxi(int(a.distance_to(b) * 2.0), 5)
	for strand in 3:
		var pts: Array[Vector3] = []
		for i in n + 1:
			var t := float(i) / n
			var w := sin(t * PI) * 0.24 + 0.02
			pts.append(a.lerp(b, t) + (s * randf_range(-w, w) + u * randf_range(-w, w)) * (0.4 + strand * 0.6))
		for axis in [s, u]:
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for p in pts:
				var width := 0.018 - strand * 0.005
				im.surface_add_vertex(p + axis * width)
				im.surface_add_vertex(p - axis * width)
			im.surface_end()
	var t := mi.create_tween()
	t.tween_property(mat, "albedo_color", Color(0, 0, 0, 0), 0.2)
	t.tween_callback(mi.queue_free)
	sparks(parent, b, 14)


static func sparks(parent: Node, at: Vector3, count: int, color := Color(0.6, 0.88, 1.0)) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(int(count * Settings.active.particles), 4)
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.7
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	var q := BoxMesh.new()
	q.size = Vector3(0.012, 0.012, 0.05)
	q.material = _flat(color, 3.0)
	p.mesh = q
	p.particle_flag_align_y = true
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.get_tree().create_timer(1.2).timeout.connect(p.queue_free)


static func smoke(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(int(16 * Settings.active.particles), 5)
	p.lifetime = 2.6
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0.1, 0.25, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.9
	p.angle_max = 360.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.1, 0.1, 0.11, 0.0), Color(0.12, 0.12, 0.13, 0.4), Color(0.2, 0.2, 0.22, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	p.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/smoke.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.roughness = 1.0
	q.material = m
	p.mesh = q
	parent.add_child(p)
	p.global_position = at
	return p
