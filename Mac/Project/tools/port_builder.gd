class_name PortBuilder
extends RefCounted
## Parts for a container port, made of simple shapes and merged into the level like everything else.

const UP := Vector3.UP
const L := 6.06
const W := 2.44
const H := 2.59
const PAINTS := ["cargo_blue", "cargo_rust", "cargo_green", "cargo_white", "cargo_ochre", "paint_red"]

var b: LevelBuilder
var t: TownBuilder


func _init(builder: LevelBuilder, town: TownBuilder) -> void:
	b = builder
	t = town


## A corrugated sheet facing `n`. `o` is its lower left corner seen from the front.
func ribs(mat: String, o: Vector3, n: Vector3, w: float, h: float, pitch := 0.28, deep := 0.036) -> void:
	var u := UP.cross(n)
	var count := maxi(roundi(w / pitch), 1)
	pitch = w / count
	for i in count:
		var a := o + u * pitch * i
		var last := a
		for k: Array in [[0.36, 0.0], [0.50, -deep], [0.86, -deep], [1.0, 0.0]]:
			var q: Vector3 = a + u * pitch * k[0] + n * k[1]
			b.face(mat, last, q - last, UP * h)
			last = q


## One steel container standing on `p`. open: both ends stand open and people walk through. far: only looked at.
func container(p: Vector3, yaw: float, paint: int, open := false, far := false) -> void:
	var xf := LevelBuilder.at(p, yaw)
	var mat: String = PAINTS[paint % PAINTS.size()]
	var pitch := 0.55 if far else 0.28
	var block := func(m: String, c: Vector3, s: Vector3, skip := ""): b.block(m, xf * Transform3D(Basis.IDENTITY, c), s, "", skip)
	for s: float in [-1.0, 1.0]:
		var n := xf.basis.z * s
		var u := UP.cross(n)
		var o := xf * Vector3(0, 0.10, s * (W * 0.5 - 0.02)) - u * (L * 0.5 - 0.1)
		ribs(mat, o, n, L - 0.2, H - 0.19, pitch)
		if open:
			ribs(mat, o + u * (L - 0.2) - n * 0.045, -n, L - 0.2, H - 0.19, 0.28)
		# Rails along the bottom and the top.
		block.call(mat, Vector3(0, 0.07, s * (W * 0.5 - 0.04)), Vector3(L, 0.14, 0.08), "" if not far else "y")
		block.call(mat, Vector3(0, H - 0.06, s * (W * 0.5 - 0.04)), Vector3(L, 0.12, 0.08), "" if not far else "Y")
		for e: float in [-1.0, 1.0]:
			block.call(mat, Vector3(e * (L * 0.5 - 0.06), H * 0.5, s * (W * 0.5 - 0.06)), Vector3(0.12, H, 0.12), "yY")
		# The owner's name, and the number every container has.
		var brand := paint % 6
		var at := xf * Vector3(0, 0.0, s * (W * 0.5 + 0.004))
		var wide := 3.3 if open else 4.6  # clear of the doors folded back
		b.face("cargo_marks", at + UP * 1.05 - u * wide * 0.5, u * wide, UP * wide / 8.0, Rect2(0, brand / 8.0, 1, 1 / 8.0))
		b.face("cargo_marks", at + UP * 2.12 + u * (0.35 if open else 1.5), u * 1.3, UP * 0.1625, Rect2(0, (6 + (brand & 1)) / 8.0, 1, 1 / 8.0))
	b.face(mat, xf * Vector3(-L * 0.5, H - 0.02, W * 0.5), xf.basis.x * L, -xf.basis.z * W)
	if open:
		b.face("planks_raw", xf * Vector3(-L * 0.5, 0.05, W * 0.5), xf.basis.x * L, -xf.basis.z * W)
		b.face(mat, xf * Vector3(-L * 0.5, H - 0.10, -W * 0.5), xf.basis.x * L, xf.basis.z * W)
		b.solid(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), Vector3(L, 0.1, W), "wood")
		b.solid(xf * Transform3D(Basis.IDENTITY, Vector3(0, H - 0.06, 0)), Vector3(L, 0.12, W), "metal")
		for s: float in [-1.0, 1.0]:
			b.solid(xf * Transform3D(Basis.IDENTITY, Vector3(0, H * 0.5, s * (W * 0.5 - 0.05))), Vector3(L, H, 0.1), "metal")
			for e: float in [-1.0, 1.0]:
				# Doors folded right back against the sides.
				var leaf := Vector3(e * (L * 0.5 - 0.62), H * 0.5, s * (W * 0.5 + 0.045))
				block.call(mat, leaf, Vector3(1.14, H - 0.2, 0.05))
				for r: float in [-0.25, 0.25]:
					block.call("metal_bare", leaf + Vector3(r, 0, s * 0.045), Vector3(0.035, H - 0.24, 0.035))
	else:
		b.solid(xf * Transform3D(Basis.IDENTITY, UP * H * 0.5), Vector3(L, H, W), "metal")
		# A closed end of ribs, and the end with the doors, their bars and handles.
		var x := xf.basis.x
		ribs(mat, xf * Vector3(-L * 0.5 + 0.03, 0.10, 0) - UP.cross(-x) * (W * 0.5 - 0.1), -x, W - 0.2, H - 0.19, pitch)
		b.face(mat, xf * Vector3(L * 0.5 - 0.03, 0.13, W * 0.5 - 0.1), -xf.basis.z * (W - 0.2), UP * (H - 0.25))
		if not far:
			block.call("rubber", Vector3(L * 0.5 - 0.025, H * 0.5, 0), Vector3(0.012, H - 0.26, 0.03))
			for z: float in [-0.86, -0.32, 0.32, 0.86]:
				block.call("metal_bare", Vector3(L * 0.5 + 0.01, H * 0.5, z), Vector3(0.036, H - 0.2, 0.036))
				block.call("metal_dark", Vector3(L * 0.5 + 0.02, 1.05, z + 0.14), Vector3(0.03, 0.05, 0.34))
		for e: float in [-1.0, 1.0]:
			block.call(mat, Vector3(e * (L * 0.5 - 0.05), 0.07, 0), Vector3(0.1, 0.14, W - 0.1), "yY")
			block.call(mat, Vector3(e * (L * 0.5 - 0.05), H - 0.06, 0), Vector3(0.1, 0.12, W - 0.1), "yY")


