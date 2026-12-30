class_name TownBuilder
extends RefCounted
## Builds Old Town houses, arches, stairs and street furniture out of flat faces and scanned surfaces.
## Everything ends up merged in a LevelBuilder, so a whole street costs a handful of draws.

const STOREY := 3.4
const PLASTERS := ["plaster_ochre", "plaster_rose", "plaster_white", "plaster_ochre", "plaster_white", "plaster_broken", "plaster_aqua"]
const UP := Vector3.UP

var b: LevelBuilder
var rng: RandomNumberGenerator
## What roofs are covered with. A "+" at the end puts snow on it.
var tiles := "roof_clay"


func _init(builder: LevelBuilder) -> void:
	b = builder
	rng = b.rng


# --- walls ---------------------------------------------------------------------------------

## A box standing out from a wall. The wall starts at o and runs along u; n points away from it.
func trim(mat: String, o: Vector3, u: Vector3, x: float, y: float, w: float, h: float, from: float, to: float, collide := "") -> void:
	var n := u.cross(UP)
	var c := o + u * (x + w * 0.5) + UP * (y + h * 0.5) + n * (from + to) * 0.5
	b.block(mat, Transform3D(Basis(u, UP, n), c), Vector3(w, h, to - from), collide, "z" if from <= 0.0 else "")


## A wall from a to c with openings. Each opening is {x, y, w, h, arch}. With `inner` the wall has a second
## side, `thick` behind the first. With `collide` every solid part stops people and bullets.
func wall(mat: String, a: Vector3, c: Vector3, h: float, openings := [], inner := "", thick := 0.4, collide := "", deep := 0.24) -> void:
	var w := a.distance_to(c)
	var u := (c - a) / w
	var n := u.cross(UP)
	var back := thick if inner else deep
	var xs := [0.0, w]
	var ys := [0.0, h]
	for g in openings:
		xs.append_array([g.x, g.x + g.w])
		ys.append_array([g.y, g.y + g.h])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		if xs[i + 1] - xs[i] < 0.002:
			continue
		var from := -1.0
		for j in ys.size():
			var filled: bool = j < ys.size() - 1 and not openings.any(func(g): return xs[i] + 0.001 >= g.x and xs[i + 1] - 0.001 <= g.x + g.w and ys[j] + 0.001 >= g.y and ys[mini(j + 1, ys.size() - 1)] - 0.001 <= g.y + g.h)
			if filled and from < 0.0:
				from = ys[j]
			elif not filled and from >= 0.0:
				var ww: float = xs[i + 1] - xs[i]
				var hh: float = ys[j] - from
				var o: Vector3 = a + u * xs[i] + UP * from
				b.face(mat, o, u * ww, UP * hh)
				if inner:
					b.face(inner, o + u * ww - n * thick, -u * ww, UP * hh)
				if collide:
					b.solid(Transform3D(Basis(u, UP, n), o + u * ww * 0.5 + UP * hh * 0.5 - n * thick * 0.5), Vector3(ww, hh, thick), collide)
				from = -1.0
	for g in openings:
		var o: Vector3 = a + u * g.x + UP * g.y
		var side: float = g.h - (g.w * 0.5 if g.get("arch", false) else 0.0)
		b.face("stone_dressed", o - n * back, n * back, UP * side)
		b.face("stone_dressed", o + u * g.w, -n * back, UP * side)
		if g.y > 0.01:
			b.face("stone_dressed", o, u * g.w, -n * back)
		if g.get("arch", false):
			_arch(mat, inner, o, u, n, g.w, g.h, back)
		else:
			b.face("stone_dressed", o + UP * g.h - n * back, u * g.w, n * back)


func _arch(mat: String, inner: String, o: Vector3, u: Vector3, n: Vector3, w: float, h: float, back: float) -> void:
	var r := w * 0.5
	var steps := 10
	var at := func(i: int, k: float) -> Vector3:
		var a := PI - PI * i / steps
		return o + u * (r + cos(a) * r * k) + UP * (h - r + sin(a) * r * k)
	for i in steps:
		var p: Vector3 = at.call(i, 1.0)
		var q: Vector3 = at.call(i + 1, 1.0)
		var p1 := p + UP * (o.y + h - p.y)
		var q1 := q + UP * (o.y + h - q.y)
		b._add_poly(mat, PackedVector3Array([p, p1, q1, q]), u, UP)
		if inner:
			b._add_poly(inner, PackedVector3Array([q - n * back, q1 - n * back, p1 - n * back, p - n * back]), -u, UP)
		# The underside, and a ring of dressed stone standing 4 cm proud.
		var along := (q - p).normalized()
		b._add_poly("stone_dressed", PackedVector3Array([p - n * back, p + n * 0.04, q + n * 0.04, q - n * back]), along, n)
		var po: Vector3 = at.call(i, 1.0 + 0.28 / r) + n * 0.04
		var qo: Vector3 = at.call(i + 1, 1.0 + 0.28 / r) + n * 0.04
		b._add_poly("stone_dressed", PackedVector3Array([p + n * 0.04, po, qo, q + n * 0.04]), along, along.cross(-n))
		b._add_poly("stone_dressed", PackedVector3Array([po, po - n * 0.04, qo - n * 0.04, qo]), along, -n)


