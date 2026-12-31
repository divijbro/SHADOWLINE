class_name LevelBuilder
extends RefCounted
## Assembles a Level scene from kit pieces: merges static geometry into chunks, builds colliders,
## occluders, terrain and the navigation mesh, then saves everything as resources.

const CELL := 4.0
const DIRS := {"N": Vector3(0, 0, -1), "S": Vector3(0, 0, 1), "E": Vector3(1, 0, 0), "W": Vector3(-1, 0, 0)}
## A wall on the north side of a cell faces south into it, and so on.
const FACING := {"N": 0.0, "S": 180.0, "E": -90.0, "W": 90.0}

## False where it never snows: outdoor pieces then keep their plain materials.
var snowy := true
## Size of the squares static geometry is merged into. Bigger ones cost fewer draws and hide less.
var chunk := 12.0
## How often a square may double for materials with little geometry, and what a shared one may hold.
const WIDER := 4
const SHARED_TRIANGLES := 8000
const SHARED_LAMPS := 7
## Other surfaces for kit pieces on this map: start of the piece's name -> {kit surface: surface used here}.
var mix := {}  # model -> models of the same size to use in its place
var swap := {}
## Painted lower part of the walls built by grid(), if any.
var dado := ""
var ground := "terrain"
var id: String
var root: Level
var rng := RandomNumberGenerator.new()
var _chunks: Dictionary = {}
var _bodies: Dictionary = {}
var _soup: Dictionary = {}
var _ball: Array = []
var _occ_v := PackedVector3Array()
var _occ_i := PackedInt32Array()
var _names: Dictionary = {}


func _init(level_id: String) -> void:
	id = level_id
	root = Level.new()
	root.name = level_id.to_pascal_case()
	rng.seed = hash(level_id)


func _add(n: Node, base: String) -> Node:
	_names[base] = int(_names.get(base, 0)) + 1
	n.name = "%s_%d" % [base, _names[base]]
	root.add_child(n)
	return n


static func at(p: Vector3, yaw := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * s), p)


# --- static geometry -----------------------------------------------------------------------

## collide: "box" uses the model bounds, "mesh" the exact triangles, "ramp" a stair wedge, "" nothing.
func piece(model: String, xf: Transform3D, collide := "box", outdoor := false, surface := "concrete") -> void:
	if mix.has(model):
		# The same place always gets the same one, however often the level is built.
		var kinds: Array = mix[model]
		model = kinds[absi(roundi(xf.origin.x * 10.0) * 7 + roundi(xf.origin.z * 10.0) * 13) % kinds.size()]
	outdoor = outdoor and snowy
	var key := Vector3i((xf.origin / Vector3(chunk, 9.0, chunk)).floor())
	if not _chunks.has(key):
		_chunks[key] = {}
	var offsets := {}
	var change := {}
	for k in swap:
		if model.begins_with(k):
			change = swap[k]
	for part in Kit.manifest()[model].parts:
		var off: Vector3 = Vector3(part.pos[0], part.pos[1], part.pos[2]) + offsets.get(part.parent, Vector3.ZERO)
		offsets[part.name] = off
		if not part.mesh:
			continue
		var mesh: ArrayMesh = load(part.mesh)
		var pxf := xf * Transform3D(Basis.IDENTITY, off)
		for s in mesh.get_surface_count():
			var mk: String = change.get(part.mats[s], part.mats[s]) + ("+" if outdoor else "")
			if not _chunks[key].has(mk):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				_chunks[key][mk] = st
			_chunks[key][mk].append_from(mesh, s, pxf)
		if collide == "mesh":
			var c := CollisionShape3D.new()
			c.shape = mesh.create_trimesh_shape()
			c.transform = pxf
			body(surface).add_child(c)
	if collide == "box":
		var b := Kit.aabb(model)
		solid(xf * Transform3D(Basis.IDENTITY, b.get_center()), b.size, surface)
	elif collide == "ramp":
		var c := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = PackedVector3Array([Vector3(-2, 0, 2.05), Vector3(2, 0, 2.05), Vector3(-2, 2, -2), Vector3(2, 2, -2), Vector3(-2, 0, -2), Vector3(2, 0, -2)])
		c.shape = cv
		c.transform = xf
		body(surface).add_child(c)