## `n` containers on top of each other.
func stack(p: Vector3, yaw: float, n: int, first: int, far := false, open_first := false) -> void:
	for i in n:
		container(p + UP * (H * i), yaw + (0.0 if i == 0 or far else [0.6, -0.8, 0.4][i % 3]), first + i * 2 + (i & 1), open_first and i == 0, far)


## A steel gangway from one container roof to the next, with rails.
func gangway(p: Vector3, q: Vector3, w: float) -> void:
	var u := (q - p).normalized()
	var side := u.cross(UP)
	var mid := (p + q) * 0.5
	var basis := Basis(u, UP, -side)
	b.block("grating", Transform3D(basis, mid - UP * 0.03), Vector3(p.distance_to(q) + 0.7, 0.05, w))
	b.solid(Transform3D(basis, mid - UP * 0.05), Vector3(p.distance_to(q) + 0.7, 0.1, w), "metal")
	for s: float in [-1.0, 1.0]:
		var o := side * s * (w * 0.5 - 0.04)
		b.block("paint_yellow", Transform3D(basis, mid + o - UP * 0.08), Vector3(p.distance_to(q) + 0.7, 0.14, 0.06))
		rail(p + o, q + o)


func rail(p: Vector3, q: Vector3) -> void:
	for h: float in [0.52, 1.02]:
		t._rod(p + UP * h, q + UP * h, 0.022, "paint_yellow")
	var n := maxi(ceili(p.distance_to(q) / 1.4), 1)
	for i in n + 1:
		b.block("paint_yellow", Transform3D(Basis.IDENTITY, p.lerp(q, float(i) / n) + UP * 0.51), Vector3(0.045, 1.02, 0.045), "", "y")
	var u := (q - p).normalized()
	b.solid(Transform3D(Basis(u, UP, u.cross(UP)).orthonormalized(), (p + q) * 0.5 + UP * 0.5), Vector3(p.distance_to(q), 1.0, 0.06), "metal")


## Steel steps from the ground up to a container roof, climbing towards `dir`.
func steps(foot: Vector3, dir: Vector3, run: float, rise: float, w := 1.3) -> void:
	var right := dir.cross(UP)
	var n := 13
	var basis := Basis(right, UP, -dir)
	for i in n:
		b.block("grating", Transform3D(basis, foot + dir * run * (i + 0.5) / n + UP * (rise * (i + 1) / n - 0.02)), Vector3(w, 0.04, run / n + 0.03))
	var c := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	var s := right * w * 0.5
	var top := foot + dir * run + UP * rise
	cv.points = PackedVector3Array([foot - s, foot + s, top - s, top + s, top - s - UP * 0.4, top + s - UP * 0.4])
	c.shape = cv
	b.body("metal").add_child(c)
	for k: float in [-1.0, 1.0]:
		var o := right * k * (w * 0.5 + 0.03)
		b.block("paint_yellow", Transform3D(Basis(right, (dir * run + UP * rise).normalized().cross(right), -(dir * run + UP * rise).normalized()).orthonormalized(), (foot + top) * 0.5 + o - UP * 0.06), Vector3(0.05, 0.22, foot.distance_to(top)))
		for h: float in [0.52, 1.02]:
			t._rod(foot + o + UP * h, top + o + UP * h, 0.022, "paint_yellow")
		for i in 4:
			b.block("paint_yellow", Transform3D(Basis.IDENTITY, foot.lerp(top, i / 3.0) + o + UP * 0.51), Vector3(0.045, 1.02, 0.045), "", "y")
		var u := (top - foot).normalized()
		b.solid(Transform3D(Basis(u, (right * k).cross(u), right * k).orthonormalized(), (foot + top) * 0.5 + o + UP * 0.55), Vector3(foot.distance_to(top), 0.95, 0.05), "metal")