# --- windows, doors and the things around them ----------------------------------------------

## A closed window with its frame, sill and shutters. o is the wall's start.
func window(o: Vector3, u: Vector3, x: float, y: float, w: float, h: float, paint: String, fancy := true, open := true) -> void:
	var n := u.cross(UP)
	b.face("glass_dark", o + u * x + UP * y - n * 0.20, u * w, UP * h)
	for f in [[x, y, 0.07, h], [x + w - 0.07, y, 0.07, h], [x, y + h - 0.07, w, 0.07], [x, y, w, 0.07], [x + w * 0.5 - 0.025, y, 0.05, h], [x, y + h * 0.62, w, 0.04]]:
		trim("paint_white", o, u, f[0], f[1], f[2], f[3], -0.20, -0.14)
	trim("stone_dressed", o, u, x - 0.14, y - 0.13, w + 0.28, 0.13, 0.0, 0.11)
	if fancy:
		trim("stone_dressed", o, u, x - 0.13, y + h, w + 0.26, 0.16, 0.0, 0.05)
	var sw := w * 0.5
	if open:
		for s in [x - sw - 0.05, x + w + 0.05]:
			trim(paint, o, u, s, y, sw, h, 0.02, 0.07)
			trim(paint, o, u, s, y + h * 0.16, sw, 0.10, 0.07, 0.095)
			trim(paint, o, u, s, y + h * 0.76, sw, 0.10, 0.07, 0.095)
	else:
		trim(paint, o, u, x + 0.01, y + 0.01, sw - 0.02, h - 0.02, -0.12, -0.05)
		trim(paint, o, u, x + sw + 0.01, y + 0.01, sw - 0.02, h - 0.02, -0.12, -0.05)


func door(o: Vector3, u: Vector3, x: float, w: float, h: float, paint: String) -> void:
	var n := u.cross(UP)
	b.face(paint, o + u * x - n * 0.20, u * w, UP * h)
	trim("metal_dark", o, u, x + w - 0.24, 1.0, 0.05, 0.16, -0.20, -0.12)
	trim("stone_dressed", o, u, x - 0.17, 0.0, 0.17, h + 0.17, 0.0, 0.06)
	trim("stone_dressed", o, u, x + w, 0.0, 0.17, h + 0.17, 0.0, 0.06)
	trim("stone_dressed", o, u, x, h, w, 0.17, 0.0, 0.06)
	trim("stone_dressed", o, u, x - 0.2, 0.0, w + 0.4, 0.12, 0.0, 0.30)


## Striped cloth on a frame. band picks the colours: 0 red, 1 blue, 2 green, 3 ochre.
func awning(o: Vector3, u: Vector3, x: float, y: float, w: float, out: float, band: int) -> void:
	var n := u.cross(UP)
	var uv := Rect2(0.0, band / 8.0 + 0.004, w / 2.2, 0.117)
	var from := o + u * x + UP * y
	var down := -UP * 0.55 + n * out
	b.face("cloth_town", from + down, u * w, -down, uv)
	b.face("cloth_town", from + u * w, -u * w, down, uv)
	b.face("cloth_town", from + down - UP * 0.24, u * w, UP * 0.24, Rect2(uv.position, Vector2(uv.size.x, 0.03)))
	b.face("cloth_town", from + down + u * w - UP * 0.24, -u * w, UP * 0.24, Rect2(uv.position, Vector2(uv.size.x, 0.03)))
	for s in [x + 0.05, x + w - 0.05]:
		_rod(o + u * s + UP * (y - 0.5), o + u * s + UP * (y - 0.56) + n * (out - 0.04), 0.018)


func _rod(p: Vector3, q: Vector3, r: float, mat := "metal_dark") -> void:
	var z := (q - p).normalized()
	var x := z.cross(UP).normalized() if absf(z.y) < 0.99 else Vector3.RIGHT
	b.block(mat, Transform3D(Basis(x, z.cross(x), z), (p + q) * 0.5), Vector3(r * 2, r * 2, p.distance_to(q)), "", "zZ")


## Iron rail with thin bars, from p to q.
func iron_rail(p: Vector3, q: Vector3, h := 0.98, collide := true) -> void:
	var l := p.distance_to(q)
	var u := (q - p) / l
	_rod(p + UP * h, q + UP * h, 0.022)
	_rod(p + UP * 0.10, q + UP * 0.10, 0.013)
	var n := maxi(int(l / 0.13), 1)
	for i in n + 1:
		var c := p + u * l * i / n
		b.block("metal_dark", Transform3D(Basis.IDENTITY, c + UP * h * 0.5), Vector3(0.018, h, 0.018), "", "yY")
	if collide:
		b.solid(Transform3D(Basis(u, UP, u.cross(UP)), (p + q) * 0.5 + UP * h * 0.5), Vector3(l, h, 0.06), "metal")


