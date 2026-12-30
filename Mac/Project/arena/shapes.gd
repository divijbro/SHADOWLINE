class_name Shapes
extends RefCounted
## Small modelling helpers for guns and fighters: soft-edged boxes, tubes and limbs, merged by material
## into one mesh per object so a full match stays cheap on tablets and phones.

static var _box: Dictionary = {}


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
	s.radial_segments = 16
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
		add(Shapes.soft_box(k), Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at), mat)

	## A round bar from a to b.
	func bar(a: Vector3, b: Vector3, r0: float, r1: float, mat: String, sides := 14) -> void:
		var d := b - a
		if d.length() < 0.001:
			return
		var y := d.normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
		add(Shapes.tube(r0, r1, d.length(), sides), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), mat)

	func ball(r: float, at: Vector3, mat: String, stretch := Vector3.ONE) -> void:
		add(Shapes.ball(r), Transform3D(Basis.from_scale(stretch), at), mat)

	func done() -> ArrayMesh:
		var out := ArrayMesh.new()
		for m in tools:
			tools[m].commit(out)
			out.surface_set_material(out.get_surface_count() - 1, Kit.glow(Color(0.30, 0.72, 0.95), 1.6) if m == "glow" else Kit.material(m))
		return out