## One flat rectangle: o is its lower left corner seen from the front, u runs right and v runs up. The
## texture is laid out in metres from the world's own axes, so neighbouring rectangles always line up.
func face(mat: String, o: Vector3, u: Vector3, v: Vector3, uv := Rect2()) -> void:
	var ul := u.length()
	var vl := v.length()
	if ul < 0.001 or vl < 0.001:
		return
	_add_poly(mat, PackedVector3Array([o, o + v, o + u + v, o + u]), u / ul, v / vl, uv)


## A flat polygon with its corners clockwise seen from the front. With `uv`, the first four corners map to
## that part of the picture instead.
func _add_poly(mat: String, pts: PackedVector3Array, u: Vector3, v: Vector3, uv := Rect2(), mid := Vector3.ZERO) -> void:
	for p in pts:
		mid += p / pts.size()
	var key := Vector3i((mid / Vector3(chunk, 9.0, chunk)).floor())
	if not _soup.has(key):
		_soup[key] = {}
	if not _soup[key].has(mat):
		_soup[key][mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
	var d: Dictionary = _soup[key][mat]
	var first: int = d.v.size()
	var n := u.cross(v).normalized()
	# Corners given the wrong way round are turned, so only u and v decide which side shows.
	var turn := Vector3.ZERO
	for i in range(1, pts.size() - 1):
		turn += (pts[i + 1] - pts[0]).cross(pts[i] - pts[0])
	var flip := turn.dot(n) < 0.0
	for i in pts.size():
		d.v.append(pts[i])
		d.n.append(n)
		d.t.append_array(PackedFloat32Array([u.x, u.y, u.z, 1.0]))
		d.uv.append([Vector2(uv.position.x, uv.end.y), uv.position, Vector2(uv.end.x, uv.position.y), uv.end][i % 4] if uv.has_area() else Vector2(pts[i].dot(u), -pts[i].dot(v)))
	for i in range(1, pts.size() - 1):
		d.i.append_array(PackedInt32Array([first, first + i + 1, first + i] if flip else [first, first + i, first + i + 1]))


## A smooth little ball, merged like everything else.
func ball(mat: String, c: Vector3, r: float) -> void:
	if not _ball:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 8
		s.rings = 4
		_ball = s.get_mesh_arrays()
	_add_poly(mat, PackedVector3Array(), Vector3.RIGHT, Vector3.UP, Rect2(), c)
	var d: Dictionary = _soup[Vector3i((c / Vector3(chunk, 9.0, chunk)).floor())][mat]
	var first: int = d.v.size()
	for i in _ball[Mesh.ARRAY_VERTEX].size():
		d.v.append(c + _ball[Mesh.ARRAY_VERTEX][i] * r)
	d.n.append_array(_ball[Mesh.ARRAY_NORMAL])
	d.t.append_array(_ball[Mesh.ARRAY_TANGENT])
	d.uv.append_array(_ball[Mesh.ARRAY_TEX_UV])
	for i in _ball[Mesh.ARRAY_INDEX]:
		d.i.append(first + i)


## A smooth round bar along xf's X axis, centred on it. Its ends show `cap`, a square picture of a round thing.
func bar(mat: String, cap: String, xf: Transform3D, r: float, length: float, sides := 12) -> void:
	var x := xf.basis.x.normalized()
	var key := Vector3i((xf.origin / Vector3(chunk, 9.0, chunk)).floor())
	_add_poly(mat, PackedVector3Array(), Vector3.RIGHT, Vector3.UP, Rect2(), xf.origin)
	var d: Dictionary = _soup[key][mat]
	var first: int = d.v.size()
	for k in sides + 1:
		var out := (xf.basis * Vector3(0, sin(k * TAU / sides), cos(k * TAU / sides))).normalized()
		for s in [-0.5, 0.5]:
			d.v.append(xf.origin + out * r + x * length * s)
			d.n.append(out)
			d.t.append_array(PackedFloat32Array([x.x, x.y, x.z, 1.0]))
			d.uv.append(Vector2(length * s, k * TAU * r / sides))
	for k in sides:
		var a := first + k * 2
		d.i.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	_add_poly(cap, PackedVector3Array(), Vector3.RIGHT, Vector3.UP, Rect2(), xf.origin)
	d = _soup[key][cap]
	for s in [-0.5, 0.5]:
		first = d.v.size()
		for k in sides:
			var at := Vector2(cos(k * TAU / sides), sin(k * TAU / sides))
			d.v.append(xf.origin + (xf.basis * Vector3(0, at.y, at.x)).normalized() * r + x * length * s)
			d.n.append(x * signf(s))
			var u := (xf.basis * Vector3.BACK).normalized()
			d.t.append_array(PackedFloat32Array([u.x, u.y, u.z, 1.0]))
			d.uv.append(Vector2(0.5, 0.5) + at * 0.49)
		for k in range(1, sides - 1):
			d.i.append_array(PackedInt32Array([first, first + k, first + k + 1] if s > 0.0 else [first, first + k + 1, first + k]))


## A box centred on xf. `skip` names faces nobody can see: any of "xXyYzZ", capitals for the positive side.
func block(mat: String, xf: Transform3D, size: Vector3, collide := "", skip := "") -> void:
	var h := size * 0.5
	var x := xf.basis.x.normalized()
	var y := xf.basis.y.normalized()
	var z := xf.basis.z.normalized()
	var c := xf.origin
	if not "Z" in skip: face(mat, c - x * h.x - y * h.y + z * h.z, x * size.x, y * size.y)
	if not "z" in skip: face(mat, c + x * h.x - y * h.y - z * h.z, -x * size.x, y * size.y)
	if not "X" in skip: face(mat, c + x * h.x - y * h.y + z * h.z, -z * size.z, y * size.y)
	if not "x" in skip: face(mat, c - x * h.x - y * h.y - z * h.z, z * size.z, y * size.y)
	if not "Y" in skip: face(mat, c - x * h.x + y * h.y + z * h.z, x * size.x, -z * size.z)
	if not "y" in skip: face(mat, c - x * h.x - y * h.y - z * h.z, x * size.x, z * size.z)
	if collide:
		solid(Transform3D(xf.basis.orthonormalized(), c), size, collide)


## Fixes something to a wall piece, facing away from it. `along` runs along the wall and `out` is the gap.
func on_wall(model: String, wall: Transform3D, along: float, height: float, outside := false, out := 0.0, collide := "") -> void:
	var gap := 0.44 if outside else 0.0
	var turn := Transform3D(Basis(Vector3.UP, PI if outside else 0.0), Vector3(along, height, -(gap + out) if outside else out))
	piece(model, wall * turn, collide, outside, "metal")


func body(surface: String) -> StaticBody3D:
	if not _bodies.has(surface):
		var b := StaticBody3D.new()
		b.name = "Static_" + surface
		b.collision_layer = 1
		b.collision_mask = 0
		b.set_meta("surface", surface)
		b.add_to_group("nav_static", true)
		root.add_child(b)
		_bodies[surface] = b
	return _bodies[surface]


func solid(xf: Transform3D, size: Vector3, surface := "concrete") -> void:
	var c := Kit.shape_box(size)
	c.transform = xf
	body(surface).add_child(c)


func occlude(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := _occ_v.size()
	_occ_v.append_array(PackedVector3Array([a, b, c, d]))
	_occ_i.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))