func balcony(o: Vector3, u: Vector3, x: float, y: float, w: float, out := 0.95) -> void:
	var n := u.cross(UP)
	trim("stone_dressed", o, u, x, y - 0.16, w, 0.16, 0.0, out, "concrete")
	for s in [x + 0.25, x + w - 0.43]:
		trim("stone_dressed", o, u, s, y - 0.48, 0.18, 0.32, 0.0, out * 0.55)
	var p := o + u * (x + 0.04) + UP * y
	var q := o + u * (x + w - 0.04) + UP * y
	iron_rail(p + n * (out - 0.05), q + n * (out - 0.05), 0.95, false)
	iron_rail(p, p + n * (out - 0.05), 0.95, false)
	iron_rail(q, q + n * (out - 0.05), 0.95, false)


## Stone posts and a rail. Good cover for anyone crouching.
func balustrade(p: Vector3, q: Vector3) -> void:
	var l := p.distance_to(q)
	if l < 0.3:
		return
	var u := (q - p) / l
	var xf := Transform3D(Basis(u, UP, u.cross(UP)), (p + q) * 0.5)
	b.block("stone_dressed", xf * Transform3D(Basis.IDENTITY, UP * 0.94), Vector3(l, 0.13, 0.30))
	b.block("stone_dressed", xf * Transform3D(Basis.IDENTITY, UP * 0.08), Vector3(l, 0.16, 0.28))
	var n := maxi(roundi(l / 0.36), 1)
	for i in n + 1:
		var c := p + u * l * i / n
		var post := i % 7 == 0 or i == n
		b.block("stone_dressed", Transform3D(xf.basis, c + UP * (0.54 if post else 0.52)), Vector3(0.30, 1.08, 0.32) if post else Vector3(0.11, 0.72, 0.11), "", "y")
		if not post:
			b.block("stone_dressed", Transform3D(xf.basis, c + UP * 0.40), Vector3(0.17, 0.20, 0.17), "", "")
	b.solid(xf * Transform3D(Basis.IDENTITY, UP * 0.5), Vector3(l, 1.0, 0.24))


## Steps from the bottom edge (at y0) up to the top edge (at y1). dir points uphill.
func stairs(foot: Vector3, dir: Vector3, width: float, run: float, rise: float, mat := "stone_dressed") -> void:
	var n := roundi(rise / 0.165)
	var right := dir.cross(UP)
	var basis := Basis(right, UP, -dir)
	for i in n:
		var y := rise * (i + 1) / n
		var c := foot + dir * run * (i + 0.5) / n + UP * (y - rise / n * 0.5)
		b.block(mat, Transform3D(basis, c), Vector3(width, rise / n, run / n + 0.03), "", "xXyz")
	var c := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	var s := right * width * 0.5
	var top := foot + dir * run + UP * rise
	cv.points = PackedVector3Array([foot - s, foot + s, top - s, top + s, top - s - UP * rise, top + s - UP * rise])
	c.shape = cv
	b.body("concrete").add_child(c)


# --- roofs ---------------------------------------------------------------------------------

