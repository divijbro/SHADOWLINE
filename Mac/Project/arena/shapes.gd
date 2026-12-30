class_name Shapes
extends RefCounted
## Small modelling helpers for guns and fighters: soft-edged boxes, tubes and limbs, merged by material
## into one mesh per object so a full match stays cheap on tablets and phones.

static var _box: Dictionary = {}
static var _visor: StandardMaterial3D


## Dark coated glass, for goggles and lenses.
static func visor() -> StandardMaterial3D:
	if _visor == null:
		_visor = StandardMaterial3D.new()
		_visor.albedo_color = Color(0.05, 0.035, 0.02)
		_visor.metallic = 0.75
		_visor.roughness = 0.08
		_visor.rim_enabled = true
		_visor.rim = 0.6
	return _visor


## A box with rounded edges, made by pushing a sphere outwards. `k` near 0 is square, 1 is a ball.
static func soft_box(k := 0.22, detail := 5) -> ArrayMesh:
	var key := "%.2f/%d" % [k, detail]
	if _box.has(key):
		return _box[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := detail
	for f in 6:
		var up: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD][f]
		var a := Vector3(up.y, up.z, up.x)
		var b := up.cross(a)
		var base := f * (n + 1) * (n + 1)
		for j in n + 1:
			for i in n + 1:
				# More vertices near the edges, where the curve is.
				var u := sin((float(i) / n - 0.5) * PI)
				var v := sin((float(j) / n - 0.5) * PI)
				var cube := up + a * u + b * v
				var inner := cube.clamp(-Vector3.ONE * (1.0 - k), Vector3.ONE * (1.0 - k))
				var nrm := (cube - inner).normalized()
				st.set_normal(nrm)
				st.set_tangent(Plane(a, 1.0))
				st.set_uv(Vector2(u, v) * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex((inner + nrm * k) * 0.5)
		for j in n:
			for i in n:
				var p := base + j * (n + 1) + i
				for q in [p, p + n + 1, p + 1, p + 1, p + n + 1, p + n + 2]:
					st.add_index(q)
	_box[key] = st.commit()
	return _box[key]


static func tube(r0: float, r1: float, length: float, sides := 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = length
	c.radial_segments = sides
	c.rings = 1
	return c


static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	return s


## Collects parts by material and commits them as one mesh.
class Sculpt:
	var tools := {}

	func add(mesh: Mesh, xf: Transform3D, mat: String) -> void:
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		tools[mat].append_from(mesh, 0, xf)

	func box(size: Vector3, at: Vector3, mat: String, turn := Vector3.ZERO, k := 0.22) -> void:
		# Small parts need fewer facets to look round.
		var big := maxf(size.x, maxf(size.y, size.z))
		add(Shapes.soft_box(k, 2 if big < 0.06 else 3 if big < 0.16 else 4), Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at), mat)

	## A round bar from a to b.
	func bar(a: Vector3, b: Vector3, r0: float, r1: float, mat: String, sides := 14) -> void:
		var d := b - a
		if d.length() < 0.001:
			return
		var y := d.normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
		add(Shapes.tube(r0, r1, d.length(), sides), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), mat)

	## A smooth limb or torso from a to b. Each ring is (how far along 0..1, half width, half depth),
	## and the outline between rings is curved. `bow` pushes the middle forwards, like a calf or a chest.
	func loft(a: Vector3, b: Vector3, rings: Array, mat: String, bow := 0.0, sides := 16, square := 0.0) -> void:
		var y := (b - a).normalized()
		var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
		var z := x.cross(y).normalized()
		x = y.cross(z)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		var steps := (rings.size() - 1) * 3
		for j in steps + 1:
			var f := float(j) / 3.0
			var i := mini(int(f), rings.size() - 2)
			var r: Vector3 = rings[i].cubic_interpolate(rings[i + 1], rings[maxi(i - 1, 0)], rings[mini(i + 2, rings.size() - 1)], f - i)
			var mid := a.lerp(b, r.x) + z * sin(clampf(r.x, 0.0, 1.0) * PI) * bow
			for k in sides + 1:
				var t := TAU * k / sides
				var c := cos(t)
				var n := sin(t)
				# `square` flattens the round section towards a rounded box, for armour and torsos.
				var e := lerpf(1.0, 1.0 / maxf(pow(pow(absf(c), 4.0) + pow(absf(n), 4.0), 0.25), 0.5), square)
				st.set_uv(Vector2(float(k) / sides, r.x))
				st.add_vertex(mid + x * c * e * r.y + z * n * e * r.z)
		for j in steps:
			for k in sides:
				var p := j * (sides + 1) + k
				for q in [p, p + 1, p + sides + 1, p + 1, p + sides + 2, p + sides + 1]:
					st.add_index(q)
		# Closed ends
		for end in 2:
			var base := (steps * (sides + 1)) if end == 1 else 0
			for k in range(1, sides - 1):
				for q in ([base, base + k, base + k + 1] if end == 1 else [base, base + k + 1, base + k]):
					st.add_index(q)
		st.generate_normals()
		st.generate_tangents()
		add(st.commit(), Transform3D.IDENTITY, mat)

	func ball(r: float, at: Vector3, mat: String, stretch := Vector3.ONE) -> void:
		add(Shapes.ball(r), Transform3D(Basis.from_scale(stretch), at), mat)

	## One mesh, with simpler versions built in for when it is small on screen.
	func done() -> ArrayMesh:
		var im := ImporterMesh.new()
		for m in tools:
			tools[m].index()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, tools[m].commit_to_arrays(), [], {}, Kit.glow(Color(0.30, 0.72, 0.95), 1.6) if m == "glow" else Shapes.visor() if m == "visor" else Kit.carried(m), m)
		im.generate_lods(60.0, 60.0, [])
		return im.get_mesh()