## Builds rooms from an ASCII plan. Each character is a zone in `zones`; "." is solid.
## `links` maps "col,row,side" to: open, door, window, or upper (wall below, open above).
func grid(origin: Vector3, rows: Array, zones: Dictionary, links: Dictionary) -> void:
	var cell := func(x: int, z: int) -> String:
		if z < 0 or z >= rows.size() or x < 0 or x >= rows[z].length():
			return "."
		return rows[z][x]
	for z in rows.size():
		for x in rows[z].length():
			var ch: String = rows[z][x]
			if ch == ".":
				continue
			var d: Dictionary = zones[ch]
			var c := origin + Vector3((x + 0.5) * CELL, 0, (z + 0.5) * CELL)
			var tiers: int = d.get("tiers", 1)
			if d.get("floor", "floor_tile"):
				piece(d.get("floor", "floor_tile"), at(c, 90.0 * ((x * 7 + z * 3) % 4)), "box", false, d.get("surface", "concrete"))
			if d.get("ceiling", true):
				piece("ceiling" if tiers == 1 else "floor_concrete", at(c + Vector3.UP * (tiers * CELL + (0.0 if tiers == 1 else 0.3)), 0.0 if d.get("run", "z") == "z" else 90.0), "box", d.get("roof_snow", false))
				var h := c + Vector3.UP * (tiers * CELL + 0.12)
				occlude(h + Vector3(-2, 0, -2), h + Vector3(2, 0, -2), h + Vector3(2, 0, 2), h + Vector3(-2, 0, 2))
			for side in DIRS:
				var v: Vector3 = DIRS[side]
				var other: String = cell.call(x + int(v.x), z + int(v.z))
				var link: String = links.get("%d,%d,%s" % [x, z, side], "")
				if link == "":
					var back: String = {"N": "S", "S": "N", "E": "W", "W": "E"}[side]
					link = links.get("%d,%d,%s" % [x + int(v.x), z + int(v.z), back], "")
				if other == ch:
					continue
				var theirs: int = zones[other].get("tiers", 1) if other != "." else 0
				# One wall per shared edge: the taller zone owns it, then the lower letter.
				if other != "." and (theirs > tiers or (theirs == tiers and other < ch)):
					continue
				for t in tiers:
					var kind := ""
					if t == 0:
						kind = {"open": "", "door": "wall_door", "window": "wall_window", "upper": "wall_plain", "": "wall"}[link]
						if link == "":
							var set: Array = d.get("walls", ["wall"])
							kind = set[absi(hash(Vector3i(x, z, side.unicode_at(0)))) % set.size()]
					else:
						kind = "" if link == "upper" and t >= 1 else "wall_plain"
						if link == "open" and t < theirs:
							kind = ""
					if kind == "":
						continue
					var p := c + v * CELL * 0.5 + Vector3.UP * CELL * t
					var xf := at(p, FACING[side])
					piece(kind, xf, "", false)
					_wall_collision(kind, xf)
					if dado and t == 0 and kind in ["wall", "wall_plain"]:
						for f in [[0.02, 1.3, 0.05], [0.05, 0.10, 1.32], [0.05, 0.16, 0.08]]:
							for depth in [f[0] - 0.02, -0.30 - f[0] + 0.02]:
								block(dado if f[1] > 1.0 else "metal_dark", xf * Transform3D(Basis.IDENTITY, Vector3(0, f[2] + f[1] * 0.5, depth)), Vector3(4.0, f[1], f[0] * 2.0))
					if kind in ["wall", "wall_plain", "wall_panel"]:
						var a := xf * Vector3(-2, 0, -0.15)
						var b := xf * Vector3(2, 0, -0.15)
						occlude(a, b, b + Vector3.UP * CELL, a + Vector3.UP * CELL)