## A tiled roof over r (x and z), its eaves at y. ridge: "x" or "z" for a gable, "" for a hip.
func roof(r: Rect2, y: float, pitch := 0.42, ridge := "", gable_mat := "plaster_white", over := 0.45) -> void:
	var e := r.grow(over)
	var x0 := e.position.x
	var x1 := e.end.x
	var z0 := e.position.y
	var z1 := e.end.y
	var low := y - over * pitch + 0.12
	var half := minf(e.size.x, e.size.y) * 0.5
	var along_x := ridge == "x" or (ridge == "" and e.size.x >= e.size.y)
	if ridge == "x":
		half = e.size.y * 0.5
	elif ridge == "z":
		half = e.size.x * 0.5
	var top := low + half * pitch
	var cut := half if ridge == "" else 0.0
	var a: Vector3
	var c: Vector3
	if along_x:
		a = Vector3(x0 + cut, top, (z0 + z1) * 0.5)
		c = Vector3(x1 - cut, top, (z0 + z1) * 0.5)
	else:
		a = Vector3((x0 + x1) * 0.5, top, z0 + cut)
		c = Vector3((x0 + x1) * 0.5, top, z1 - cut)
	var nw := Vector3(x0, low, z0)
	var ne := Vector3(x1, low, z0)
	var se := Vector3(x1, low, z1)
	var sw := Vector3(x0, low, z1)
	var slopes := [[sw, a, c, se, Vector3.RIGHT], [ne, c, a, nw, Vector3.LEFT]] if along_x else [[se, c, a, ne, Vector3.FORWARD], [nw, a, c, sw, Vector3.BACK]]
	if cut > 0.0:
		slopes.append_array([[nw, a, a, sw, Vector3.BACK], [se, c, c, ne, Vector3.FORWARD]] if along_x else [[ne, a, a, nw, Vector3.LEFT], [sw, c, c, se, Vector3.RIGHT]])
	for s in slopes:
		var u: Vector3 = s[4]
		var out := u.cross(UP)
		var v := (UP * pitch - out).normalized()
		var pts := PackedVector3Array([s[0], s[1], s[3]] if s[1] == s[2] else [s[0], s[1], s[2], s[3]])
		b._add_poly(tiles, pts, u, v)
		var l: float = s[0].distance_to(s[3])
		# The edge of the tiles, and boards under the eaves.
		b.face(tiles, s[0] - UP * 0.11, u * l, UP * 0.11)
		b.face("wood_door", s[0] - UP * 0.11 - out * over, u * l, out * over)
	if a.distance_to(c) > 0.2:
		_ridge(a, c)
	if cut > 0.0:
		for h in ([[nw, a], [sw, a], [ne, c], [se, c]] if along_x else [[nw, a], [ne, a], [sw, c], [se, c]]):
			_ridge(h[0], h[1])
	else:
		for s in [-1.0, 1.0]:
			var m := a if s < 0.0 else c
			var w := (r.size.y if along_x else r.size.x) * 0.5
			var u := Vector3(0, 0, -s) if along_x else Vector3(s, 0, 0)
			var o := Vector3((r.position.x if s < 0 else r.end.x), y - 0.3, m.z) if along_x else Vector3(m.x, y - 0.3, (r.position.y if s < 0 else r.end.y))
			b._add_poly(gable_mat, PackedVector3Array([o - u * w, o - u * w + UP * 0.35, Vector3(o.x, top - 0.02, o.z), o + u * w + UP * 0.35, o + u * w]), u, UP)
			for side in [-1.0, 1.0]:
				# Rounded end tiles down the slope of the gable.
				var foot: Vector3 = Vector3(m.x, low, m.z) + u * side * half
				_ridge(foot, m, 0.09)


func _ridge(p: Vector3, q: Vector3, r := 0.13) -> void:
	var z := (q - p).normalized()
	var x := z.cross(UP).normalized()
	var y := x.cross(z)
	var l := q - p
	var last := p - x * r - y * r * 0.3
	for k in range(1, 4):
		var a := PI - PI * k / 3.0
		var o := p + x * cos(a) * r + y * sin(a) * r * 0.9 - (y * r * 0.3 if k == 3 else Vector3.ZERO)
		var across := (o - last)
		b._add_poly(tiles, PackedVector3Array([last, last + l, o + l, o]), across.normalized(), z)
		last = o


func chimney(p: Vector3, h := 1.5) -> void:
	b.block("plaster_white", Transform3D(Basis.IDENTITY, p + UP * h * 0.5), Vector3(0.62, h, 0.52), "", "y")
	b.block("stone_dressed", Transform3D(Basis.IDENTITY, p + UP * h), Vector3(0.78, 0.10, 0.68))
	for s in [-0.16, 0.16]:
		b.block(tiles, Transform3D(Basis.IDENTITY, p + Vector3(s, h + 0.2, 0)), Vector3(0.2, 0.34, 0.2), "", "y")


# --- whole houses --------------------------------------------------------------------------

