class_name GunFx
extends Node3D
## Tracers, bullet marks, puffs and blasts from fixed pools, so a long fight never allocates more.

## A blast went off: how hard the camera should shake, 0 to 1.
signal felt(amount: float)

## Soft ground and wood throw dust of their own colour, and no sparks.
const DUST := {"snow": Color(0.75, 0.85, 1.0), "wood": Color(0.52, 0.42, 0.30), "grass": Color(0.30, 0.25, 0.18)}
const TRACERS := 40
const MARKS := 60
const PUFFS := 64
const SCORCHES := 6
var _tracers: Array = []  # [node, life, total]
var _marks: Array[MeshInstance3D] = []
var _puffs: Array = []  # [node, life, total, size, colour, rise, thickness]
var _t := 0
var _m := 0
var _p := 0
var _s := 0
var _scorches: Array[MeshInstance3D] = []
var _warm: StandardMaterial3D
var _cold: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_warm = Effects._flat(Color(1.0, 0.72, 0.36), 1.5)
	_cold = Effects._flat(Color(0.35, 0.82, 1.0), 1.3)
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	for i in TRACERS:
		_tracers.append([_mesh(bar, _warm), 0.0, 1.0])
	var mark := QuadMesh.new()
	mark.size = Vector2(0.11, 0.11)
	var mm := StandardMaterial3D.new()
	mm.albedo_texture = load("res://assets/textures/bullet_mark.png")
	mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mm.albedo_color = Color(0.02, 0.02, 0.022, 0.95)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.roughness = 1.0
	mm.render_priority = 1
	for i in MARKS:
		_marks.append(_mesh(mark, mm))
	var burn := QuadMesh.new()
	burn.size = Vector2(4.2, 4.2)
	var bm: StandardMaterial3D = mm.duplicate()
	bm.albedo_texture = load("res://assets/textures/scorch.png")
	bm.albedo_color = Color(0.02, 0.018, 0.016, 1.0)
	for i in SCORCHES:
		_scorches.append(_mesh(burn, bm))
	var q := QuadMesh.new()
	for i in PUFFS:
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = load("res://assets/textures/smoke_dense.png")
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.billboard_keep_scale = true
		_puffs.append([_mesh(q, pm), 0.0, 1.0, 1.0, Color.WHITE, 0.4, 0.3])
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.3)
	_light.omni_range = 13.0
	_light.light_energy = 0.0
	_light.visible = false
	add_child(_light)


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


func shots(from: Vector3, ends: PackedVector3Array, g: Dictionary) -> void:
	var beam: bool = g.get("beam", false)
	for e in ends:
		var line := _clear_of_eye(from, e, beam)
		_impact(from, e, beam)
		var d := line[1] - line[0]
		if d.length() < 0.6:
			continue
		var t: Array = _tracers[_t]
		_t = (_t + 1) % TRACERS
		var n: MeshInstance3D = t[0]
		n.material_override = _cold if beam else _warm
		t[1] = 0.055 if beam else 0.07
		t[2] = t[1]
		var y := d.normalized()
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var w := 0.012 if beam else 0.007
		n.global_transform = Transform3D(Basis(x * w, x.cross(y) * w, y * d.length()), line[0] + d * 0.5)
		n.visible = true


## Cuts a tracer short of the camera. Right in front of the eye it would be a thick bar across the screen.
func _clear_of_eye(a: Vector3, b: Vector3, beam: bool) -> PackedVector3Array:
	var cam := get_viewport().get_camera_3d()
	if cam == null or beam and a.distance_to(cam.global_position) < 2.0:
		return PackedVector3Array([a, b])
	var keep := 3.0
	var d := (b - a).normalized()
	if a.distance_to(cam.global_position) < keep:
		a += d * minf(keep, a.distance_to(b))
	if b.distance_to(cam.global_position) < keep:
		b -= d * minf(keep, a.distance_to(b))
	return PackedVector3Array([a, b])


func _impact(from: Vector3, at: Vector3, beam: bool) -> void:
	var dir := (at - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(at - dir * 0.15, at + dir * 0.15, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit.normal
	var m := _marks[_m]
	_m = (_m + 1) % MARKS
	var x := n.cross(Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, n.cross(x), n), hit.position + n * 0.006)
	m.visible = true
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(at) < 26.0:
		var on := str(hit.collider.get_meta("surface", ""))
		puff(hit.position + n * 0.07, 0.22, DUST.get(on, Color(0.42, 0.40, 0.37)))
		if (beam or on not in DUST) and randf() < (0.2 if beam else 0.35):
			Effects.sparks(self, hit.position, 5, Color(0.5, 0.85, 1.0) if beam else Color(1.0, 0.7, 0.35))


func puff(at: Vector3, size: float, color := Color(0.55, 0.55, 0.57), life := 0.55, rise := 0.4, thick := 0.3) -> void:
	var p: Array = _puffs[_p]
	_p = (_p + 1) % PUFFS
	p[1] = life
	p[2] = life
	p[3] = size
	p[4] = color
	p[5] = rise
	p[6] = thick
	p[0].global_position = at
	p[0].visible = true


func blast(at: Vector3) -> void:
	# Dark smoke that hangs and climbs, with the fire drawn over it.
	for i in 9:
		var turn := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 9.0 + randf() * 0.5)
		puff(at + turn * randf_range(0.4, 1.3) + Vector3.UP * randf_range(0.2, 1.4), randf_range(2.4, 3.8), Color(0.16, 0.15, 0.14).lerp(Color(0.34, 0.32, 0.30), randf()), randf_range(2.2, 3.6), randf_range(0.5, 1.1), 1.0)
	for i in 7:
		puff(at + Vector3(randf_range(-0.8, 0.8), randf_range(0.1, 1.3), randf_range(-0.8, 0.8)), randf_range(1.8, 3.0), Color(3.4, randf_range(1.3, 2.0), 0.45), randf_range(0.35, 0.6), 1.8, 0.6)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 1.6, 1)
	var under := get_world_3d().direct_space_state.intersect_ray(q)
	if not under.is_empty() and under.normal.y > 0.7:
		var mark := _scorches[_s]
		_s = (_s + 1) % SCORCHES
		mark.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), under.position + Vector3.UP * 0.04)
		mark.visible = true
	Effects.sparks(self, at, 40, Color(1.0, 0.6, 0.25))
	_light.global_position = at + Vector3.UP * 0.4
	_light.light_energy = 14.0
	_light.visible = true
	var cam := get_viewport().get_camera_3d()
	if cam:
		felt.emit(clampf(1.0 - cam.global_position.distance_to(at) / 26.0, 0.0, 1.0))


func _process(delta: float) -> void:
	for t in _tracers:
		if t[1] > 0.0:
			t[1] -= delta
			t[0].transparency = 1.0 - clampf(t[1] / t[2], 0.0, 1.0)
			t[0].visible = t[1] > 0.0
	for p in _puffs:
		if p[1] > 0.0:
			p[1] -= delta
			var k := 1.0 - clampf(p[1] / p[2], 0.0, 1.0)
			var n: MeshInstance3D = p[0]
			n.scale = Vector3.ONE * p[3] * (0.5 + sqrt(k))
			n.position.y += delta * p[5]
			n.material_override.albedo_color = Color(p[4], (1.0 - k) * p[6])
			n.visible = p[1] > 0.0
	if _light.visible:
		_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 40.0)
		_light.visible = _light.light_energy > 0.0