## A ship-to-shore crane: four legs astride the quay, and a boom over the ship with a container on its ropes.
func crane(at: Vector3, sea: float, land: float) -> void:
	var red := "paint_red"
	var tall := 21.0
	for x: float in [-7.0, 7.0]:
		for z: float in [sea, land]:
			b.block(red, LevelBuilder.at(at + Vector3(x, tall * 0.5 + 0.9, z)), Vector3(0.8, tall - 1.8, 0.8), "metal", "yY")
			b.block("metal_dark", LevelBuilder.at(at + Vector3(x, 0.55, z)), Vector3(2.4, 0.7, 0.9), "metal")
			for w: float in [-0.75, 0.75]:
				b.block("rust", LevelBuilder.at(at + Vector3(x + w, 0.26, z)), Vector3(0.5, 0.5, 0.3))
		b.block(red, LevelBuilder.at(at + Vector3(x, 9.5, (sea + land) * 0.5)), Vector3(0.6, 0.9, land - sea))
		b.block(red, LevelBuilder.at(at + Vector3(x, tall, (sea + land) * 0.5)), Vector3(0.8, 1.2, land - sea + 1.0))
		t._rod(at + Vector3(x, 10, sea), at + Vector3(x, tall, land), 0.16, red)
		# The mast that holds the boom up.
		t._rod(at + Vector3(x, tall, sea), at + Vector3(signf(x) * 1.6, 31, sea), 0.28, red)
		t._rod(at + Vector3(signf(x) * 1.6, 31, sea), at + Vector3(x, tall, land), 0.18, red)
	for z: float in [sea, land]:
		b.block(red, LevelBuilder.at(at + Vector3(0, tall, z)), Vector3(14.8, 1.2, 0.8))
	b.block(red, LevelBuilder.at(at + Vector3(0, 9.5, land)), Vector3(14, 0.9, 0.6))
	b.block(red, LevelBuilder.at(at + Vector3(0, 31, sea)), Vector3(3.8, 0.6, 0.6))
	for s: float in [-1.6, 1.6]:
		b.block(red, LevelBuilder.at(at + Vector3(s, tall + 1.4, sea - 11.0)), Vector3(0.6, 1.5, 52.0))
		for z: float in [-15.0, -34.0]:
			t._rod(at + Vector3(s, 31, sea), at + Vector3(s, tall + 2.1, sea + z), 0.07, "metal_dark")
		t._rod(at + Vector3(s, 31, sea), at + Vector3(s, tall + 2.1, land + 3.0), 0.09, "metal_dark")
	for i in 13:
		b.block(red, LevelBuilder.at(at + Vector3(0, tall + 1.4, sea - 36.0 + i * 4.2)), Vector3(3.2, 0.3, 0.3))
	b.block("cargo_white", LevelBuilder.at(at + Vector3(0, tall + 4.0, land + 1.0)), Vector3(4.6, 3.2, 6.5))
	b.block("cargo_white", LevelBuilder.at(at + Vector3(2.3, tall - 1.0, -26.0)), Vector3(1.9, 2.1, 2.4))
	b.block("glass_dark", LevelBuilder.at(at + Vector3(2.3, tall - 1.1, -26.0)), Vector3(1.96, 1.2, 2.2))
	b.block("metal_dark", LevelBuilder.at(at + Vector3(0, tall + 0.4, -27.0)), Vector3(3.6, 0.5, 3.4))
	var load_at := at + Vector3(0, 12.6, -28.5)
	b.block("paint_yellow", LevelBuilder.at(load_at + UP * (H + 0.22)), Vector3(6.1, 0.36, 1.2))
	for x: float in [-2.2, 2.2]:
		for z: float in [-0.5, 0.5]:
			t._rod(load_at + Vector3(x, H + 0.4, z), at + Vector3(x * 0.6, tall + 0.3, -28.5 + z * 2.0), 0.025, "metal_dark")
	container(load_at, 0.0, 4, false, true)