## A closed house on the ground plan r. `show` names the sides people can see (N, S, E, W); the others stay
## blank. Options: mat, paint, ridge, shop (side with awnings), plain (cheap, for the distance), collide.
func house(r: Rect2, y: float, floors: int, show := "NSEW", o := {}) -> void:
	var mat: String = o.get("mat", PLASTERS[rng.randi() % PLASTERS.size()])
	var paint: String = o.get("paint", ["wood_blue", "wood_green", "wood_door"][rng.randi() % 3])
	var plain: bool = o.get("plain", false)
	var h := floors * STOREY + 0.35
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	for key in ["S", "N", "E", "W"]:
		var a: Vector3 = {"S": Vector3(x0, y, z1), "N": Vector3(x1, y, z0), "E": Vector3(x1, y, z1), "W": Vector3(x0, y, z0)}[key]
		var c: Vector3 = {"S": Vector3(x1, y, z1), "N": Vector3(x0, y, z0), "E": Vector3(x1, y, z0), "W": Vector3(x0, y, z1)}[key]
		if key in show:
			facade(a, c, floors, mat, paint, plain, o.get("shop", "") == key, o.get("blank", 0))
		else:
			b.face(mat, a, c - a, UP * h)
	if o.get("flat", false):
		b.face("tiles_clay", Vector3(x0, y + h - 0.02, z1), Vector3(x1 - x0, 0, 0), Vector3(0, 0, z0 - z1))
		for e in [[Vector3((x0 + x1) * 0.5, 0, z0 + 0.12), Vector3(x1 - x0, 0.8, 0.24)], [Vector3((x0 + x1) * 0.5, 0, z1 - 0.12), Vector3(x1 - x0, 0.8, 0.24)], [Vector3(x0 + 0.12, 0, (z0 + z1) * 0.5), Vector3(0.24, 0.8, z1 - z0)], [Vector3(x1 - 0.12, 0, (z0 + z1) * 0.5), Vector3(0.24, 0.8, z1 - z0)]]:
			b.block(mat, Transform3D(Basis.IDENTITY, e[0] + UP * (y + h + 0.38)), e[1], "", "y")
	else:
		roof(r, y + h, o.get("pitch", rng.randf_range(0.36, 0.48)), o.get("ridge", ""), mat)
		if not plain:
			chimney(Vector3(rng.randf_range(x0 + 1.5, x1 - 1.5), y + h + 0.3, rng.randf_range(z0 + 1.5, z1 - 1.5)), 2.0)
	if o.get("collide", true):
		b.solid(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y + h * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, h, z1 - z0))
	if not plain:
		var g := 0.35
		var hh := y + h - 0.2
		for q in [[Vector3(x0 + g, y, z1 - g), Vector3(x1 - g, y, z1 - g)], [Vector3(x0 + g, y, z0 + g), Vector3(x1 - g, y, z0 + g)], [Vector3(x0 + g, y, z0 + g), Vector3(x0 + g, y, z1 - g)], [Vector3(x1 - g, y, z0 + g), Vector3(x1 - g, y, z1 - g)]]:
			b.occlude(q[0], q[1], Vector3(q[1].x, hh, q[1].z), Vector3(q[0].x, hh, q[0].z))


func facade(a: Vector3, c: Vector3, floors: int, mat: String, paint: String, plain := false, shop := false, blank := 0) -> void:
	var w := a.distance_to(c)
	var u := (c - a) / w
	var h := floors * STOREY + 0.35
	var bays := maxi(int(w / 2.7), 1)
	var step := w / bays
	if plain:
		b.face(mat, a, u * w, UP * h)
		for f in floors:
			for i in bays:
				var x := step * (i + 0.5) - 0.45
				var o := a + u * x + UP * (f * STOREY + 1.1) + u.cross(UP) * 0.03
				b.face("glass_dark", o, u * 0.9, UP * 1.4)
				b.face(paint, o - u * 0.48, u * 0.46, UP * 1.4)
				b.face(paint, o + u * 0.92, u * 0.46, UP * 1.4)
		return
	var holes := []
	var way := rng.randi() % bays
	var fit := []
	for f in floors:
		for i in bays:
			var mid := step * (i + 0.5)
			if f < blank:
				continue
			if f == 0 and shop:
				holes.append({"x": mid - step * 0.38, "y": 0.0, "w": step * 0.76, "h": 2.55})
				fit.append(["shop", mid - step * 0.38, 0.0, step * 0.76, 2.55])
			elif f == 0 and i == way:
				holes.append({"x": mid - 0.6, "y": 0.0, "w": 1.2, "h": 2.45, "arch": false})
				fit.append(["door", mid - 0.6, 0.0, 1.2, 2.45])
			elif rng.randf() < 0.94:
				var tall := f > 0 and i == way and floors > 1
				var y := f * STOREY + (0.36 if tall else 1.05)
				var g := {"x": mid - 0.5, "y": y, "w": 1.0, "h": 2.14 if tall else 1.45}
				holes.append(g)
				fit.append(["tall" if tall else "window", g.x, g.y, g.w, g.h])
	wall(mat, a, c, h, holes)
	for g in fit:
		match g[0]:
			"door": door(a, u, g[1], g[3], g[4], paint)
			"shop":
				b.face("wood_door", a + u * g[1] - u.cross(UP) * 0.22, u * g[3], UP * 0.8)
				b.face("glass_dark", a + u * g[1] - u.cross(UP) * 0.22 + UP * 0.8, u * g[3], UP * 1.75)
				trim(paint, a, u, g[1] - 0.12, 2.55, g[3] + 0.24, 0.42, 0.0, 0.09)
				trim(paint, a, u, g[1] + g[3] * 0.5 - 0.04, 0.0, 0.08, 2.55, -0.22, -0.12)
				awning(a, u, g[1] - 0.15, 3.0, g[3] + 0.3, 1.5, rng.randi() % 4)
			"tall":
				window(a, u, g[1], g[2], g[3], g[4], paint)
				balcony(a, u, g[1] - 0.75, g[2], g[3] + 1.5)
			_:
				window(a, u, g[1], g[2], g[3], g[4], paint, true, rng.randf() < 0.75)
				if rng.randf() < 0.3:
					flower_box(a, u, g[1], g[2], g[3])
	# Stone foot, a band between floors and a cornice under the eaves.
	var x := 0.0
	for g in fit.filter(func(q): return q[2] == 0.0) + [["", w, 0, 0, 0]]:
		if g[1] - x > 0.05:
			trim("stone_rough", a, u, x, 0.0, g[1] - x - (0.17 if g[0] == "door" else 0.0), 0.75, 0.0, 0.05)
		x = g[1] + g[3] + (0.17 if g[0] == "door" else 0.0)
	if floors > 1:
		trim("stone_dressed", a, u, 0.0, STOREY - 0.09, w, 0.14, 0.0, 0.07)
	trim("stone_dressed", a, u, -0.12, h - 0.24, w + 0.24, 0.24, 0.0, 0.16)
	trim("stone_dressed", a, u, 0.0, 0.75, 0.32, h - 0.99, 0.0, 0.035)
	trim("stone_dressed", a, u, w - 0.32, 0.75, 0.32, h - 0.99, 0.0, 0.035)