func _wall_collision(kind: String, xf: Transform3D) -> void:
	var boxes := []
	match kind:
		"wall_door": boxes = [[Vector3(-1.55, 2, -0.15), Vector3(0.95, 4, 0.4)], [Vector3(1.55, 2, -0.15), Vector3(0.95, 4, 0.4)], [Vector3(0, 3.4, -0.15), Vector3(2.2, 1.2, 0.4)]]
		"wall_window": boxes = [[Vector3(0, 2, -0.15), Vector3(4, 4, 0.3)]]
		"wall_panel": boxes = [[Vector3(0, 2, -0.1), Vector3(4, 4, 0.4)]]
		_: boxes = [[Vector3(0, 2, -0.13), Vector3(4, 4, 0.34)]]
	for b in boxes:
		solid(xf * Transform3D(Basis.IDENTITY, b[0]), b[1])


# --- placed objects ------------------------------------------------------------------------

func place(n: Node3D, xf: Transform3D, props: Dictionary, base: String) -> Node3D:
	for k in props:
		n.set(k, props[k])
	n.transform = xf
	_add(n, base)
	return n


func lamp(p: Vector3, yaw: float, props := {}) -> Lamp:
	return place(Lamp.new(), at(p, yaw), props, "Lamp") as Lamp


func tube(p: Vector3, yaw := 0.0, props := {}) -> Lamp:
	var d := {"model": "lamp_tube", "reach": 10.5, "energy": 3.4, "color": Color(0.78, 0.9, 1.0), "light_offset": Vector3(0, -0.45, 0)}
	d.merge(props, true)
	return lamp(p, yaw, d)


func flood(p: Vector3, yaw: float, props := {}) -> Lamp:
	var d := {"model": "floodlight", "spot": true, "spot_angle": 42.0, "reach": 27.0, "energy": 14.0, "pitch": -52.0, "color": Color(1.0, 0.82, 0.58), "light_offset": Vector3(0, 7.3, 0.5), "outdoor": snowy}
	d.merge(props, true)
	return lamp(p, yaw, d)