## A ship lying along X with its near side at z. Its bow points east.
func ship(z: float, sea: float) -> void:
	var deck := 5.2
	var wide := 17.0
	var side := func(mat: String, y0: float, y1: float, bulge: float) -> void:
		# From the stern along the flat side and round to the bow.
		var line := [Vector2(-50, z - 1.6), Vector2(-46, z), Vector2(34, z), Vector2(43, z - 2.2), Vector2(50, z - 5.6), Vector2(55.5, z - wide * 0.5)]
		for i in line.size() - 1:
			var p := Vector3(line[i].x, y0, line[i].y + bulge)
			var q := Vector3(line[i + 1].x, y0, line[i + 1].y + bulge)
			b.face(mat, p, q - p, UP * (y1 - y0))
	side.call("paint_red", sea - 1.5, sea + 0.7, 0.0)
	side.call("cargo_white", sea + 0.7, sea + 0.85, 0.01)
	side.call("cargo_navy", sea + 0.85, deck + 0.9, 0.0)
	b.face("cargo_navy", Vector3(-50, sea - 1.5, z - wide), Vector3(0, 0, wide - 1.6), UP * (deck + 2.4 - sea))
	b.face("cargo_green", Vector3(-50, deck, z - 0.1), Vector3(100, 0, 0), Vector3(0, 0, -wide))
	b.face("cargo_marks", Vector3(-14, 1.2, z + 0.02), Vector3(16, 0, 0), UP * 2.0, Rect2(0, 0, 1, 1 / 8.0))
	# The house, with the bridge on top and its funnel.
	for f in 5:
		var y := deck + f * 2.7
		var in_ := 0.0 if f < 4 else 0.4
		b.block("cargo_white", LevelBuilder.at(Vector3(-37 + in_, y + 1.35, z - wide * 0.5)), Vector3(10.0 - in_ * 4.0, 2.7, wide - 3.0 + (3.4 if f == 4 else 0.0)), "", "y")
		b.block("cargo_white", LevelBuilder.at(Vector3(-37, y + 2.68, z - wide * 0.5)), Vector3(11.4, 0.1, wide - 1.8))
		if f == 4:
			b.block("glass_dark", LevelBuilder.at(Vector3(-37 + in_, y + 1.6, z - wide * 0.5)), Vector3(8.5, 0.95, wide + 0.5))
		else:
			for i in 5:
				b.block("glass_dark", LevelBuilder.at(Vector3(-40.6 + i * 1.8, y + 1.55, z - 1.5)), Vector3(0.7, 0.8, 0.06))
			for i in 7:
				b.block("glass_dark", LevelBuilder.at(Vector3(-31.97, y + 1.55, z - 2.8 - i * 1.9)), Vector3(0.06, 0.8, 0.7))
	b.block("cargo_navy", LevelBuilder.at(Vector3(-45, deck + 7.5, z - wide * 0.5)), Vector3(3.6, 15.0, 4.2))
	b.block("paint_red", LevelBuilder.at(Vector3(-45, deck + 12.5, z - wide * 0.5)), Vector3(3.66, 1.6, 4.26))
	t._rod(Vector3(-37, deck + 13.5, z - wide * 0.5), Vector3(-37, deck + 20, z - wide * 0.5), 0.14, "cargo_white")
	b.block("cargo_white", LevelBuilder.at(Vector3(-37, deck + 17, z - wide * 0.5)), Vector3(0.3, 0.3, 5.0))
	# Cargo on deck, highest amidships.
	for i in 10:
		for row in 2:
			var n: int = [3, 4, 4, 2, 1, 2, 4, 4, 3, 2][i] - row * int(i % 3 == 1)
			for k in n:
				container(Vector3(-26.0 + i * 6.35, deck + 0.35 + k * H, z - 2.6 - row * 2.7), 0.0, i * 3 + k * 2 + row, false, true)
	# Mooring lines and the posts they are tied to.
	for q: Array in [[-44.0, -34.0], [-30.0, -22.0], [22.0, 14.0], [40.0, 31.0]]:
		b.cable(Vector3(q[0], deck - 0.2, z), Vector3(q[1], 0.45, -21.2), 0.35, 0.05)


func bollard(p: Vector3) -> void:
	b.block("metal_dark", LevelBuilder.at(p + UP * 0.22), Vector3(0.34, 0.44, 0.34), "metal")
	b.block("metal_dark", LevelBuilder.at(p + UP * 0.48), Vector3(0.62, 0.14, 0.42), "metal")