# --- plants and cloth ----------------------------------------------------------------------

func flower_box(o: Vector3, u: Vector3, x: float, y: float, w: float) -> void:
	trim("tiles_clay", o, u, x + 0.05, y, w - 0.1, 0.18, 0.02, 0.22)
	for i in 3:
		var c := o + u * (x + w * (0.22 + i * 0.28)) + UP * (y + 0.28) + u.cross(UP) * 0.14
		sprig(c, u.rotated(UP, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.42, 0.55), 0.5, true)


## One card of leaves, standing in the plane of u and tilted a little towards the viewer.
func sprig(c: Vector3, u: Vector3, w: float, h: float, flowers := false, lean := 0.0) -> void:
	u = u.normalized()
	var v := UP.rotated(u, lean)
	var v0 := rng.randf_range(0.02, 0.35)
	b.face("vine", c - u * w * 0.5 - v * h * 0.5, u * w, v * h, Rect2(0.5 if flowers else 0.0, v0, 0.5, 0.62))


## Climbing plants over part of a wall: many overlapping cards at slightly different angles.
func climber(o: Vector3, u: Vector3, x: float, y: float, w: float, h: float, flowers := true) -> void:
	var n := u.cross(UP)
	for i in int(w * h * 3.2) + 3:
		var px := rng.randf()
		var py := rng.randf()
		# Thicker low down in the middle, thinning towards the edges.
		if absf(px - 0.5) * 2.0 > 1.05 - py * 0.35 + rng.randf() * 0.2:
			continue
		var s := rng.randf_range(0.7, 1.25)
		var at := o + u * (x + px * w) + UP * (y + py * h) + n * rng.randf_range(0.06, 0.26)
		sprig(at, u.rotated(UP, rng.randf_range(-0.45, 0.45)).rotated(n, rng.randf_range(-0.9, 0.9)), s, s * 1.15, flowers, rng.randf_range(-0.5, 0.1))


## A tall narrow cypress, built from the same cards.
func cypress(p: Vector3, h: float, dense := 1.0) -> void:
	b.block("bark", Transform3D(Basis.IDENTITY, p + UP * 0.5), Vector3(0.24, 1.2, 0.24), "", "yY")
	var r := h * 0.095
	for i in int(h * 13.0 * dense):
		var t := (i + rng.randf()) / (h * 13.0 * dense)
		var a := i * 2.4
		var wide := r * sqrt(sin(PI * clampf(t * 0.86 + 0.12, 0.0, 1.0))) * (1.15 - t * 0.55)
		var out := Vector3(cos(a), 0, sin(a))
		var s := rng.randf_range(0.7, 1.0) * (1.15 - t * 0.4) / sqrt(dense)
		sprig(p + UP * (0.5 + t * (h - 0.8)) + out * wide * rng.randf_range(0.5, 1.0), out.cross(UP).rotated(UP, rng.randf_range(-0.6, 0.6)), s, s * 1.5, false, rng.randf_range(-0.25, 0.1))


## Little flags on a line across the street.
func bunting(p: Vector3, q: Vector3, sag := 0.7) -> void:
	b.cable(p, q, sag, 0.012)
	var l := p.distance_to(q)
	var u := (q - p) / l
	var n := int(l / 0.55)
	for i in range(1, n):
		var t := float(i) / n
		var at := p.lerp(q, t) - UP * sag * 4.0 * t * (1.0 - t)
		var band := 4 + (i % 4)
		var uv := Rect2(0.1, band / 8.0 + 0.01, 0.12, 0.10)
		b.face("cloth_town", at - u * 0.16 - UP * 0.36, u * 0.32, UP * 0.36, uv)
		b.face("cloth_town", at + u * 0.16 - UP * 0.36, -u * 0.32, UP * 0.36, uv)