func device(did: String, model: String, p: Vector3, yaw: float, props := {}) -> Device:
	var d := {"id": did, "model": model}
	d.merge(props, true)
	return place(Device.new(), at(p, yaw), d, "Device") as Device


func door(p: Vector3, yaw: float, props := {}) -> Door:
	return place(Door.new(), at(p, yaw), props, "Door") as Door


## Door leaf for a wall_door on one side of a grid cell.
func grid_door(origin: Vector3, x: int, z: int, side: String, props := {}) -> Door:
	var v: Vector3 = DIRS[side]
	var p := origin + Vector3((x + 0.5) * CELL, 0, (z + 0.5) * CELL) + v * CELL * 0.5
	var xf := at(p, FACING[side])
	return place(Door.new(), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.15)), props, "Door") as Door


func pickup(kind: String, p: Vector3, pid := "", yaw := 0.0) -> Pickup:
	return place(Pickup.new(), at(p, yaw), {"kind": kind, "id": pid}, "Pickup") as Pickup


func zone(zid: String, p: Vector3, size: Vector3, hint := "") -> Zone:
	return place(Zone.new(), at(p), {"id": zid, "size": size, "hint": hint}, "Zone") as Zone


func sentinel(route: Array, props := {}) -> Sentinel:
	var d := {"route": PackedVector3Array(route if route.size() > 1 else [])}
	d.merge(props, true)
	return place(Sentinel.new(), Transform3D(Basis.IDENTITY, route[0] + Vector3.UP * 0.05), d, "Sentinel") as Sentinel


func watcher(p: Vector3, yaw: float, props := {}) -> Watcher:
	return place(Watcher.new(), at(p, yaw), props, "Watcher") as Watcher


func sign(sid: String, p: Vector3, yaw: float, w := 1.4) -> void:
	var m := MeshInstance3D.new()
	var b := QuadMesh.new()
	b.size = Vector2(w, w * 0.5)
	b.material = load("res://assets/materials/sign_%s.tres" % sid)
	m.mesh = b
	m.transform = at(p, yaw)
	_add(m, "Sign")


## Sagging power cable.
## A strip of worn floor paint.
func stripe(p: Vector3, size: Vector2, yaw := 0.0) -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	var st := SurfaceTool.new()
	st.append_from(q, 0, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	m.mesh = _save_res(st.commit(), "stripe_%d_%d" % [int(size.x * 100), int(size.y * 100)])
	m.material_override = Kit.material("floor_paint")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transform = at(p + Vector3.UP * 0.012, yaw)
	m.set_meta("range", 40.0)
	m.visibility_range_end = 40.0
	m.add_to_group("detail", true)
	_add(m, "Stripe")


func cable(a: Vector3, b: Vector3, sag: float, r := 0.035) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	var side := (b - a).normalized().cross(Vector3.UP).normalized()
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t))
	for i in n:
		for k in 3:
			var o0 := (side * cos(k * TAU / 3) + Vector3.UP * sin(k * TAU / 3))
			var o1 := (side * cos((k + 1) * TAU / 3) + Vector3.UP * sin((k + 1) * TAU / 3))
			for v in [[pts[i], o0], [pts[i + 1], o0], [pts[i + 1], o1], [pts[i], o0], [pts[i + 1], o1], [pts[i], o1]]:
				st.set_normal(v[1])
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v[0] + v[1] * r)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.mesh.surface_set_material(0, load("res://assets/materials/rubber.tres"))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(m, "Cable")