func washing(p: Vector3, q: Vector3) -> void:
	b.cable(p, q, 0.25, 0.010)
	var l := p.distance_to(q)
	var u := (q - p) / l
	var x := 0.7
	while x < l - 1.2:
		var w := rng.randf_range(0.5, 1.1)
		var h := rng.randf_range(0.6, 1.2)
		var t := (x + w * 0.5) / l
		var at := p + u * x - UP * (t * (1.0 - t) + h)
		var band: int = [7, 7, 5, 4, 6][rng.randi() % 5]
		var uv := Rect2(0.2, band / 8.0 + 0.01, w * 0.3, 0.10)
		b.face("cloth_town", at, u * w, UP * h, uv)
		b.face("cloth_town", at + u * w, -u * w, UP * h, uv)
		x += w + rng.randf_range(0.1, 0.5)


func pot(p: Vector3, s := 2.2, flowers := true) -> void:
	b.piece("clay_pot", LevelBuilder.at(p, rng.randf() * 360.0, s), "", false)
	var top := p + UP * 0.22 * s
	for i in 5:
		sprig(top + Vector3(rng.randf_range(-0.12, 0.12), 0.22 * s * 0.6, rng.randf_range(-0.12, 0.12)), Vector3.RIGHT.rotated(UP, i * 0.63), 0.34 * s, 0.38 * s, flowers and i % 2 == 0)


func market_stall(p: Vector3, yaw: float, band: int) -> void:
	var xf := LevelBuilder.at(p, yaw)
	var u := xf.basis.x
	var z := xf.basis.z
	for s in [[-1.35, -0.8, 2.5], [1.35, -0.8, 2.5], [-1.35, 0.8, 2.15], [1.35, 0.8, 2.15]]:
		b.block("planks", xf * Transform3D(Basis.IDENTITY, Vector3(s[0], s[2] * 0.5, s[1])), Vector3(0.09, s[2], 0.09))
	var uv := Rect2(0.0, band / 8.0 + 0.004, 1.5, 0.117)
	var back := xf * Vector3(-1.6, 2.58, -0.95)
	var front := xf * Vector3(-1.6, 2.08, 1.15)
	b.face("cloth_town", front, u * 3.2, back - front, uv)
	b.face("cloth_town", back + u * 3.2 - UP * 0.01, -u * 3.2, front - back, uv)
	b.face("cloth_town", front - UP * 0.26, u * 3.2, UP * 0.26, Rect2(uv.position, Vector2(1.5, 0.03)))
	b.face("cloth_town", front - UP * 0.26 + u * 3.2, -u * 3.2, UP * 0.26, Rect2(uv.position, Vector2(1.5, 0.03)))
	b.block("planks", xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.1)), Vector3(2.7, 0.9, 1.2), "metal")
	for i in 3:
		var at := xf * Vector3(-0.9 + i * 0.9, 0.90, 0.1)
		b.piece("fruit_crate", LevelBuilder.at(at, yaw + 90.0 + rng.randf_range(-6, 6)), "")
		var fruit: String = ["paint_orange", "paint_red", "paint_yellow"][(i + band) % 3]
		for k in 9:
			b.ball(fruit, at + z * ((k / 3 - 1) * 0.2) + u * ((k % 3 - 1) * 0.10) + UP * rng.randf_range(0.28, 0.34), 0.078)


## A small open boat with its bow along -Z.
func boat(xf: Transform3D, paint: String) -> void:
	var rows := []
	for i in 9:
		var t := i / 8.0
		var w := 0.85 * pow(sin(PI * clampf(t * 0.62 + 0.0, 0.0, 1.0)), 0.7) if i > 0 else 0.03
		var z := -2.6 + t * 5.2
		var top := 0.75 + 0.45 * pow(1.0 - t, 2.4)
		rows.append([Vector3(0, -0.15 + 0.3 * pow(1.0 - t, 4.0), z), Vector3(w * 0.72, 0.08, z), Vector3(w, top, z)])
	for i in 8:
		for k in 2:
			for s in [-1.0, 1.0]:
				var m := Vector3(s, 1, 1)
				var q := PackedVector3Array([xf * (rows[i][k] * m), xf * (rows[i][k + 1] * m), xf * (rows[i + 1][k + 1] * m), xf * (rows[i + 1][k] * m)])
				var back := PackedVector3Array([q[3], q[2], q[1], q[0]])
				var u := (q[3] - q[0]).normalized()
				var v := (q[1] - q[0]).normalized()
				b._add_poly(paint if k else "paint_white", q if s < 0 else back, u if s < 0 else -u, v)
				b._add_poly("planks", back if s < 0 else q, -u if s < 0 else u, v)
			_rod(xf * (rows[i][2] * Vector3(1, 1, 1)), xf * rows[i + 1][2], 0.04, "planks")
			_rod(xf * (rows[i][2] * Vector3(-1, 1, 1)), xf * (rows[i + 1][2] * Vector3(-1, 1, 1)), 0.04, "planks")
	var e: Array = rows[8]
	b._add_poly(paint, PackedVector3Array([xf * (e[2] * Vector3(-1, 1, 1)), xf * e[2], xf * e[1], xf * e[0], xf * (e[1] * Vector3(-1, 1, 1))]), xf.basis.x, xf.basis.y)
	for z in [-0.9, 0.5, 1.7]:
		b.block("planks", xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, z)), Vector3(1.5, 0.05, 0.3))


## Cut logs stacked in a triangle, lying along local X.
func logs(p: Vector3, yaw: float, l := 3.4, rows := 3) -> void:
	var xf := LevelBuilder.at(p, yaw)
	var r := 0.24
	for row in rows:
		for i in rows - row:
			var c := Vector3(0, r + row * r * 1.72, (i - (rows - row - 1) * 0.5) * r * 2.04)
			var wide := l * rng.randf_range(0.94, 1.04)
			var turn := rng.randf() * TAU
			var last := []
			for k in 9:
				var a := turn + k * TAU / 8.0
				last.append(Vector3(0, sin(a), cos(a)) * r)
			for k in 8:
				var q: Vector3 = last[k]
				var w: Vector3 = last[k + 1]
				var across := (xf.basis * (w - q)).normalized()
				b._add_poly("bark+" if b.snowy else "bark", PackedVector3Array([xf * (c + q - Vector3(wide * 0.5, 0, 0)), xf * (c + w - Vector3(wide * 0.5, 0, 0)), xf * (c + w + Vector3(wide * 0.5, 0, 0)), xf * (c + q + Vector3(wide * 0.5, 0, 0))]), across, xf.basis.x if across.cross(xf.basis.x).dot(xf.basis * (q + w)) > 0.0 else -xf.basis.x)
			for s in [-1.0, 1.0]:
				b._add_poly("planks_raw", PackedVector3Array(last.slice(0, 8).map(func(q): return xf * (c + q + Vector3(s * wide * 0.5, 0, 0)))), xf.basis.z * -s, UP)
	b.solid(xf * Transform3D(Basis.IDENTITY, UP * (r + (rows - 1) * r * 0.86)), Vector3(l, r * 2 + (rows - 1) * r * 1.72, rows * r * 1.7), "metal")


## Warm bulbs on a line.
func bulbs(p: Vector3, q: Vector3, sag := 0.6) -> void:
	b.cable(p, q, sag, 0.014)
	var n := int(p.distance_to(q) / 0.9)
	for i in range(1, n):
		var t := float(i) / n
		var at := p.lerp(q, t) - UP * (sag * 4.0 * t * (1.0 - t) + 0.10)
		b.ball("glow_lamp", at, 0.055)
		b.block("metal_dark", Transform3D(Basis.IDENTITY, at + UP * 0.07), Vector3(0.03, 0.07, 0.03), "", "yY")


## A cable car cabin hanging under p.
func cabin(p: Vector3, yaw: float, paint := "paint_red") -> void:
	var xf := LevelBuilder.at(p, yaw)
	var put := func(mat: String, c: Vector3, s: Vector3): b.block(mat, xf * Transform3D(Basis.IDENTITY, c), s)
	put.call("metal_dark", Vector3(0, -0.9, 0), Vector3(0.12, 1.9, 0.12))
	put.call("metal_dark", Vector3(0, 0.05, 0), Vector3(1.6, 0.22, 0.2))
	put.call(paint, Vector3(0, -1.95, 0), Vector3(3.0, 0.22, 2.1))
	put.call(paint, Vector3(0, -3.85, 0), Vector3(3.0, 0.95, 2.1))
	put.call("paint_white", Vector3(0, -3.3, 0), Vector3(3.04, 0.10, 2.14))
	put.call("glass_dark", Vector3(0, -2.7, 0), Vector3(2.9, 1.3, 2.0))
	for x in [-1.45, 0.0, 1.45]:
		for z in [-1.0, 1.0]:
			put.call(paint, Vector3(x, -2.7, z), Vector3(0.12, 1.35, 0.1))


## A long flag hanging down a wall or from a beam, seen from both sides. band as in the cloth picture.
func banner(top: Vector3, u: Vector3, w: float, h: float, band: int) -> void:
	var uv := Rect2(0.1, band / 8.0 + 0.008, 0.4, 0.108)
	b.face("cloth_town", top - u * w * 0.5 - UP * h, u * w, UP * h, uv)
	b.face("cloth_town", top + u * w * 0.5 - UP * h, -u * w, UP * h, uv)
	b.block("metal_dark", Transform3D(Basis(u, UP, u.cross(UP)), top), Vector3(w + 0.2, 0.06, 0.06))