## Many copies of one model in MultiMeshes, split into cells so distance culling works.
func scatter(model: String, list: Array, reach: float, outdoor := true, shadows := true, group := "", from := 0.0) -> void:
	outdoor = outdoor and snowy
	# Far things are small and cheap, so they share much bigger squares. Not pictures that take over from real
	# trees at some distance (`from`): both must be measured from the same middle, or trees go missing.
	var side := 160.0 if reach >= 500.0 and from == 0.0 else 28.0
	var cells := {}
	for xf in list:
		var k := Vector2i((Vector2(xf.origin.x, xf.origin.z) / side).floor())
		if not cells.has(k):
			cells[k] = []
		cells[k].append(xf)
	var part: Dictionary = Kit.manifest()[model].parts[0]
	var mesh: ArrayMesh = load(part.mesh)
	if outdoor:
		mesh = mesh.duplicate()
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, Kit.material(part.mats[s], true))
		mesh = _save_res(mesh, model + "_outdoor")
	for k in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = cells[k].size()
		var mid := Vector3.ZERO
		for xf in cells[k]:
			mid += xf.origin / cells[k].size()
		# Written as one buffer: per-instance setters are not kept by the headless renderer.
		var buf := PackedFloat32Array()
		for xf in cells[k]:
			var q: Basis = xf.basis
			var p: Vector3 = xf.origin - mid
			buf.append_array(PackedFloat32Array([q.x.x, q.y.x, q.z.x, p.x, q.x.y, q.y.y, q.z.y, p.y, q.x.z, q.y.z, q.z.z, p.z]))
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("range", reach)
		mi.visibility_range_end = reach
		if from > 0.0:
			mi.set_meta("from", from)
			mi.visibility_range_begin = from
		mi.visibility_range_end_margin = 8.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.add_to_group("detail", true)
		# As tight as the copies allow, with room for the wind: a loose box is drawn into every shadow map.
		# It reaches equally far both ways, because the distance at which a tree becomes a picture of itself is
		# measured from its middle, and that must be the same place for both.
		var shape := mesh.get_aabb()
		var half := Vector3.ZERO
		for xf in cells[k]:
			for c in 8:
				half = half.max((xf * shape.get_endpoint(c) - mid).abs())
		half += Vector3.ONE * (0.3 if model.contains("rock") else 1.5)
		mi.custom_aabb = AABB(-half, half * 2.0)
		if group:
			mi.add_to_group(group, true)
		_add(mi, "Scatter")


# --- terrain -------------------------------------------------------------------------------

func terrain(rect: Rect2, cell: float, height: Callable, path: Callable, collide: bool, hole := Rect2(), sink := 0.0) -> void:
	var tile := 32.0 if collide else 160.0
	# The steps must fill a tile exactly, or the sky shows between tiles.
	cell = tile / roundf(tile / cell)
	var nx := ceili(rect.size.x / tile)
	var nz := ceili(rect.size.y / tile)
	for tz in nz:
		for tx in nx:
			var o := rect.position + Vector2(tx, tz) * tile
			var n := roundi(tile / cell)
			var im := ImporterMesh.new()
			var v := PackedVector3Array()
			var nr := PackedVector3Array()
			var uv := PackedVector2Array()
			var col := PackedColorArray()
			var tan := PackedFloat32Array()
			var idx := PackedInt32Array()
			for j in n + 1:
				for i in n + 1:
					var x := o.x + i * cell
					var z := o.y + j * cell
					var e := cell * 0.5
					v.append(Vector3(x, height.call(x, z) - sink, z))
					nr.append(Vector3(height.call(x - e, z) - height.call(x + e, z), 2.0 * e, height.call(x, z - e) - height.call(x, z + e)).normalized())
					uv.append(Vector2(x, z))
					col.append(Color(path.call(x, z), 0, 0))
					tan.append_array(PackedFloat32Array([1, 0, 0, 1]))
			for j in n:
				for i in n:
					var p := o + Vector2(i + 0.5, j + 0.5) * cell
					if hole.has_area() and hole.has_point(p):
						continue
					var a := j * (n + 1) + i
					idx.append_array(PackedInt32Array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]))
			if idx.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = nr
			arr[Mesh.ARRAY_TANGENT] = tan
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_COLOR] = col
			arr[Mesh.ARRAY_INDEX] = idx
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, load("res://assets/materials/%s.tres" % ground), "terrain")
			im.generate_lods(25.0, 60.0, [])
			var mi := MeshInstance3D.new()
			mi.mesh = _save_res(im.get_mesh(), "terrain_%s_%d_%d" % ["near" if collide else "far", tx, tz])
			if not collide:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(mi, "Terrain")
			if collide:
				var faces := PackedVector3Array()
				for k in idx:
					faces.append(v[k])
				var c := CollisionShape3D.new()
				var s := ConcavePolygonShape3D.new()
				s.set_faces(faces)
				c.shape = _save_res(s, "ground_%d_%d" % [tx, tz])
				body("snow" if snowy else "grass").add_child(c)


## A sheet of water over `height`. Colour holds the depth as a share of four metres; dry squares are left out.
func water_mesh(rect: Rect2, cell: float, level: float, height: Callable, hole := Rect2()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depth := func(q: Vector2) -> float: return level - float(height.call(q.x, q.y))
	for j in int(rect.size.y / cell):
		for i in int(rect.size.x / cell):
			var a := rect.position + Vector2(i, j) * cell
			if hole.has_area() and hole.has_point(a + Vector2.ONE * cell * 0.5):
				continue
			var q := [a, a + Vector2(cell, 0), a + Vector2(cell, cell), a + Vector2(0, cell)]
			var d := q.map(depth)
			if d.max() < -0.12:
				continue
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(clampf(d[k] / 4.0, 0.0, 1.0), 0, 0))
				st.set_normal(Vector3.UP)
				st.set_tangent(Plane(1, 0, 0, 1))
				st.set_uv(q[k])
				st.add_vertex(Vector3(q[k].x, 0, q[k].y))
	st.index()
	return st.commit()


# --- saving --------------------------------------------------------------------------------

func _save_res(r: Resource, name: String) -> Resource:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://levels/%s" % id))
	var p := "res://levels/%s/%s.res" % [id, name]
	ResourceSaver.save(r, p, ResourceSaver.FLAG_COMPRESS)
	r.take_over_path(p)
	return r


static func _triangles(arr: Array) -> int:
	return (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3


## Decides which mesh each material goes into. Every surface is one draw, so a material with little geometry
## shares squares two or four times as wide. Returns {mesh name: {material: SurfaceTool}}.
func _share() -> Dictionary:
	var parts := {}  # material -> {square: [[meshes], triangles, box]}
	for key: Vector3i in _chunks:
		for mk: String in _chunks[key]:
			var m: ArrayMesh = _chunks[key][mk].commit()
			parts.get_or_add(mk, {})[key] = [[m], _triangles(m.surface_get_arrays(0)), m.get_aabb()]
	var plan := {}
	for mk: String in parts:
		var now: Dictionary = parts[mk]
		for step in WIDER + 1:
			var next := {}
			if step < WIDER:
				var up := {}
				for k: Vector3i in now:
					up.get_or_add(Vector3i(k.x >> 1, 0, k.z >> 1), []).append(k)
				for q: Vector3i in up:
					var joined := [[], 0, now[up[q][0]][2]]
					for k: Vector3i in up[q]:
						joined[0].append_array(now[k][0])
						joined[1] += now[k][1]
						joined[2] = joined[2].merge(now[k][2])
					if joined[1] <= SHARED_TRIANGLES and _lamps_near(joined[2]) <= SHARED_LAMPS:
						next[q] = joined
						for k: Vector3i in up[q]:
							now.erase(k)
			for k: Vector3i in now:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for m: ArrayMesh in now[k][0]:
					st.append_from(m, 0, Transform3D.IDENTITY)
				plan.get_or_add("%s_%d_%d_%d" % [["chunk", "wide", "vast", "huge", "whole"][step], k.x, k.y, k.z], {})[mk] = st
			now = next
	return plan


## How a surface throws its shadow: 0 not at all, 1 as a plain solid, 2 as a plain solid seen from both sides,
## 3 only with its own material, because that moves it or cuts holes in it.
static func _shade(m: Material) -> int:
	if m is ShaderMaterial:
		var code: String = m.shader.code
		if code.contains("shadows_disabled") or code.contains("blend_") or code.contains("depth_draw_never"):
			return 0
		if code.contains("discard") or code.contains("ALPHA") or RegEx.create_from_string("\\bVERTEX(\\.\\w+)?\\s*[-+*/]?=[^=]").search(code):
			return 3
		return 2 if code.contains("cull_disabled") else 1
	var b := m as BaseMaterial3D
	if not b:
		return 3
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return 0 if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA else 3
	return 2 if b.cull_mode == BaseMaterial3D.CULL_DISABLED else 1


## One mesh that throws the shadows of all the surfaces of another. A shadow does not show what a thing is made
## of, so this takes one draw where the mesh itself takes one for every material, in every shadow map.
static func _caster(from: ArrayMesh) -> ArrayMesh:
	var solid := {1: SurfaceTool.new(), 2: SurfaceTool.new()}
	var count := {1: 0, 2: 0}
	var own: Array[int] = []
	for k in solid:
		solid[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in from.get_surface_count():
		var kind := _shade(from.surface_get_material(s))
		if kind == 3:
			own.append(s)
		if kind in [0, 3]:
			continue
		var arr := from.surface_get_arrays(s)
		var bare := []
		bare.resize(Mesh.ARRAY_MAX)
		bare[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		bare[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bare)
		solid[kind].append_from(one, 0, Transform3D.IDENTITY)
		count[kind] += 1
	if count[1] + count[2] < 2:
		return null
	var im := ImporterMesh.new()
	var tris := 0
	for s in own:
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(s), [], {}, from.surface_get_material(s), from.surface_get_name(s))
		tris += _triangles(from.surface_get_arrays(s))
	for k in solid:
		if count[k]:
			# Corners that differed only in how they catch light become one.
			solid[k].deindex()
			solid[k].index()
			var arr: Array = solid[k].commit_to_arrays()
			var m := StandardMaterial3D.new()
			m.cull_mode = BaseMaterial3D.CULL_BACK if k == 1 else BaseMaterial3D.CULL_DISABLED
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m, "dark%d" % k)
			tris += _triangles(arr)
	if tris > 1200:
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## The Compatibility renderer lights a mesh with eight lamps at most, and a fight brings some of its own.
func _lamps_near(box: AABB) -> int:
	var n := 0
	for l in root.find_children("*", "Lamp", true, false):
		var at: Vector3 = l.position
		n += int(at.distance_to(at.clamp(box.position, box.end)) < l.reach)
	return n


func finish(tree: SceneTree, nav_box := AABB()) -> void:
	for key in _soup:
		if not _chunks.has(key):
			_chunks[key] = {}
		for mk in _soup[key]:
			var d: Dictionary = _soup[key][mk]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d.v
			arr[Mesh.ARRAY_NORMAL] = d.n
			arr[Mesh.ARRAY_TANGENT] = d.t
			arr[Mesh.ARRAY_TEX_UV] = d.uv
			arr[Mesh.ARRAY_INDEX] = d.i
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if not _chunks[key].has(mk):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				_chunks[key][mk] = st
			_chunks[key][mk].append_from(m, 0, Transform3D.IDENTITY)
	var plan := _share()
	# Meshes from an earlier build that this one no longer makes.
	for f in DirAccess.get_files_at("res://levels/%s" % id):
		if f.get_slice("_", 0) in ["chunk", "wide", "vast", "huge", "whole", "dark"] and not plan.has(f.get_basename()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("res://levels/%s/%s" % [id, f]))
	for name_ in plan:
		var im := ImporterMesh.new()
		var tris := 0
		for mk in plan[name_]:
			var arr: Array = plan[name_][mk].commit_to_arrays()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Kit.material(mk.trim_suffix("+"), mk.ends_with("+")), mk)
			tris += _triangles(arr)
		if tris > 1200:
			im.generate_lods(25.0, 60.0, [])
		var mi := MeshInstance3D.new()
		mi.mesh = _save_res(im.get_mesh(), name_)
		_add(mi, "Chunk")
		var dark := _caster(mi.mesh)
		if dark:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ci := MeshInstance3D.new()
			ci.mesh = _save_res(dark, "dark_" + name_)
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_add(ci, "Dark")
	if _occ_i:
		var o := ArrayOccluder3D.new()
		o.set_arrays(_occ_v, _occ_i)
		var oi := OccluderInstance3D.new()
		oi.occluder = _save_res(o, "occluder")
		_add(oi, "Occluder")
	var points := 0
	if nav_box.has_volume():
		# Only the static bodies are needed to bake, so nothing with gameplay code runs here.
		var holder := Node3D.new()
		tree.root.add_child(holder)
		for s in _bodies:
			_bodies[s].reparent(holder, false)
		var nm := NavigationMesh.new()
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
		nm.cell_size = 0.25
		nm.cell_height = 0.25
		nm.agent_radius = 0.5
		nm.agent_height = 2.0
		nm.agent_max_climb = 0.5
		nm.agent_max_slope = 42.0
		nm.region_min_size = 12.0
		nm.filter_baking_aabb = nav_box
		var geo := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, geo, holder)
		NavigationServer3D.bake_from_source_geometry_data(nm, geo)
		points = nm.get_vertices().size()
		for s in _bodies:
			_bodies[s].reparent(root, false)
		holder.free()
		var r := NavigationRegion3D.new()
		r.navigation_mesh = _save_res(nm, "navigation")
		_add(r, "Navigation")
	_own(root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, "res://levels/%s.tscn" % id)
	print("level %s: %s, %d meshes, %d nodes, nav %d vertices" % [id, error_string(err), plan.size(), root.get_child_count(), points])
	root.free()


func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c)
