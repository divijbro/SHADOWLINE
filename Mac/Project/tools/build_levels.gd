extends Node
## Generates every level scene. Run: Godot --headless --path . res://tools/run.tscn -- build_levels [name ...]

var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()


func _ready() -> void:
	_noise.seed = 4
	_noise.frequency = 0.035
	_noise.fractal_octaves = 4
	_ridge.seed = 9
	_ridge.frequency = 0.009
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 5
	_run.call_deferred()


func _run() -> void:
	var only := OS.get_cmdline_user_args().slice(1)
	for l in ["menu", "last_light", "long_gallery", "undertow", "shadowline", "arena_hall", "arena_yard", "arena_lake"]:
		if only.is_empty() or l in only:
			call("_" + l)
	get_tree().quit()


static func bump(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)


## 1 inside the rectangle, falling to 0 over `soft` metres.
static func pad(x: float, z: float, r: Rect2, soft: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return 1.0 - smoothstep(0.0, soft, sqrt(dx * dx + dz * dz))


## The slope that closes a valley: too steep to climb at first, then levelling out near 70 m.
## Without that limit it grew past 1,800 m at the edge of the map and covered the sky.
static func valley_end(past: float, steep: float) -> float:
	var y := pow(maxf(past, 0.0), 1.3) * steep
	return y / (1.0 + y / 70.0)


func _far(x: float, z: float) -> float:
	return (_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 95.0


func _trees(b: LevelBuilder, rect: Rect2, count: int, height: Callable, allowed: Callable, solid_trunks := true) -> void:
	var lists := [[], []]
	for i in count:
		var x := b.rng.randf_range(rect.position.x, rect.end.x)
		var z := b.rng.randf_range(rect.position.y, rect.end.y)
		if _noise.get_noise_2d(x * 1.7 + 50, z * 1.7) < -0.12 or not allowed.call(x, z):
			continue
		var s := b.rng.randf_range(0.75, 1.45)
		var basis := Basis.from_euler(Vector3(b.rng.randf_range(-0.05, 0.05), b.rng.randf() * TAU, b.rng.randf_range(-0.05, 0.05))).scaled(Vector3(s, s * b.rng.randf_range(0.9, 1.2), s))
		var p := Vector3(x, height.call(x, z) - 0.15, z)
		lists[0 if b.rng.randf() < 0.62 else 1].append(Transform3D(basis, p))
		if solid_trunks and absf(x) < 45.0:
			b.solid(LevelBuilder.at(p + Vector3.UP * 1.5), Vector3(0.4, 3.6, 0.4) * Vector3(s, 1, s))
	b.scatter("pine_0", lists[0], 150.0)
	b.scatter("pine_1", lists[1], 110.0)


func _rocks(b: LevelBuilder, rect: Rect2, count: int, height: Callable, allowed: Callable) -> void:
	var lists := [[], [], []]
	for i in count:
		var x := b.rng.randf_range(rect.position.x, rect.end.x)
		var z := b.rng.randf_range(rect.position.y, rect.end.y)
		if not allowed.call(x, z):
			continue
		var k := 2 if b.rng.randf() < 0.55 else 0 if b.rng.randf() < 0.7 else 1
		var s := b.rng.randf_range(0.6, 1.5)
		var xf := Transform3D(Basis.from_euler(Vector3(b.rng.randf() * 0.5, b.rng.randf() * TAU, b.rng.randf() * 0.5)).scaled(Vector3.ONE * s), Vector3(x, height.call(x, z) - 0.12 * s, z))
		lists[k].append(xf)
		if k != 2:
			var a := Kit.aabb("rock_%d" % k)
			b.solid(xf * Transform3D(Basis.IDENTITY, a.get_center()), a.size * 0.74)
	for k in 3:
		b.scatter("rock_%d" % k, lists[k], [90.0, 140.0, 45.0][k], true, k != 2)


# ------------------------------------------------------------------------------------- menu

func _menu() -> void:
	var b := LevelBuilder.new("menu")
	var r := b.root
	r.sky = {"zenith": Color(0.07, 0.12, 0.23), "horizon": Color(0.36, 0.37, 0.43), "glow_color": Color(1.0, 0.52, 0.28), "glow_strength": 0.7, "cloud_lit": Color(0.46, 0.42, 0.45), "cloud_dark": Color(0.12, 0.14, 0.20), "cloud_cover": 0.5, "stars": 0.35, "energy": 1.6}
	_dusk(r)
	r.beds = ["amb_wind"]
	var h := func(x: float, z: float) -> float:
		var d := absf(x - 2.0 + sin(z * 0.04) * 5.0)
		var out := clampf((Vector2(x, z).length() - 40.0) / 120.0, 0.0, 1.0)
		return _noise.get_noise_2d(x, z) * 1.6 + 13.0 * (1.0 - exp(-maxf(d - 12.0, 0.0) * 0.045)) - maxf(-z - 20.0, 0.0) * 0.10 + _far(x, z) * out * out * 1.1 - 6.0 * bump(-z, 40.0, 110.0)
	var path := func(x: float, z: float) -> float:
		return clampf(1.0 - absf(x - 1.0 + sin(z * 0.06) * 3.0) / 4.0, 0.0, 1.0)
	b.terrain(Rect2(-64, -64, 128, 128), 2.0, h, path, true)
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, path, false, Rect2(-60, -60, 120, 120), 0.6)
	var y := func(x: float, z: float) -> Vector3: return Vector3(x, h.call(x, z), z)
	b.piece("pylon", LevelBuilder.at(y.call(9.0, -20.0) - Vector3.UP * 0.4, 12.0), "", true)
	b.piece("pylon", LevelBuilder.at(y.call(4.0, -74.0) - Vector3.UP * 0.4, 8.0), "", true)
	b.piece("pylon", LevelBuilder.at(y.call(-3.0, -136.0) - Vector3.UP * 0.4, 6.0), "", true)
	for row in [[15.2, 5.4], [18.6, 4.4], [22.0, 3.5]]:
		for s in [-1, 1]:
			var a := LevelBuilder.at(y.call(9.0, -20.0) - Vector3.UP * 0.4, 12.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			var c := LevelBuilder.at(y.call(4.0, -74.0) - Vector3.UP * 0.4, 8.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			var d := LevelBuilder.at(y.call(-3.0, -136.0) - Vector3.UP * 0.4, 6.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			b.cable(a, c, 3.0)
			b.cable(c, d, 3.0)
			b.cable(a, a + Vector3(10.0, 1.0, 70.0), 3.0)
	b.flood(y.call(15.5, -6.0), -120.0, {"pitch": -46.0, "energy": 20.0, "reach": 34.0})
	b.sentinel([y.call(3.4, 6.5)], {"asleep": false})
	b.piece("crate", LevelBuilder.at(y.call(9.5, 2.5) - Vector3.UP * 0.1, 24.0), "", true)
	b.piece("crate", LevelBuilder.at(y.call(11.2, 3.2) - Vector3.UP * 0.1, -10.0), "", true)
	b.piece("barrel", LevelBuilder.at(y.call(8.2, 3.6) - Vector3.UP * 0.05), "", true)
	var ok := func(x: float, z: float) -> bool:
		return absf(x - 1.0) > 13.0 and Vector2(x + 6, z - 25).length() > 9.0
	_trees(b, Rect2(-62, -62, 124, 100), 420, h, ok, false)
	_rocks(b, Rect2(-40, -50, 80, 90), 150, h, func(x: float, z: float) -> bool: return absf(x - 1.0) > 5.0 and Vector2(x + 6, z - 25).length() > 6.0)
	b.finish(get_tree())


func _dusk(r: Level) -> void:
	r.sun_color = Color(1.0, 0.70, 0.50)
	r.sun_energy = 1.3
	r.sun_angles = Vector3(-9, 152, 0)
	r.sun_exposure = 0.16
	r.ambient_color = Color(0.36, 0.45, 0.66)
	r.ambient_energy = 0.8
	r.fog_color = Color(0.21, 0.26, 0.37)
	r.fog_density = 0.0065
	r.fog_volumetric = 0.010
	r.snowfall = 0.8
	r.exposure = 1.3


# ------------------------------------------------------------------------------- 1 Last Light

func _last_light() -> void:
	var b := LevelBuilder.new("last_light")
	var r := b.root
	r.sky = {"zenith": Color(0.04, 0.07, 0.14), "horizon": Color(0.25, 0.28, 0.36), "glow_color": Color(1.0, 0.52, 0.28), "glow_strength": 0.55, "cloud_lit": Color(0.34, 0.33, 0.38), "cloud_dark": Color(0.06, 0.075, 0.12), "cloud_cover": 0.55, "stars": 0.3}
	_dusk(r)
	r.beds = ["amb_wind"]
	var road := func(z: float) -> float:
		return sin((z - 14.0) * 0.055) * 9.0 * bump(z, 14.0, 40.0)
	var h := func(x: float, z: float) -> float:
		var yard := bump(z, 26.0, 16.0) * bump(z, -48.0, -36.0)
		var north := bump(z, -36.0, -46.0)
		var w := lerpf(lerpf(7.5, 31.0, yard), 8.0, north)
		var d := maxf(absf(x - road.call(z)) - w, 0.0)
		var base := -8.0 * bump(z, 18.0, 92.0)
		var wild := _noise.get_noise_2d(x, z)
		var side := 15.0 * (1.0 - exp(-d * 0.095)) + d * 0.10
		var end := valley_end(z - 101.0, 0.8)
		var far := clampf((Vector2(x, z).length() - 70.0) / 130.0, 0.0, 1.0)
		var y := base + side + end + wild * (0.35 + minf(d, 9.0) * 0.42) + _far(x, z) * far * far
		# The mountain the tunnel runs into.
		var hill := bump(z, -55.0, -73.0) * 26.0 + maxf(-z - 73.0, 0.0) * 0.5
		y += hill
		y = lerpf(y, 0.0, pad(x, z, Rect2(-27, -35, 54, 48), 7.0))
		y = lerpf(y, -0.32, pad(x, z, Rect2(-23.5, -7.5, 9, 9), 0.6))
		y = lerpf(y, -0.12, pad(x, z, Rect2(-3.9, -53.0, 7.8, 19), 1.2))
		# The hillside passes over the tunnel; the step is hidden inside the portal wall.
		return maxf(y, 8.7 * bump(z, -53.4, -54.6) * bump(absf(x), 13.0, 8.0)) if z < -53.4 else y
	var path := func(x: float, z: float) -> float:
		var d: float = absf(x - road.call(z))
		var k := clampf(1.15 - d / 3.4, 0.0, 1.0)
		return maxf(k, 0.62 * pad(x, z, Rect2(-20, -30, 40, 38), 7.0))
	b.terrain(Rect2(-64, -96, 128, 224), 1.0, h, path, true, Rect2(-4, -56, 8, 3))
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, path, false, Rect2(-60, -90, 120, 210), 0.8)
	var y := func(x: float, z: float) -> Vector3: return Vector3(x, h.call(x, z), z)
	r.spawn = LevelBuilder.at(y.call(road.call(88.0) - 1.6, 88.0) + Vector3.UP * 0.1, 8.0)
	# Arrival: the stopped carrier, headlamps still on.
	var cat: Vector3 = y.call(road.call(91.0) + 2.4, 92.0)
	b.piece("snowcat", LevelBuilder.at(cat, 168.0), "box", true)
	b.lamp(cat + Vector3(0, 0, 0), 168.0, {"model": "", "spot": true, "spot_angle": 34.0, "reach": 30.0, "energy": 9.0, "pitch": -7.0, "light_offset": Vector3(0, 1.5, 2.5), "color": Color(1.0, 0.88, 0.68)})
	b.zone("", y.call(road.call(80.0), 80.0) + Vector3.UP, Vector3(16, 6, 4), "Stay out of the light. The line at the edge of your view shows how visible you are.")
	# Marker poles and lamps lead the eye up the road.
	for i in 6:
		var z := 78.0 - i * 11.0
		var side := 4.6 if i % 2 == 0 else -4.6
		var p: Vector3 = y.call(road.call(z) + side, z)
		b.piece("barrel" if i == 2 else "rock_0", LevelBuilder.at(p - Vector3.UP * 0.1, i * 50.0), "box", true)
	b.lamp(y.call(road.call(60.0) + 4.8, 60.0), 250.0, {"model": "work_light", "outdoor": true, "spot": true, "spot_angle": 44.0, "reach": 15.0, "energy": 9.0, "pitch": -14.0, "light_offset": Vector3(0, 1.8, 0.2), "flicker": 0.5})
	b.lamp(y.call(road.call(34.0) - 5.0, 34.0), 60.0, {"model": "work_light", "outdoor": true, "spot": true, "spot_angle": 44.0, "reach": 15.0, "energy": 9.0, "pitch": -14.0, "light_offset": Vector3(0, 1.8, 0.2)})
	b.sign("yard", y.call(road.call(24.0) + 5.2, 24.0) + Vector3.UP * 1.9, 0.0, 2.2)
	b.solid(LevelBuilder.at(y.call(road.call(24.0) + 5.2, 24.0) + Vector3.UP * 0.9), Vector3(0.12, 1.8, 0.12))
	b.piece("railing", LevelBuilder.at(y.call(road.call(24.0) + 5.2, 23.9)), "box", true, "metal")
	b.zone("yard_edge", y.call(0, 20.0) + Vector3.UP, Vector3(24, 8, 5))
	# Perimeter fence with a gap at the south entrance and the powered gate to the north.
	for i in 13:
		var x := -24.0 + i * 4.0
		if absf(x) > 4.5:
			b.piece("fence", LevelBuilder.at(Vector3(x, 0, 12.5), 0.0), "box", true, "metal")
		if absf(x) > 4.1:
			b.piece("fence", LevelBuilder.at(Vector3(x, 0, -34.0), 180.0), "box", true, "metal")
	for i in 12:
		var z := 10.5 - i * 4.0
		b.piece("fence", LevelBuilder.at(Vector3(-26, 0, z), 90.0), "box", true, "metal")
		b.piece("fence", LevelBuilder.at(Vector3(26, 0, z), -90.0), "box", true, "metal")
	for x in [-5.0, 5.0]:
		b.solid(LevelBuilder.at(Vector3(x, 1.5, -34.0)), Vector3(3.0, 3.6, 0.3), "metal")
	b.door(Vector3(0, 0, -34.0), 0.0, {"id": "yard_gate", "model": "gate", "locked": true, "lock_text": "No power to the gate", "outdoor": true, "stays_open": true})
	# Transformer bay on the east side.
	for i in 3:
		var z := -4.0 - i * 9.5
		b.piece("transformer", LevelBuilder.at(Vector3(17.5, 0, z), 90.0), "box", true, "metal")
		b.piece("insulator", LevelBuilder.at(Vector3(21.8, 0, z), 90.0), "box", true)
		b.piece("insulator", LevelBuilder.at(Vector3(12.2, 0, z + 1.0), 90.0), "box", true)
		for s in [-0.8, 0.0, 0.8]:
			b.cable(Vector3(17.6, 3.85, z + s), Vector3(21.8, 3.75, z + s), 0.12, 0.02)
			b.cable(Vector3(17.4, 3.85, z + s), Vector3(12.2, 3.75, z + 1.0 + s), 0.2, 0.02)
	b.pickup("fuse", Vector3(14.4, 0.02, -23.2), "yard_fuse").gated = true
	b.sign("voltage", Vector3(15.78, 1.7, -13.5), -90.0, 1.0)
	# Crew hut.
	var hut := Vector3(-23, 0, -7)
	b.grid(hut, ["HH", "HH"], {"H": {"walls": ["wall", "wall_window"], "roof_snow": true}}, {"1,0,E": "door", "0,1,S": "window", "0,0,N": "window"})
	b.grid_door(hut, 1, 0, "E", {"model": "door_leaf"})
	b.piece("locker", LevelBuilder.at(hut + Vector3(0.45, 0, 5.5), 90.0))
	b.piece("desk", LevelBuilder.at(hut + Vector3(3.4, 0, 7.2), 180.0))
	b.piece("crate", LevelBuilder.at(hut + Vector3(6.9, 0, 6.9), 12.0))
	b.pickup("pulse_tool", hut + Vector3(3.2, 0.82, 7.15), "pulse_tool").gated = true
	b.pickup("battery", hut + Vector3(6.7, 1.22, 6.8))
	b.pickup("schematic", hut + Vector3(0.6, 0.0, 1.0), "sch_1a")
	b.tube(hut + Vector3(4, 3.35, 4), 90.0, {"color": Color(1.0, 0.76, 0.5), "energy": 4.0, "flicker": 0.35})
	b.lamp(hut + Vector3(8.32, 3.3, 3.9), 90.0, {"energy": 2.6, "reach": 9.0, "outdoor": true})
	# Gate control kiosk.
	b.piece("wall_plain", LevelBuilder.at(Vector3(11, 0, -31.2), 0.0, 0.72), "box", true)
	b.device("yard_breaker", "breaker", Vector3(11, 0, -31.15), 0.0, {"prompt": "Seat fuse and throw breaker", "hold": 1.1, "gated": true, "outdoor": true, "sound": "breaker", "done_text": "Gate circuit restored"})
	b.sign("authorised", Vector3(11, 2.55, -31.12), 0.0, 1.0)
	# Cover.
	for c in [[-9, 4, 10], [-7.6, 4.6, 40], [-9.2, 5.8, 80], [4, -6, 15], [5.4, -6.4, 70], [-4, -15, 33], [-5.4, -14.6, 5], [6, -20, 25], [7.2, -19, 60], [-14, -24, 0], [-12.6, -24.4, 30], [0, -25, 48], [-18, 6, 12], [9, 5, 20], [-16, -14, 20]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], -0.04, c[1]), c[2]), "box", true)
	b.piece("crate", LevelBuilder.at(Vector3(-8.4, 1.1, 5.0), 22.0), "box", true)
	b.piece("crate", LevelBuilder.at(Vector3(-13.4, 1.1, -24.2), 14.0), "box", true)
	for c in [[3.0, -7.6], [3.7, -7.9], [-6.6, -15.6], [8.5, 6.2], [-15.0, -13.0], [1.3, -26.1]]:
		b.piece("barrel", LevelBuilder.at(Vector3(c[0], -0.02, c[1]), c[0] * 40), "box", true, "metal")
	b.piece("pipe_run", LevelBuilder.at(Vector3(-14, 0, -30.5), 0.0), "box", true, "metal")
	b.piece("pipe_run", LevelBuilder.at(Vector3(-10, 0, -30.5), 0.0), "box", true, "metal")
	b.pickup("medkit", Vector3(-12.2, 0.0, -28.6))
	b.pickup("battery", Vector3(5.6, 1.06, -6.4))
	b.pickup("schematic", Vector3(-24.2, 0.02, -32.4), "sch_1b")
	# Floodlights leave shadowed lanes along the west fence and between the crates.
	b.flood(Vector3(-1.5, 0, 9.5), 200.0, {})
	b.flood(Vector3(9.6, 0, -11.0), 250.0, {"flicker": 0.4})
	b.flood(Vector3(-9.5, 0, -28.5), 60.0, {})
	b.flood(Vector3(6.4, 0, -37.5), 210.0, {"circuit": "yard", "lit": false, "energy": 11.0})
	b.lamp(Vector3(-4.6, 3.2, -53.35), 0.0, {"circuit": "yard", "lit": false, "outdoor": true})
	b.lamp(Vector3(4.6, 3.2, -53.35), 0.0, {"circuit": "yard", "lit": false, "outdoor": true})
	b.sentinel([Vector3(-3, 0, 2), Vector3(-3, 0, -10), Vector3(-11, 0, -18), Vector3(-11, 0, 0)])
	b.sentinel([Vector3(9, 0, -27), Vector3(9, 0, -14), Vector3(8, 0, 2), Vector3(1, 0, -21)])
	b.sentinel([Vector3(2, 0, -42), Vector3(-3, 0, -51)])
	# Towers carrying the line over the yard and into the mountain.
	var t := [LevelBuilder.at(y.call(-17.0, 48.0) - Vector3.UP * 0.4, 10.0), LevelBuilder.at(Vector3(-17.5, -0.1, -20.5), 4.0), LevelBuilder.at(y.call(-20.0, -88.0) - Vector3.UP * 0.6, -4.0)]
	for i in 3:
		b.piece("pylon", t[i], "", true)
	for p in [Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2)]:
		b.solid(t[1] * Transform3D(Basis.IDENTITY, p * 1.3 + Vector3.UP * 1.5), Vector3(0.9, 3.4, 0.9), "metal")
	for row in [[15.2, 5.4], [18.6, 4.4], [22.0, 3.5]]:
		for s in [-1, 1]:
			var o := Vector3(s * row[1], row[0] - 1.4, 0)
			b.cable(t[0] * o, t[1] * o, 2.6)
			b.cable(t[1] * o, t[2] * o, 2.6)
			b.cable(t[0] * o, t[0] * o + Vector3(6, 0, 80), 2.6)
	# Tunnel mouth.
	for x in [-2.0, 2.0]:
		b.piece("floor_concrete", LevelBuilder.at(Vector3(x, -0.03, -52.75)))
	b.piece("tunnel_portal", LevelBuilder.at(Vector3(0, -0.1, -54.0)), "", true)
	for s in [-1, 1]:
		b.solid(LevelBuilder.at(Vector3(s * 6.6, 4, -54.3)), Vector3(5.2, 9, 1.4))
	for i in 3:
		b.piece("tunnel", LevelBuilder.at(Vector3(0, 0, -58.4 - i * 8.0)), "", false)
		b.solid(LevelBuilder.at(Vector3(0, -0.15, -58.4 - i * 8.0)), Vector3(8, 0.3, 8))
		for s in [-1, 1]:
			b.solid(LevelBuilder.at(Vector3(s * 4.0, 3, -58.4 - i * 8.0)), Vector3(0.5, 6, 8))
	b.solid(LevelBuilder.at(Vector3(0, 3, -78.5)), Vector3(9, 6, 0.4))
	for i in 4:
		b.piece("wall_plain", LevelBuilder.at(Vector3(-2.0 + 4.0 * (i % 2), 4.0 * (i / 2), -78.0)), "", false)
	b.lamp(Vector3(-3.8, 3.0, -62.0), 90.0, {"circuit": "yard", "lit": false, "energy": 2.0})
	b.lamp(Vector3(3.8, 3.0, -70.0), -90.0, {"circuit": "yard", "lit": false, "energy": 2.0})
	b.sign("gallery", Vector3(0, 6.6, -53.25), 0.0, 3.4)
	b.zone("portal", Vector3(0, 2, -60.0), Vector3(8, 5, 4))
	for x in [-1.0, 1.0]:
		b.piece("cliff", LevelBuilder.at(Vector3(x * 15.5, -1.5, -58.5), x * 70.0, 0.9), "", true)
	var clear := func(x: float, z: float) -> bool:
		var w := 30.0 if z < 20.0 and z > -38.0 else 9.0
		return absf(x - road.call(z)) > w and not (z < -50.0 and absf(x) < 13.0) and Vector2(x + 17, z - 48).length() > 4.0
	_trees(b, Rect2(-62, -92, 124, 206), 1150, h, clear)
	_rocks(b, Rect2(-50, -60, 100, 165), 420, h, func(x: float, z: float) -> bool: return absf(x - road.call(z)) > (28.0 if z < 20.0 and z > -36.0 else 5.4) and not (z < -48.0 and absf(x) < 9.0))
	b.finish(get_tree(), AABB(Vector3(-28, -10, -72), Vector3(56, 14, 176)))


# --------------------------------------------------------------------------- 2 The Long Gallery

func _interior(r: Level) -> void:
	r.sky = {"zenith": Color(0, 0, 0), "horizon": Color(0, 0, 0), "glow_strength": 0.0, "cloud_cover": 0.0, "cloud_lit": Color(0, 0, 0), "cloud_dark": Color(0, 0, 0), "stars": 0.0}
	r.ambient_color = Color(0.30, 0.38, 0.46)
	r.ambient_energy = 0.62
	r.fog_color = Color(0.045, 0.055, 0.065)
	r.fog_density = 0.012
	r.fog_volumetric = 0.022
	r.dust = 1.0
	r.exposure = 1.55


func _long_gallery() -> void:
	var b := LevelBuilder.new("long_gallery")
	var r := b.root
	_interior(r)
	r.beds = ["amb_interior", "amb_hum"]
	r.wetness = 0.25
	r.spawn = LevelBuilder.at(Vector3(14, 0.1, 98), 0.0)
	var o := Vector3.ZERO
	var rows := [
		"...EEE.......",
		"...EEE.......",
		"HHHHHHHHMM...",
		"HHHHHHHH.M...",
		"HHHHHHHH.MSSS",
		"HHHHHHHH.MSSS",
		"HHHHHHHH.MSSS",
		"HHHHHHHH.M...",
		"HHHHHHHH.M...",
		"HHHHHHHHCCC..",
		"HHHHHHHHCCC..",
		"HHHHHHHHCCC..",
		"..LLL....M...",
		"..LLLMMMMM...",
		"..LLL..KK....",
		"..LLL..KK....",
	]
	b.grid(o, rows, {
		"H": {"tiers": 3, "walls": ["wall", "wall", "wall_panel"]},
		"L": {"tiers": 2, "walls": ["wall", "wall_panel"]},
		"C": {"walls": ["wall_panel"]}, "M": {"walls": ["wall", "wall_panel", "wall"]},
		"K": {"walls": ["wall"]}, "S": {"walls": ["wall"]}, "E": {"walls": ["wall_panel"]},
	}, {
		"3,15,S": "door", "3,12,N": "door", "4,13,E": "open", "7,13,S": "door", "9,12,N": "door",
		"8,9,W": "window", "8,10,W": "window", "8,11,W": "door", "9,9,N": "door", "7,2,E": "door",
		"9,5,E": "door", "4,2,N": "door",
	})
	b.grid_door(o, 3, 15, "S")
	b.grid_door(o, 3, 11, "S", {"id": "hall_door", "locked": true, "lock_text": "Locked from the control room"})
	b.grid_door(o, 7, 13, "S")
	b.grid_door(o, 9, 12, "N")
	b.grid_door(o, 7, 11, "E", {"id": "hall_door_c", "locked": true, "lock_text": "Locked. Use the control terminal"})
	b.grid_door(o, 9, 9, "N")
	b.grid_door(o, 7, 2, "E", {"id": "hall_door", "locked": true, "lock_text": "Locked from the control room"})
	b.grid_door(o, 9, 5, "E")
	b.grid_door(o, 4, 2, "N", {"id": "exit_door", "locked": true, "lock_text": "No power. Restart the turbines"})
	# Approach tunnel, blocked behind by the fall that let the player in.
	for i in 5:
		var z := 68.0 + i * 8.0
		b.piece("tunnel", LevelBuilder.at(Vector3(14, 0, z)), "", false)
		b.solid(LevelBuilder.at(Vector3(14, -0.15, z)), Vector3(8, 0.3, 8))
		for s in [-1, 1]:
			b.solid(LevelBuilder.at(Vector3(14 + s * 3.95, 3, z)), Vector3(0.9, 6, 8))
	b.solid(LevelBuilder.at(Vector3(14, 3, 103.0)), Vector3(9, 6, 2.0))
	for i in 7:
		b.piece("rock_1", LevelBuilder.at(Vector3(10.6 + i * 1.15, 0.2 + (i % 3) * 1.4, 103.0 + (i % 2) * 0.8), i * 57.0, 0.9), "", false)
	for i in 4:
		b.piece("rock_1", LevelBuilder.at(Vector3(11.6 + i * 1.6, 3.4, 103.6), i * 91.0, 0.95), "", false)
	b.lamp(Vector3(10.35, 2.95, 90.0), 90.0, {"energy": 2.4, "flicker": 0.6})
	b.lamp(Vector3(17.65, 2.95, 78.0), -90.0, {"energy": 2.8})
	b.lamp(Vector3(10.35, 2.95, 67.5), 90.0, {"energy": 2.8})
	b.piece("crate", LevelBuilder.at(Vector3(16.3, 0, 84), 12.0))
	b.piece("barrel", LevelBuilder.at(Vector3(16.6, 0, 85.4)), "box", false, "metal")
	b.pickup("battery", Vector3(16.3, 1.12, 84.0))
	# Lobby
	b.zone("lobby", Vector3(14, 2, 58), Vector3(12, 4, 6))
	for x in [9.2, 18.8]:
		b.piece("column", LevelBuilder.at(Vector3(x, 0, 56)))
		b.piece("column", LevelBuilder.at(Vector3(x, 4, 56)), "", false)
	b.piece("desk", LevelBuilder.at(Vector3(10.0, 0, 51.2), 0.0))
	b.piece("locker", LevelBuilder.at(Vector3(8.45, 0, 60.4), 90.0))
	b.piece("console", LevelBuilder.at(Vector3(17.6, 0, 50.9), 0.0))
	b.sign("gallery", Vector3(14, 3.6, 48.35), 0.0, 2.4)
	b.sign("patrol", Vector3(11.0, 2.0, 48.36), 0.0, 1.2)
	b.lamp(Vector3(8.2, 4.6, 54), 90.0, {"energy": 3.4, "reach": 13.0})
	b.lamp(Vector3(19.8, 4.6, 60), -90.0, {"energy": 3.0, "reach": 13.0})
	b.sentinel([Vector3(14, 0, 51.5), Vector3(14, 0, 57.5), Vector3(24, 0, 54), Vector3(36, 0, 54)])
	# Maintenance corridor, locker room, store
	b.tube(Vector3(24, 3.35, 54), 90.0, {"flicker": 0.5})
	b.tube(Vector3(34, 3.35, 54), 90.0)
	b.tube(Vector3(38, 3.35, 30), 0.0, {"energy": 4.0})
	b.tube(Vector3(38, 3.35, 18), 0.0, {"flicker": 0.4})
	b.tube(Vector3(36, 3.35, 10), 90.0, {"color": Color(1.0, 0.7, 0.45)})
	b.piece("pipe_run", LevelBuilder.at(Vector3(39.95, 0, 27), -90.0), "box", false, "metal")
	b.piece("barrel", LevelBuilder.at(Vector3(36.6, 0, 33.2)), "box", false, "metal")
	b.piece("locker", LevelBuilder.at(Vector3(29.6, 0, 63.6), 180.0))
	b.piece("locker", LevelBuilder.at(Vector3(31.2, 0, 63.6), 180.0))
	b.piece("desk", LevelBuilder.at(Vector3(34.6, 0, 62.8), 90.0))
	b.pickup("medkit", Vector3(34.6, 0.79, 62.6))
	b.pickup("schematic", Vector3(28.8, 0.0, 57.2), "sch_2a")
	b.tube(Vector3(32, 3.35, 60), 0.0, {"color": Color(1.0, 0.78, 0.55), "energy": 3.6})
	for c in [[42, 18, 8], [43.4, 18.4, 40], [50, 26, 15], [48.6, 26.4, 60], [50.4, 24.5, 5], [44, 26.6, 30]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], 0, c[1]), c[2]))
	b.piece("server_rack", LevelBuilder.at(Vector3(47, 0, 16.8), 0.0))
	b.piece("server_rack", LevelBuilder.at(Vector3(48, 0, 16.8), 0.0))
	b.pickup("schematic", Vector3(50.8, 0.0, 17.2), "sch_2b")
	b.pickup("battery", Vector3(50.2, 1.12, 26.0))
	b.tube(Vector3(46, 3.35, 22), 90.0, {"flicker": 0.3})
	# Control room
	b.device("hall_terminal", "console", Vector3(34.4, 0, 39.6), 90.0, {"prompt": "Release hall locks", "hold": 1.4, "gated": true, "sound": "power_up", "done_text": "Hall doors released"})
	b.piece("console", LevelBuilder.at(Vector3(34.4, 0, 37.4), 90.0))
	b.piece("server_rack", LevelBuilder.at(Vector3(43.3, 0, 40), -90.0))
	b.piece("server_rack", LevelBuilder.at(Vector3(43.3, 0, 41), -90.0))
	b.piece("server_rack", LevelBuilder.at(Vector3(43.3, 0, 42), -90.0))
	b.piece("desk", LevelBuilder.at(Vector3(41.8, 0, 46.6), 180.0))
	b.pickup("battery", Vector3(41.4, 0.79, 46.6))
	b.tube(Vector3(38, 3.35, 42), 0.0, {"energy": 4.4})
	b.watcher(Vector3(42.6, 3.98, 37.2), 215.0, {"sweep": 40.0, "tilt": 40.0})
	# Turbine hall
	for i in 3:
		var z := 15.0 + i * 13.0
		var n := i + 1
		b.place(PropSpin.new(), LevelBuilder.at(Vector3(16, 0, z), i * 40.0), {"model": "turbine", "circuit": "turbine_%d" % n}, "Turbine")
		for k in 8:
			var a := k * TAU / 16
			b.solid(Transform3D(Basis(Vector3.UP, a), Vector3(16, 2.5, z)), Vector3(6.1, 5, 1.35))
		var east := i % 2 == 0
		var cx := 24.4 if east else 7.6
		b.piece("column", LevelBuilder.at(Vector3(cx, 0, z)))
		b.device("turbine_%d" % n, "breaker", Vector3(cx + (-0.36 if east else 0.36), 0, z), -90.0 if east else 90.0, {"prompt": "Restart turbine %d" % n, "hold": 1.6, "gated": true, "circuit": "turbine_%d" % n, "sound": "power_up", "done_text": "Turbine %d running" % n})
		b.lamp(Vector3(16, 10.6, z - 6.5), 0.0, {"model": "lamp_tube", "spot": true, "spot_angle": 46.0, "reach": 17.0, "energy": 22.0, "light_offset": Vector3(0, -0.2, 0), "color": Color(1.0, 0.8, 0.56), "flicker": 0.3 if i == 1 else 0.0})
		b.lamp(Vector3(0.2 if east else 31.8, 3.4, z), 90.0 if east else -90.0, {"circuit": "turbine_%d" % n, "lit": false, "energy": 3.4, "reach": 14.0, "color": Color(0.6, 0.95, 0.85)})
	for z in [9.0, 21.5, 34.5, 47.0]:
		for x in [2.6, 29.4]:
			for t in 3:
				b.piece("column", LevelBuilder.at(Vector3(x, t * 4.0, z)), "box" if t == 0 else "", false)
		for i in 4:
			b.piece("girder", LevelBuilder.at(Vector3(4 + i * 8, 11.3, z)), "", false)
	for c in [[10, 21, 14], [11.4, 21.6, 50], [21, 22, 5], [22, 34.6, 35], [20.6, 35, 80], [9.4, 35, 22], [5.4, 27, 10], [26.8, 28, 60], [27, 9.6, 30], [5, 10, 12]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], 0, c[1]), c[2]))
	b.piece("crate", LevelBuilder.at(Vector3(10.6, 1.1, 21.2), 30.0))
	b.piece("pipe_run", LevelBuilder.at(Vector3(20, 0, 8.05), 0.0), "box", false, "metal")
	b.piece("pipe_run", LevelBuilder.at(Vector3(26, 0, 47.9), 180.0), "box", false, "metal")
	for x in [6.0, 26.0]:
		b.place(PropSpin.new(), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.3), Vector3(x, 9.0, 8.25)), {"model": "fan", "running": true, "axis": Vector3.BACK, "speed": 2.5}, "Fan")
	b.pickup("battery", Vector3(5.4, 1.12, 27.0))
	b.pickup("medkit", Vector3(27.0, 1.12, 9.6))
	b.pickup("schematic", Vector3(1.2, 0.0, 46.6), "sch_2c")
	b.sentinel([Vector3(11.5, 0, 45), Vector3(5, 0, 38), Vector3(5, 0, 24), Vector3(11, 0, 24.8)])
	b.sentinel([Vector3(21, 0, 10), Vector3(27, 0, 20), Vector3(27, 0, 35), Vector3(20.5, 0, 24.6)])
	b.sentinel([Vector3(8, 0, 10), Vector3(25, 0, 12)])
	b.watcher(Vector3(16, 11.2, 21.5), 180.0, {"sweep": 80.0, "tilt": 58.0})
	b.sign("voltage", Vector3(0.36, 2.2, 21), 90.0, 1.6)
	b.sign("sluice", Vector3(18, 3.62, 8.36), 0.0, 2.0)
	# North stair head
	b.lamp(Vector3(12.3, 3.0, 4), 90.0, {"circuit": "exit", "lit": false, "energy": 3.0})
	b.lamp(Vector3(23.7, 3.0, 4), -90.0, {"circuit": "exit", "lit": false, "energy": 3.0})
	b.piece("railing", LevelBuilder.at(Vector3(14, 0, 1.6)), "box", false, "metal")
	b.piece("railing", LevelBuilder.at(Vector3(22, 0, 1.6)), "box", false, "metal")
	b.zone("lift", Vector3(18, 2, 2.6), Vector3(10, 4, 4))
	b.finish(get_tree(), AABB(Vector3(-2, -1, -2), Vector3(58, 6, 108)))


# ----------------------------------------------------------------------------------- 3 Undertow

func _undertow() -> void:
	var b := LevelBuilder.new("undertow")
	var r := b.root
	_interior(r)
	r.ambient_color = Color(0.26, 0.42, 0.47)
	r.ambient_energy = 0.95
	r.fog_color = Color(0.03, 0.055, 0.06)
	r.fog_volumetric = 0.03
	r.wetness = 0.9
	r.beds = ["amb_water", "amb_interior"]
	var up := Vector3(0, 4, 52)
	r.spawn = LevelBuilder.at(Vector3(30, 4.1, 58.4), 0.0)
	var rows := [
		"..XXX.........",
		"..XXX....AAAA.",
		"FFFFFFF..AAAA.",
		"FFFFFFFPPAAAA.",
		"FFFFFFF..P....",
		"FFFFFFF..P....",
		"FFFFFFF..PVVVV",
		"..P......PVVVV",
		"..P......PVVVV",
		"BBBB..SSSP....",
		"BBBB..SSSP....",
		"BBBBPPSSS.....",
		"BBBB..SSS.....",
	]
	b.grid(Vector3.ZERO, rows, {
		"F": {"tiers": 2, "floor": "floor_concrete", "walls": ["wall", "wall", "wall_panel"]},
		"S": {"tiers": 2, "floor": "floor_concrete", "walls": ["wall"]},
		"A": {"floor": "floor_concrete", "walls": ["wall", "wall_panel"]}, "B": {"floor": "floor_concrete", "walls": ["wall", "wall_panel"]},
		"V": {"floor": "floor_concrete", "walls": ["wall", "wall_panel"]}, "P": {"floor": "floor_concrete", "walls": ["wall"]},
		"X": {"floor": "floor_tile", "walls": ["wall_panel"]},
	}, {
		"6,12,S": "upper", "7,12,S": "upper", "8,12,S": "upper",
		"8,10,E": "open", "9,7,E": "door", "9,4,N": "door", "9,3,W": "door", "6,3,E": "door",
		"6,11,W": "open", "4,11,W": "door", "2,9,N": "door", "2,6,S": "door", "3,2,N": "door",
	})
	b.grid(up, ["......UUU", "......UUU"], {"U": {"walls": ["wall_panel"]}}, {"6,0,N": "open", "7,0,N": "open", "8,0,N": "open"})
	b.grid_door(Vector3.ZERO, 9, 7, "E")
	b.grid_door(Vector3.ZERO, 9, 4, "N", {"id": "node_door", "locked": true, "lock_text": "Held shut by the water. Drain the level"})
	b.grid_door(Vector3.ZERO, 9, 3, "W")
	b.grid_door(Vector3.ZERO, 6, 3, "E")
	b.grid_door(Vector3.ZERO, 3, 11, "E", {"id": "node_door", "locked": true, "lock_text": "Held shut by the water. Drain the level"})
	b.grid_door(Vector3.ZERO, 2, 9, "N")
	b.grid_door(Vector3.ZERO, 2, 6, "S")
	b.grid_door(Vector3.ZERO, 3, 2, "N", {"id": "sluice_exit", "locked": true, "lock_text": "The Warden is holding this door"})
	b.place(WaterLevel.new(), LevelBuilder.at(Vector3(28, 0.52, 26)), {"size": Vector2(58, 54), "circuit": "drain", "drop": 0.75}, "Water")
	# Stair from the upper landing
	b.piece("stairs", LevelBuilder.at(Vector3(30, 2, 50), 180.0), "ramp")
	b.piece("stairs", LevelBuilder.at(Vector3(30, 0, 46), 180.0), "ramp")
	b.piece("floor_concrete", Transform3D(Basis.IDENTITY.scaled(Vector3(1, 6.6, 1)), Vector3(30, 1.98, 50)), "box")
	for x in [26.0, 34.0]:
		b.piece("railing", LevelBuilder.at(Vector3(x, 4, 52.1)), "box", false, "metal")
	b.lamp(Vector3(24.2, 6.6, 56), 90.0, {"energy": 3.0})
	b.piece("locker", LevelBuilder.at(Vector3(35.6, 4, 57.4), -90.0))
	b.piece("crate", LevelBuilder.at(Vector3(25.2, 4, 58.6), 20.0))
	b.pickup("battery", Vector3(25.2, 5.12, 58.6))
	b.sign("sluice", Vector3(24.36, 6.4, 53.8), 90.0, 1.6)
	b.lamp(Vector3(24.2, 3.0, 42), 90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0), "flicker": 0.4})
	b.zone("lower", Vector3(30, 1, 40), Vector3(12, 3, 7))
	b.piece("barrel", LevelBuilder.at(Vector3(34.6, 0, 37.4)), "box", false, "metal")
	b.piece("crate", LevelBuilder.at(Vector3(25.4, 0, 37.6), 10.0))
	# East passage and valve room
	b.lamp(Vector3(36.2, 2.9, 34), 90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0)})
	b.lamp(Vector3(36.2, 2.9, 20), 90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0), "flicker": 0.5})
	b.device("sluice_valve", "valve", Vector3(53.2, 0, 30), -90.0, {"prompt": "Open sluice valve", "hold": 2.2, "gated": true, "circuit": "drain", "sound": "valve", "done_text": "Sluice open. Water falling"})
	b.piece("pipe_run", LevelBuilder.at(Vector3(50, 0, 35.9), 180.0), "box", false, "metal")
	b.piece("pipe_run", LevelBuilder.at(Vector3(46, 0, 35.9), 180.0), "box", false, "metal")
	for c in [[44.5, 28, 8], [47.5, 31.4, 33], [44.0, 33.2, 12]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], 0, c[1]), c[2]))
	b.lamp(Vector3(48, 2.95, 24.2), 0.0, {"energy": 3.0, "color": Color(1.0, 0.72, 0.42)})
	b.watcher(Vector3(49, 3.98, 25.4), 0.0, {"sweep": 60.0, "tilt": 38.0})
	b.sentinel([Vector3(51.5, 0, 26.5), Vector3(46, 0, 29.4), Vector3(51, 0, 33.4)])
	b.pickup("battery", Vector3(44.5, 1.12, 28.0))
	b.pickup("schematic", Vector3(54.9, 0.0, 25.2), "sch_3a")
	# Relay room A
	b.device("relay_1", "relay_node", Vector3(47.5, 0, 9), 20.0, {"prompt": "Break relay", "hold": 1.6, "gated": true, "sound": "shutdown", "done_text": "Relay 1 broken"})
	for i in 4:
		b.piece("server_rack", LevelBuilder.at(Vector3(41 + i, 0, 4.8), 0.0))
	b.piece("column", LevelBuilder.at(Vector3(43, 0, 11)))
	b.piece("crate", LevelBuilder.at(Vector3(49.8, 0, 13.4), 40.0))
	b.tube(Vector3(46, 3.35, 6.6), 90.0, {"color": Color(1.0, 0.5, 0.3), "energy": 4.0})
	b.sentinel([Vector3(50, 0, 6.4), Vector3(50, 0, 11.4), Vector3(41, 0, 13.6), Vector3(41, 0, 7.4)])
	b.pickup("medkit", Vector3(37.0, 0.0, 5.2))
	# Relay room B
	b.device("relay_2", "relay_node", Vector3(5.5, 0, 44), 80.0, {"prompt": "Break relay", "hold": 1.6, "gated": true, "sound": "shutdown", "done_text": "Relay 2 broken"})
	b.piece("server_rack", LevelBuilder.at(Vector3(.8, 0, 48), 90.0))
	b.piece("server_rack", LevelBuilder.at(Vector3(.8, 0, 47), 90.0))
	b.piece("column", LevelBuilder.at(Vector3(10, 0, 41)))
	b.piece("crate", LevelBuilder.at(Vector3(12.6, 0, 48.6), 10.0))
	b.piece("crate", LevelBuilder.at(Vector3(3.6, 0, 38.4), 60.0))
	b.tube(Vector3(8, 3.35, 46), 0.0, {"color": Color(1.0, 0.5, 0.3), "energy": 4.0, "flicker": 0.3})
	b.sentinel([Vector3(8.5, 0, 38.6), Vector3(13.4, 0, 41.5), Vector3(9.2, 0, 47.6)])
	b.pickup("schematic", Vector3(1.0, 0.0, 37.2), "sch_3b")
	b.pickup("battery", Vector3(12.6, 1.12, 48.6))
	b.lamp(Vector3(20, 2.9, 44.2), 0.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0)})
	b.lamp(Vector3(8.2, 2.9, 32), 90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0)})
	# Flood gallery
	for x in [6.0, 14.0, 22.0]:
		for z in [12.0, 24.0]:
			b.piece("column", LevelBuilder.at(Vector3(x, 0, z)))
			b.piece("column", LevelBuilder.at(Vector3(x, 4, z)), "", false)
	for z in [12.0, 24.0]:
		for i in 3:
			b.piece("girder", LevelBuilder.at(Vector3(4 + i * 8, 7.35, z)), "", false)
	b.device("relay_3", "relay_node", Vector3(14, 0, 18), 0.0, {"prompt": "Break relay", "hold": 1.6, "gated": true, "sound": "shutdown", "done_text": "Relay 3 broken"})
	for c in [[9.4, 14, 20], [10.6, 14.8, 50], [19, 21.6, 15], [20, 11, 70], [4, 20, 5], [24.6, 17.6, 25]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], 0, c[1]), c[2]))
	b.lamp(Vector3(14, 7.4, 18), 0.0, {"model": "lamp_tube", "spot": true, "spot_angle": 50.0, "reach": 14.0, "energy": 24.0, "light_offset": Vector3(0, -0.2, 0), "color": Color(1.0, 0.55, 0.32)})
	b.lamp(Vector3(0.2, 3.2, 12), 90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0)})
	b.lamp(Vector3(27.8, 3.2, 24), -90.0, {"energy": 4.2, "reach": 14.0, "color": Color(0.65, 0.92, 1.0), "flicker": 0.4})
	b.sentinel([Vector3(18, 0, 14.6), Vector3(25, 0, 14), Vector3(25, 0, 26), Vector3(17.6, 0, 25)])
	b.sentinel([Vector3(3, 0, 26), Vector3(3, 0, 10), Vector3(10.4, 0, 10), Vector3(10, 0, 22)])
	b.watcher(Vector3(14, 7.9, 9.4), 0.0, {"sweep": 50.0, "tilt": 46.0})
	b.pickup("battery", Vector3(20, 1.12, 11.0))
	b.pickup("medkit", Vector3(1.0, 0.0, 26.8))
	# North sluice
	b.lamp(Vector3(8.2, 2.9, 4), 90.0, {"circuit": "exit", "lit": false, "energy": 3.0, "color": Color(0.7, 1.0, 0.9)})
	b.sign("array", Vector3(14, 3.0, 0.36), 0.0, 2.0)
	b.zone("sluice_out", Vector3(14, 1.5, 3), Vector3(11, 3, 5))
	b.finish(get_tree(), AABB(Vector3(-2, -1, -2), Vector3(60, 7, 64)))


# --------------------------------------------------------------------------------- 4 Shadowline

func _shadowline() -> void:
	var b := LevelBuilder.new("shadowline")
	var r := b.root
	r.sky = {"zenith": Color(0.010, 0.018, 0.045), "horizon": Color(0.055, 0.085, 0.14), "glow_color": Color(0.3, 0.4, 0.55), "glow_strength": 0.15, "cloud_lit": Color(0.10, 0.12, 0.17), "cloud_dark": Color(0.015, 0.02, 0.035), "cloud_cover": 0.36, "stars": 1.0, "aurora": 0.30, "moon": 1.0}
	r.sun_color = Color(0.62, 0.74, 1.0)
	r.sun_energy = 0.55
	r.sun_angles = Vector3(-32, 205, 0)
	r.sun_exposure = 0.12
	r.ambient_color = Color(0.24, 0.36, 0.52)
	r.ambient_energy = 0.42
	r.fog_color = Color(0.07, 0.10, 0.15)
	r.fog_density = 0.005
	r.fog_volumetric = 0.011
	r.snowfall = 0.45
	r.exposure = 1.3
	r.beds = ["amb_wind"]
	var trail := func(z: float) -> float:
		return sin((z - 18.0) * 0.07) * 7.0 * bump(z, 18.0, 36.0)
	var h := func(x: float, z: float) -> float:
		var top := bump(z, 28.0, 14.0)
		var w := lerpf(4.5, 27.0, top)
		var d := maxf(absf(x - trail.call(z)) - w, 0.0)
		var base := -14.0 * bump(z, 16.0, 78.0)
		var wild := _noise.get_noise_2d(x, z)
		# Below the crown the ground rises beside the trail; on the crown it falls away.
		# The fall levels out near 60 m, so the far ranges meet it instead of standing on cut edges.
		var fall := pow(d, 1.25) * 0.55
		fall /= 1.0 + fall / 60.0
		var side := lerpf(pow(d, 1.3) * 0.7 * (1.0 - bump(d, 6.0, 26.0)), -fall, top)
		var lip := top * bump(d, 0.0, 2.5) * (1.0 - bump(d, 3.0, 7.0)) * 2.4
		var back := bump(z, -38.0, -56.0) * 15.0 * (1.0 - bump(absf(x), 16.0, 60.0) * 0.7)
		var end := valley_end(z - 84.0, 0.9)
		var far := clampf((Vector2(x, z).length() - 85.0) / 150.0, 0.0, 1.0)
		var y := base + side + lip + back + end + wild * (0.3 + minf(d, 9.0) * 0.4) + (_far(x, z) - 45.0) * far
		y = lerpf(y, 0.0, pad(x, z, Rect2(-24, -36, 48, 46), 6.0))
		return lerpf(y, -0.55, pad(x, z, Rect2(-14.3, -68.3, 28.6, 32.2), 0.7))
	var path := func(x: float, z: float) -> float:
		return maxf(clampf(1.1 - absf(x - trail.call(z)) / 2.8, 0.0, 1.0), 0.5 * pad(x, z, Rect2(-18, -32, 36, 34), 7.0))
	b.terrain(Rect2(-64, -96, 128, 192), 1.0, h, path, true)
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, path, false, Rect2(-60, -90, 120, 180), 0.8)
	var y := func(x: float, z: float) -> Vector3: return Vector3(x, h.call(x, z), z)
	r.spawn = LevelBuilder.at(y.call(trail.call(76.0), 76.0) + Vector3.UP * 0.1, 0.0)
	b.lamp(y.call(trail.call(72.0) + 3.6, 72.0), 250.0, {"model": "work_light", "outdoor": true, "spot": true, "spot_angle": 44.0, "reach": 14.0, "energy": 8.0, "pitch": -14.0, "light_offset": Vector3(0, 1.8, 0.2)})
	b.lamp(y.call(trail.call(44.0) - 3.8, 44.0), 70.0, {"model": "work_light", "outdoor": true, "spot": true, "spot_angle": 44.0, "reach": 14.0, "energy": 8.0, "pitch": -14.0, "light_offset": Vector3(0, 1.8, 0.2), "flicker": 0.5})
	for i in 7:
		var z := 70.0 - i * 8.0
		b.piece("railing", LevelBuilder.at(y.call(trail.call(z) + 4.2, z) - Vector3.UP * 0.1, 90.0 + 14.0 * cos(z * 0.07)), "box", true, "metal")
	b.pickup("battery", y.call(trail.call(58.0) - 3.0, 58.0) + Vector3.UP * 0.05)
	b.zone("array", y.call(0, 9.0) + Vector3.UP, Vector3(40, 8, 5))
	b.sign("array", y.call(4.6, 15.0) + Vector3.UP * 1.9, 0.0, 2.0)
	b.piece("railing", LevelBuilder.at(y.call(4.6, 14.9)), "box", true, "metal")
	# Three dishes
	var spots := [[-16.0, -4.0, 30.0, 70.0], [15.5, -2.0, -50.0, -80.0], [-13.0, -25.0, 80.0, 60.0]]
	for i in 3:
		var s: Array = spots[i]
		b.device("dish_%d" % (i + 1), "dish", Vector3(s[0], 0, s[1]), s[2], {"prompt": "Turn dish %d" % (i + 1), "hold": 1.8, "gated": true, "turns": s[3], "sound": "door", "outdoor": true, "done_text": "Dish %d aligned" % (i + 1)})
		b.piece("transformer", LevelBuilder.at(Vector3(s[0] + (-4.6 if s[0] < 0 else 4.6), 0, s[1] + 3.4), 90.0, 0.8), "box", true, "metal")
	for c in [[-4, 2, 12], [-5.2, 2.6, 44], [6, -8, 20], [7.3, -8.4, 66], [-5, -14, 31], [-3.8, -13.4, 8], [8, -20, 25], [9.3, -20.6, 3], [16, -14, 40], [-20, -14, 9], [0, -22, 18], [18.6, -26, 14], [10, 4, 35], [-10, -11, 50]]:
		b.piece("crate", LevelBuilder.at(Vector3(c[0], -0.04, c[1]), c[2]), "box", true)
	b.piece("crate", LevelBuilder.at(Vector3(-4.6, 1.1, 2.3), 28.0), "box", true)
	b.piece("crate", LevelBuilder.at(Vector3(8.6, 1.1, -20.3), 12.0), "box", true)
	for c in [[5.0, -9.4], [-6.2, -13.2], [1.4, -23.2], [17, -15.6]]:
		b.piece("barrel", LevelBuilder.at(Vector3(c[0], -0.02, c[1]), c[0] * 40), "box", true, "metal")
	b.pickup("medkit", Vector3(-4.2, 0.02, -12.2))
	b.pickup("battery", Vector3(9.3, 1.06, -20.6))
	b.pickup("battery", Vector3(-20, 1.06, -14.0))
	b.pickup("schematic", Vector3(20.6, 0.02, -31.4), "sch_4a")
	b.flood(Vector3(1.0, 0, -4.0), 25.0, {"color": Color(0.8, 0.9, 1.0)})
	b.flood(Vector3(12.5, 0, -26.0), 235.0, {"color": Color(0.8, 0.9, 1.0)})
	b.flood(Vector3(-20.5, 0, -30.0), 80.0, {"color": Color(0.8, 0.9, 1.0), "flicker": 0.4})
	b.sentinel([Vector3(-9, 0, 5), Vector3(-10, 0, -8), Vector3(2, 0, -12)])
	b.sentinel([Vector3(13, 0, 6), Vector3(12, 0, -12), Vector3(20, 0, -20)])
	b.sentinel([Vector3(-4, 0, -30), Vector3(-19, 0, -20), Vector3(4, 0, -18)])
	for p in [Vector3(21.5, 0, 5.5), Vector3(-22, 0, 7), Vector3(20.6, 0, -9.6)]:
		b.sentinel([p], {"asleep": true})
	b.piece("pylon", LevelBuilder.at(y.call(33.0, -16.0) - Vector3.UP * 0.4, 30.0), "", true)
	b.piece("pylon", LevelBuilder.at(y.call(-38.0, 22.0) - Vector3.UP * 0.4, 60.0), "", true)
	# Bunker and core chamber
	var o := Vector3(-14, 0, -68)
	b.grid(o, ["CCCCCCC", "CCCCCCC", "CCCCCCC", "CCCCCCC", "CCCCCCC", "CCCCCCC", "..AAA..", "..AAA.."],
		{"C": {"tiers": 3, "walls": ["wall_panel", "wall"], "roof_snow": true}, "A": {"walls": ["wall_panel"], "roof_snow": true}},
		{"3,7,S": "door", "3,6,N": "open"})
	b.grid_door(o, 3, 7, "S", {"id": "core_door", "locked": true, "lock_text": "The Warden is holding this door", "stays_open": true, "outdoor": true})
	b.device("uplink", "console", Vector3(5.4, 0, -34.9), 0.0, {"prompt": "Start uplink", "hold": 1.6, "gated": true, "sound": "power_up", "outdoor": true, "done_text": "Uplink started"})
	b.lamp(Vector3(-2.2, 3.1, -35.65), 0.0, {"outdoor": true, "energy": 3.0})
	b.lamp(Vector3(5.4, 3.1, -35.65), 0.0, {"outdoor": true, "energy": 3.0})
	b.sign("core", Vector3(-3.8, 2.2, -35.66), 0.0, 1.6)
	b.lamp(Vector3(-5.8, 3.0, -40), 90.0, {"energy": 2.6, "color": Color(1.0, 0.45, 0.28)})
	b.lamp(Vector3(5.8, 3.0, -40), -90.0, {"energy": 2.6, "color": Color(1.0, 0.45, 0.28)})
	b.zone("core", Vector3(0, 2, -46.5), Vector3(12, 4, 3))
	var core := Vector3(0, 0, -57.5)
	b.place(CoreColumn.new(), LevelBuilder.at(core), {"circuit": "core"}, "Core")
	for k in 4:
		b.solid(Transform3D(Basis(Vector3.UP, k * TAU / 8), core + Vector3.UP * 2.0), Vector3(4.9, 4, 2.0), "metal")
	b.lamp(core + Vector3(0, 4.6, 0), 0.0, {"model": "", "circuit": "core", "energy": 7.0, "reach": 17.0, "color": Color(1.0, 0.36, 0.16), "light_offset": Vector3(0, 0, 3.4)})
	b.lamp(core + Vector3(0, 4.6, 0), 180.0, {"model": "", "circuit": "core", "energy": 7.0, "reach": 17.0, "color": Color(1.0, 0.36, 0.16), "light_offset": Vector3(0, 0, 3.4)})
	b.piece("column", LevelBuilder.at(Vector3(-6.5, 0, -51.0)))
	b.piece("column", LevelBuilder.at(Vector3(6.5, 0, -51.0)))
	b.device("core_cut", "breaker", Vector3(-6.5, 0, -50.63), 0.0, {"prompt": "Cut the Warden off", "hold": 2.4, "gated": true, "sound": "shutdown"})
	b.device("core_keep", "terminal", Vector3(6.5, 0, -50.2), 0.0, {"prompt": "Rewrite its orders", "hold": 2.4, "gated": true, "sound": "power_up"})
	for x in [-12.6, 12.6]:
		for i in 5:
			b.piece("server_rack", LevelBuilder.at(Vector3(x, 0, -48.6 - i * 3.6), 90.0 if x < 0 else -90.0))
	for x in [-10.5, 10.5]:
		for z in [-49.0, -65.0]:
			for t in 3:
				b.piece("column", LevelBuilder.at(Vector3(x, t * 4.0, z)), "box" if t == 0 else "", false)
	b.pickup("schematic", Vector3(0, 0.0, -66.6), "sch_4b")
	var clear := func(x: float, z: float) -> bool:
		return z > 22.0 and absf(x - trail.call(z)) > 8.0
	_trees(b, Rect2(-60, 20, 120, 74), 260, h, clear)
	_rocks(b, Rect2(-50, -70, 100, 160), 420, h, func(x: float, z: float) -> bool: return absf(x - trail.call(z)) > (25.5 if z < 20.0 else 5.0) and not (z < -34.0 and absf(x) < 17.0))
	b.finish(get_tree(), AABB(Vector3(-26, -16, -68), Vector3(52, 24, 152)))


# ---------------------------------------------------------------------------- arena: Turbine Hall

## A two-storey hall ringed by rooms and corridors. Every opening exists four times, mirrored both
## ways, so neither team gets the better half.
func _arena_hall() -> void:
	var b := LevelBuilder.new("arena_hall")
	var r := b.root
	_interior(r)
	r.beds = ["amb_interior", "amb_hum"]
	r.track = "tension"
	r.wetness = 0.45
	r.ambient_energy = 0.55
	r.fog_density = 0.007
	r.fog_volumetric = 0.016
	r.exposure = 1.18
	r.bounce = 0.42
	var rows := [
		"LLLCCCCCCRRR",
		"LLLCCCCCCRRR",
		"LLLHHHHHHRRR",
		"SSHHHHHHHHTT",
		"SSHHHHHHHHTT",
		"SSHHHHHHHHTT",
		"MMMHHHHHHNNN",
		"MMMDDDDDDNNN",
		"MMMDDDDDDNNN"]
	var chips := []
	var plain := {"walls": ["wall", "wall_plain", "wall_plain", "wall_panel"]}
	var zones := {"H": {"tiers": 2, "floor": "floor_tile", "walls": ["wall", "wall_plain", "wall_plain"]}}
	for z in "LRMNSTCD":
		zones[z] = plain.duplicate()
	var links := {}
	for l in [[2, 0, "E", "open"], [2, 1, "E", "door"], [0, 2, "S", "door"], [1, 2, "S", "open"], [2, 2, "E", "door"], [4, 1, "S", "open"], [3, 1, "S", "window"], [1, 3, "E", "door"], [2, 2, "S", "window"]]:
		for mx in [false, true]:
			for mz in [false, true]:
				var side: String = l[2]
				if mx: side = {"E": "W", "W": "E"}.get(side, side)
				if mz: side = {"N": "S", "S": "N"}.get(side, side)
				links["%d,%d,%s" % [11 - l[0] if mx else l[0], 8 - l[1] if mz else l[1], side]] = l[3]
	links["1,4,E"] = "open"
	links["10,4,W"] = "open"
	b.grid(Vector3.ZERO, rows, zones, links)
	# The upper deck, a stair at each end, and cover on top of it.
	for x in [18.0, 22.0, 26.0, 30.0]:
		b.piece("floor_concrete", LevelBuilder.at(Vector3(x, 4.0, 18.0)), "box", false, "metal")
		for z in [16.0, 20.0]:
			b.piece("railing", LevelBuilder.at(Vector3(x, 4.0, z)), "box", false, "metal")
	for x in [16.4, 24.0, 31.6]:
		for z in [16.45, 19.55]:
			b.piece("column", LevelBuilder.at(Vector3(x, -0.28, z)))
	for s in [-1.0, 1.0]:
		var yaw := -90.0 if s < 0 else 90.0
		b.piece("stairs", LevelBuilder.at(Vector3(24 + s * 10.0, 2.0, 18), yaw), "ramp", false, "metal")
		b.piece("stairs", LevelBuilder.at(Vector3(24 + s * 14.0, 0.0, 18), yaw), "ramp", false, "metal")
		b.solid(LevelBuilder.at(Vector3(24 + s * 10.0, 1.0, 18)), Vector3(4, 2, 3.9), "metal")
		for z in [16.4, 19.6]:
			b.piece("wall_plain", LevelBuilder.at(Vector3(24 + s * 10.0, -2.02, 18 + signf(z - 18) * 2.0), 0.0 if z > 18 else 180.0), "", false)
		b.piece("crate", LevelBuilder.at(Vector3(24 + s * 3.0, 4.0, 18.0 + s * 1.0), 8.0 * s))
	# Two turbines fill the middle of the floor and break up the long views.
	for s in [-1.0, 1.0]:
		b.piece("turbine", LevelBuilder.at(Vector3(24, 0, 18 + s * 6.4), 90.0 * s), "", false, "metal")
		var c := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 3.1
		cy.height = 5.0
		c.shape = cy
		c.position = Vector3(24, 2.5, 18 + s * 6.4)
		b.body("metal").add_child(c)
	for q in [[14.0, 10.2, 0.0], [15.4, 10.6, 20.0], [14.6, 14.2, -12.0], [9.4, 14.0, 5.0], [18.2, 14.6, 30.0], [5.0, 4.4, 15.0], [2.2, 9.4, 0.0], [17.0, 4.2, 8.0], [18.4, 4.0, -6.0], [2.4, 14.4, 10.0]]:
		for m in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
			b.piece("crate", LevelBuilder.at(Vector3(24 + (q[0] - 24) * m[0], 0, 18 + (q[1] - 18) * m[1]), q[2] * m[0] * m[1]))
	for q in [[14.7, 10.4, 6.0]]:
		for m in [[1, 1], [-1, -1]]:
			b.piece("crate", LevelBuilder.at(Vector3(24 + (q[0] - 24) * m[0], 1.2, 18 + (q[1] - 18) * m[1]), q[2]))
	for q in [["barrel", 11.0, 9.2, 0.0], ["barrel", 20.6, 1.0, 40.0], ["barrel", 1.0, 1.2, 10.0]]:
		for m in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
			b.piece(q[0], LevelBuilder.at(Vector3(24 + (q[1] - 24) * m[0], 0, 18 + (q[2] - 18) * m[1]), q[3]))
	for s in [1.0, -1.0]:
		var turn := func(x: float, z: float) -> Vector3: return Vector3(24 + (x - 24) * s, 0, 18 + (z - 18) * s)
		var y := 0.0 if s > 0 else 180.0
		b.piece("server_rack", LevelBuilder.at(turn.call(3.0, 0.75), y), "box", false, "metal")
		b.piece("server_rack", LevelBuilder.at(turn.call(4.0, 0.75), y), "box", false, "metal")
		b.piece("server_rack", LevelBuilder.at(turn.call(5.0, 0.75), y), "box", false, "metal")
		b.piece("transformer", LevelBuilder.at(turn.call(24.0, 1.8), y), "box", false, "metal")
		b.piece("console", LevelBuilder.at(turn.call(0.9, 18.0), y + 90.0), "box", false, "metal")
		b.piece("locker", LevelBuilder.at(turn.call(0.7, 6.0), y + 90.0), "box", false, "metal")
		b.piece("locker", LevelBuilder.at(turn.call(0.7, 7.5), y + 90.0), "box", false, "metal")
	# What a working plant leaves about: stores along the walls, ducts under the roof, barriers on the floor.
	for m in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
		var spot := func(x: float, z: float, up := 0.0, turn := 0.0) -> Transform3D:
			return LevelBuilder.at(Vector3(24 + (x - 24) * m[0], up, 18 + (z - 18) * m[1]), turn * m[0] * m[1] + (0.0 if m[1] > 0 else 180.0))
		for q in [["rack", 7.4, 0.6, 0.0], ["cart", 9.6, 1.0, 4.0], ["tool_chest", 6.4, 0.55, 0.0], ["barrier", 17.2, 12.3, 62.0], ["barrier_tall", 13.3, 16.0, 88.0], ["wood_case", 10.6, 14.2, 82.0], ["wood_case", 3.4, 10.7, 12.0], ["generator", 13.4, 0.9, 8.0], ["ammo_case", 18.0, 5.3, 35.0], ["extinguisher", 12.55, 5.0, 90.0], ["gas_tank", 21.3, 0.8, 0.0], ["hand_truck", 11.4, 7.6, 200.0]]:
			b.piece(q[0], spot.call(q[1], q[2], 0.0, q[3]), "box", false, "metal")
		b.piece("ammo_case", spot.call(5.0, 4.4, 1.17, 40.0), "box", false, "metal")
		for z in [2.0, 5.6, 9.2]:
			b.piece("duct", spot.call(9.4, z, 3.42), "")
		for z in [10.1, 13.7]:
			b.piece("duct", spot.call(13.1, z, 7.35), "")
	# Painted walkways, worn by boots, and the small things people leave behind.
	for s in [-1.0, 1.0]:
		for z in [12.6, 23.4]:
			b.stripe(Vector3(24 + s * 9.5, 0.0, z), Vector2(9.0, 0.10))
		b.stripe(Vector3(24 + s * 4.9, 0.0, 18.0 - s * 5.6), Vector2(0.10, 5.0))
		for z in [16.28, 19.72]:
			b.stripe(Vector3(24, 4.0, z), Vector2(15.0, 0.12))
		for i in 7:
			b.stripe(Vector3(24 + s * 8.0 - s * 0.35, 4.0, 16.6 + i * 0.47), Vector2(0.55, 0.16), 35.0)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 11.0, 5.6, 8.2), 0.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 7.0, 5.6, 8.2), 0.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 11.0, 5.6, 27.8), 180.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 7.0, 5.6, 27.8), 180.0), "", false)
		for q in [[3.4, 0.9], [9.2, 3.1], [6.4, 6.2]]:
			b.cable(Vector3(24 + s * q[0], 7.9, 8.4), Vector3(24 + s * (q[0] + 0.6), 7.9, 27.6), q[1] * 0.16, 0.028)
	for i in 260:
		var p := Vector3(b.rng.randf_range(1.0, 47.0), 0.0, b.rng.randf_range(1.0, 35.0))
		chips.append(Transform3D(Basis.from_euler(Vector3(b.rng.randf() * TAU, b.rng.randf() * TAU, 0)).scaled(Vector3.ONE * b.rng.randf_range(0.03, 0.10)), p))
	b.scatter("rock_2", chips, 22.0, false, false)
	# Cold light on one side and warm on the other, so nobody loses their bearings.
	var cold := Color(0.78, 0.91, 1.0)
	var warm := Color(1.0, 0.82, 0.60)
	for s in [-1.0, 1.0]:
		var col := cold if s < 0 else warm
		for z in [6.0, 30.0]:
			b.tube(Vector3(24 + s * 18.0, 3.45, z), 0.0, {"color": col, "energy": 3.8})
			b.tube(Vector3(24 + s * 7.0, 3.45, 4.0 if z < 18 else 32.0), 90.0, {"color": col.lerp(Color.WHITE, 0.35), "energy": 3.0})
		b.tube(Vector3(24 + s * 20.0, 3.45, 18.0), 0.0, {"color": col, "energy": 3.4})
		for z in [11.0, 25.0]:
			b.tube(Vector3(24 + s * 8.0, 7.6, z), 90.0, {"color": col.lerp(Color.WHITE, 0.2), "energy": 4.4, "reach": 15.0})
		b.tube(Vector3(24 + s * 4.0, 3.55, 18.0), 90.0, {"color": Color(1.0, 0.85, 0.6), "energy": 1.8, "reach": 8.0})
	b.tube(Vector3(24, 7.6, 18.0), 90.0, {"energy": 3.0, "reach": 14.0})
	for p in [[4, 3], [8, 9.5], [4, 18], [16, 2.4], [12.6, 18.0 - 6.5], [22, 5.6]]:
		for m in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
			var at := Vector3(24 + (p[0] - 24) * m[0], 0.05, 18 + (p[1] - 18) * m[1] + (0.0 if p[1] != 18 else m[1] * 1.6))
			r.spawns.append(Transform3D(Basis(Vector3.UP, atan2(at.x - 24, at.z - 18)), at))
	r.spawn = r.spawns[0]
	b.sign("gallery", Vector3(24, 6.2, 8.2), 0.0, 3.0)
	b.sign("voltage", Vector3(24, 6.2, 27.8), 180.0, 3.0)
	r.probes = [AABB(Vector3(12, 0, 8), Vector3(24, 8, 20)), AABB(Vector3(0, 0, 0), Vector3(12, 4, 36)), AABB(Vector3(36, 0, 0), Vector3(12, 4, 36)), AABB(Vector3(12, 0, 0), Vector3(24, 4, 8)), AABB(Vector3(12, 0, 28), Vector3(24, 4, 8))]
	# High windows under the roof of the main hall. Weather and time of day are seen and heard through them.
	r.indoor = true
	r.sky_turn = 0.6
	for i in 5:
		for s in [-1.0, 1.0]:
			r.windows.append([LevelBuilder.at(Vector3(14.0 + i * 5.0, 6.35, 18.0 - s * 9.8), 0.0 if s > 0 else 180.0), Vector2(2.6, 1.7)])
	b.finish(get_tree(), AABB(Vector3(-1, -0.6, -1), Vector3(50, 9, 38)))


# ------------------------------------------------------------------------------ arena: Switchyard

## Cladding, doors, roof line and fittings for one control building, and the furniture along its inner walls.
## Written for the west one; the east one is the same turned half way round the middle of the map.
func _building_outside(b: LevelBuilder, s: float, shift := Vector3.ZERO) -> void:
	var world := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), shift)
	var ways := {"2,0,E": "window", "2,2,E": "open", "2,3,E": "window", "2,4,E": "window", "0,0,N": "door", "1,0,N": "window", "0,4,S": "door", "1,4,S": "window", "0,2,W": "window"}
	var wall := func(x: int, z: int, side: String) -> Transform3D:
		return world * LevelBuilder.at(Vector3(-28, 0.12, -10) + Vector3((x + 0.5) * 4.0, 0, (z + 0.5) * 4.0) + LevelBuilder.DIRS[side] * 2.0, LevelBuilder.FACING[side])
	for z in 5:
		for x in 3:
			for side in LevelBuilder.DIRS:
				var v: Vector3 = LevelBuilder.DIRS[side]
				if x + int(v.x) in range(3) and z + int(v.z) in range(5):
					continue
				var xf: Transform3D = wall.call(x, z, side)
				var kind: String = ways.get("%d,%d,%s" % [x, z, side], "")
				b.piece("facade" if kind == "" else "facade_" + kind, xf, "", true)
				b.piece("roof_edge", xf, "", true)
				if kind == "door":
					b.on_wall("wall_light", xf, 1.6, 2.75, true)
	for c in [Vector3(-28.17, 0.12, -10.17), Vector3(-15.83, 0.12, -10.17), Vector3(-28.17, 0.12, 10.17), Vector3(-15.83, 0.12, 10.17)]:
		b.piece("facade_corner", world * LevelBuilder.at(c), "", true)
	var east: Transform3D = wall.call(2, 1, "E")
	b.on_wall("utility_box", east, -1.1, -0.12, true, 0.0, "box")
	b.on_wall("utility_box_small", east, -0.2, -0.12, true, 0.0, "box")
	b.on_wall("wall_light", east, 1.0, 3.1, true)
	b.on_wall("downpipe", east, 1.7, 0.0, true)
	b.on_wall("camera", wall.call(2, 3, "E"), -1.85, 3.5, true)
	var north: Transform3D = wall.call(2, 0, "N")
	b.on_wall("shutter_door", north, 0.4, -0.05, true, -0.04)
	b.on_wall("downpipe", north, -1.6, 0.0, true)
	b.on_wall("wall_light", north, 0.4, 3.15, true)
	var south: Transform3D = wall.call(2, 4, "S")
	b.on_wall("shutter_window", south, 0.1, 0.95, true, -0.06)
	b.on_wall("downpipe", south, 1.6, 0.0, true)
	b.on_wall("aircon", wall.call(0, 1, "W"), 0.9, 2.5, true)
	b.on_wall("aircon", wall.call(0, 1, "W"), -0.4, 2.5, true)
	b.on_wall("aircon", wall.call(0, 3, "W"), 0.6, 1.5, true)
	b.on_wall("downpipe", wall.call(0, 0, "W"), 1.7, 0.0, true)
	b.on_wall("downpipe", wall.call(0, 4, "W"), -1.7, 0.0, true)
	for q in [["roof_vent", -25.5, -7.0, 0.0], ["roof_vent", -19.0, 1.5, 20.0], ["roof_vent", -25.0, 6.5, 0.0], ["roof_mast", -18.6, -7.2, 30.0]]:
		b.piece(q[0], world * LevelBuilder.at(Vector3(q[1], 4.37, q[2]), q[3]), "", true)
	for q in [[-21.6, -5.6, 90.0], [-20.4, -5.6, 90.0], [-22.0, 6.2, 0.0]]:
		b.piece("aircon", world * LevelBuilder.at(Vector3(q[0], 4.82, q[1]), q[2]), "", true)
	for z in [-2.2, 1.4]:
		b.piece("duct", world * LevelBuilder.at(Vector3(-22.4, 4.8, z)), "", true)
	# Inside.
	for q in [["rack", 0, 0, "W", 0.9, 0.36], ["rack", 0, 0, "W", -0.1, 0.36], ["tool_chest", 0, 4, "W", -0.6, 0.3], ["rack", 0, 3, "W", 0.4, 0.36], ["locker", 0, 1, "W", -0.4, 0.3], ["desk", 2, 0, "N", 0.2, 0.5], ["cement_bag", 0, 4, "W", 0.6, 0.45], ["extinguisher", 2, 1, "E", -1.4, 0.3]]:
		b.on_wall(q[0], wall.call(q[1], q[2], q[3]), q[4], 0.0, false, q[5], "box")
	for z in [-7.0, -3.4, 0.2]:
		b.piece("duct", world * LevelBuilder.at(Vector3(-22.6, 3.46, z)), "")

func _arena_yard() -> void:
	var b := LevelBuilder.new("arena_yard")
	var r := b.root
	r.sky = {"zenith": Color(0.085, 0.14, 0.26), "horizon": Color(0.42, 0.42, 0.47), "glow_color": Color(1.0, 0.52, 0.28), "glow_strength": 0.7, "cloud_lit": Color(0.50, 0.46, 0.49), "cloud_dark": Color(0.15, 0.175, 0.235), "cloud_cover": 0.52, "stars": 0.15, "energy": 1.9}
	_dusk(r)
	r.sun_angles = Vector3(-14, 118, 0)
	r.fog_density = 0.0085
	r.ambient_color = Color(0.43, 0.49, 0.62)
	r.sun_energy = 2.1
	r.ambient_energy = 1.05
	r.fog_color = Color(0.30, 0.34, 0.43)
	r.beds = ["amb_wind"]
	r.track = "tension"
	r.snowfall = 0.6
	var h := func(x: float, z: float) -> float:
		var d := maxf(absf(x) - 33.0, absf(z) - 27.0)
		var out := clampf((Vector2(x, z).length() - 60.0) / 120.0, 0.0, 1.0)
		# Level ground under the buildings, a little below their floors.
		var indoors := maxf(pad(x, z, Rect2(-28, -10, 12, 20), 2.5), pad(x, z, Rect2(16, -10, 12, 20), 2.5))
		return lerpf(_noise.get_noise_2d(x, z) * 0.35, -0.06, indoors) + valley_end(d, 0.42) + _far(x, z) * out * out
	var path := func(x: float, z: float) -> float:
		var lane := minf(absf(x), minf(absf(z - 14.0), absf(z + 14.0)))
		return clampf(1.0 - lane / 5.0, 0.0, 1.0) * pad(x, z, Rect2(-30, -24, 60, 48), 8.0)
	b.terrain(Rect2(-64, -64, 128, 128), 2.0, h, path, true)
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, path, false, Rect2(-60, -60, 120, 120), 0.6)
	var y := func(x: float, z: float) -> Vector3: return Vector3(x, h.call(x, z), z)
	# Fence on the edge, with a taller unseen wall behind it.
	for i in 17:
		for s in [-1.0, 1.0]:
			b.piece("fence", LevelBuilder.at(y.call(-32.0 + i * 4.0, s * 28.0) - Vector3.UP * 0.1), "", true)
	for i in 14:
		for s in [-1.0, 1.0]:
			b.piece("fence", LevelBuilder.at(y.call(s * 34.0, -26.0 + i * 4.0) - Vector3.UP * 0.1, 90.0), "", true)
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(0, 8, s * 28.2)), Vector3(72, 24, 0.5), "metal")
		b.solid(LevelBuilder.at(Vector3(s * 34.2, 8, 0)), Vector3(0.5, 24, 60), "metal")
	for s in [1.0, -1.0]:
		var yaw := 0.0 if s > 0 else 180.0
		var put := func(model: String, x: float, z: float, turn := 0.0, lift := 0.0) -> void:
			b.piece(model, LevelBuilder.at(y.call(x * s, z * s) + Vector3.UP * (lift - 0.08), turn + yaw), "box", true, "metal")
		# A control building at each end: two rooms, with ways in on every side.
		var o := Vector3(-28, 0.12, -10) if s > 0 else Vector3(16, 0.12, -10)
		var links := {"0,2,S": "door", "1,2,S": "window", "2,1,E": "open", "1,0,N": "door", "0,0,N": "window", "2,0,E": "window", "1,1,W": "door", "1,2,W": "open", "0,4,S": "door", "1,4,S": "window"} if s > 0 else {}
		var plan := ["AAA", "ABB", "ABB", "ABB", "AAA"]
		links = {"2,0,E": "window", "2,2,E": "open", "2,3,E": "window", "2,4,E": "window", "0,0,N": "door", "1,0,N": "window", "0,4,S": "door", "1,4,S": "window", "1,1,W": "door", "1,3,W": "open", "0,2,W": "window"}
		if s < 0:
			var flip := {}
			for k in links:
				var a: PackedStringArray = k.split(",")
				flip["%d,%d,%s" % [2 - int(a[0]), 4 - int(a[1]), {"N": "S", "S": "N", "E": "W", "W": "E"}[a[2]]]] = links[k]
			links = flip
			plan = ["AAA", "BBA", "BBA", "BBA", "AAA"]
		b.grid(o, plan, {"A": {"roof_snow": true, "walls": ["wall", "wall_plain"]}, "B": {"roof_snow": true, "walls": ["wall_plain", "wall_panel"]}}, links)
		for t in [[-26.0, -8.0], [-18.0, 0.0], [-26.0, 8.0]]:
			b.tube(Vector3(t[0] * s, 3.55, t[1] * s), 90.0, {"color": Color(1.0, 0.8, 0.52) if s > 0 else Color(0.66, 0.86, 1.0), "energy": 3.6})
		_building_outside(b, s)
		# Yard cover: transformers down the middle, crates in the lanes.
		put.call("transformer", -6.0, -5.0, 90.0)
		put.call("transformer", -6.0, 5.5, 90.0)
		put.call("transformer", -3.0, 21.0, 0.0)
		put.call("snowcat", 7.5, -16.5, 62.0)
		for c in [[-10.5, -14.0, 8.0], [-9.1, -14.3, -14.0], [-2.0, -11.5, 20.0], [3.4, -21.5, 0.0], [-13.0, 21.0, 30.0], [-22.0, 18.5, 5.0], [-20.6, 18.9, -9.0], [-24.0, -19.0, 12.0], [12.0, -23.0, 40.0], [0.6, 1.6, 45.0], [14.0, -12.5, 5.0]]:
			put.call("crate", c[0], c[1], c[2])
		put.call("crate", -9.8, -14.1, 3.0, 1.2)
		put.call("crate", -21.3, 18.7, 0.0, 1.2)
		for c in [[-11.8, -13.2], [4.6, -20.6], [-25.2, -18.2], [-12.0, 13.4]]:
			put.call("barrel", c[0], c[1])
		for c in [["covered_car", -17.4, 16.2, 78.0], ["barrier", -9.6, -19.4, 8.0], ["barrier", -7.9, -19.3, -5.0], ["barrier_tall", 1.7, -8.2, 90.0], ["barrier_tall", 1.75, -9.9, 86.0],
				["barrier", -2.3, 11.2, 74.0], ["barrier", 5.6, 22.8, 15.0], ["compressor", -14.6, 7.6, 4.0], ["generator", -14.9, -7.6, 100.0], ["wood_case", -8.3, -12.7, 24.0], ["wood_case", -20.2, 17.4, 80.0],
				["ammo_case", -11.9, 21.9, -20.0], ["tyre", -14.7, 17.8, 30.0], ["gas_tank", -15.0, 9.2, 0.0], ["gas_tank", -15.1, 9.75, 50.0], ["cart", -29.6, 8.2, 88.0], ["hand_truck", -13.9, 20.2, 200.0]]:
			put.call(c[0], c[1], c[2], c[3])
		for c in [["ammo_case", -2.0, -11.5, 32.0], ["ammo_case", -24.0, -19.0, 4.0], ["wood_case", 14.0, -12.5, 14.0]]:
			put.call(c[0], c[1], c[2], c[3], 1.17)
		put.call("insulator", -12.0, -3.0, 90.0)
		put.call("insulator", -12.0, 3.0, 90.0)
		b.flood(y.call(-30.0 * s, -23.0 * s), 45.0 if s > 0 else -135.0, {"energy": 22.0, "reach": 36.0})
		b.flood(y.call(-13.0 * s, 25.5 * s), 170.0 if s > 0 else -10.0, {"energy": 20.0, "reach": 34.0, "color": Color(0.78, 0.88, 1.0)})
		for p in [[-30, -20], [-26, -14], [-30, 14], [-26, 22], [-14, 24], [-26, 0], [-12, -22], [-20, -22], [-4, 24.6], [-30.5, 4]]:
			var at: Vector3 = y.call(p[0] * s, p[1] * s) + Vector3.UP * 0.25
			r.spawns.append(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z)), at))
	r.spawn = r.spawns[0]
	b.piece("pylon", LevelBuilder.at(y.call(0.0, -46.0) - Vector3.UP * 0.6, 4.0), "", true)
	b.piece("pylon", LevelBuilder.at(y.call(2.0, 47.0) - Vector3.UP * 0.6, -4.0), "", true)
	for row in [[15.2, 5.4], [18.6, 4.4], [22.0, 3.5]]:
		for s in [-1, 1]:
			var n := LevelBuilder.at(y.call(0.0, -46.0) - Vector3.UP * 0.6, 4.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			var m := LevelBuilder.at(y.call(2.0, 47.0) - Vector3.UP * 0.6, -4.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			b.cable(n, m, 2.5)
	# Stones and broken ice along the buildings and lanes, too small to trip over.
	var stones := []
	for i in 900:
		var q := Vector2(b.rng.randf_range(-33.0, 33.0), b.rng.randf_range(-27.0, 27.0))
		if maxf(pad(q.x, q.y, Rect2(-28, -10, 12, 20), 0.4), pad(q.x, q.y, Rect2(16, -10, 12, 20), 0.4)) > 0.0 or path.call(q.x, q.y) < b.rng.randf() * 0.55:
			continue
		stones.append(Transform3D(Basis.from_euler(Vector3(b.rng.randf() * TAU, b.rng.randf() * TAU, 0)).scaled(Vector3.ONE * b.rng.randf_range(0.06, 0.24)), y.call(q.x, q.y)))
	b.scatter("rock_2", stones, 34.0, true, false)
	var clear := func(x: float, z: float) -> bool: return absf(x) > 38.0 or absf(z) > 32.0
	_trees(b, Rect2(-62, -62, 124, 124), 640, h, clear, false)
	_rocks(b, Rect2(-54, -50, 108, 100), 180, h, func(x: float, z: float) -> bool: return absf(x) > 35.5 or absf(z) > 29.5)
	r.probes = [AABB(Vector3(-28, 0, -10), Vector3(12, 4, 20)), AABB(Vector3(16, 0, -10), Vector3(12, 4, 20))]
	r.cold = 1.0
	r.grounds = Rect2(-36, -30, 72, 60)
	r.sky_turn = 0.45
	r.ambient_scale = 1.05
	# The sun comes in where the plans above have openings.
	for s in [1.0, -1.0]:
		var world := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3.ZERO)
		for w in [[2, 0, "E"], [2, 3, "E"], [2, 4, "E"], [1, 0, "N"], [1, 4, "S"], [0, 2, "W"]]:
			var way: Vector3 = LevelBuilder.DIRS[w[2]]
			var xf := world * LevelBuilder.at(Vector3(-28, 0.12, -10) + Vector3((w[0] + 0.5) * 4.0, 2.1, (w[1] + 0.5) * 4.0) + way * 1.95, LevelBuilder.FACING[w[2]])
			r.windows.append([xf, Vector2(3.2, 1.8)])
	b.finish(get_tree(), AABB(Vector3(-34, -3, -28), Vector3(68, 9, 56)))


# ------------------------------------------------------------------------------- arena: Stillwater

const LAKE_Y := -0.15


## Metres to the shore: negative in the water. A lake to the north, with one bay reaching into the map.
func _shore(x: float, z: float) -> float:
	var lake := z + 19.0 + sin(x * 0.11) * 2.2
	var q := Vector2(x, z - clampf(z, -40.0, -5.0))
	var bay := q.length() - 10.5 + sin(z * 0.45 + x * 0.3) * 0.8
	var k := clampf(0.5 + 0.5 * (bay - lake) / 6.0, 0.0, 1.0)
	return lerpf(bay, lake, k) - 6.0 * k * (1.0 - k) + _noise.get_noise_2d(x * 2.2, z * 2.2) * 1.1


func _lake_ground(x: float, z: float) -> float:
	var sd := _shore(x, z)
	var beyond := smoothstep(-22.0, -60.0, z)
	if sd < 0.0:
		# Wading depth where people can go; past the buoys the bed falls away.
		var wade := 1.28 * (1.0 - exp(sd * 0.20))
		return LAKE_Y - wade - 5.0 * smoothstep(-31.0, -48.0, z) * smoothstep(0.0, -14.0, sd) + _lake_hills(x, z, beyond)
	var land := LAKE_Y + 0.62 * (1.0 - exp(-sd * 0.24)) + _noise.get_noise_2d(x, z) * 0.55 * smoothstep(2.0, 12.0, sd)
	var floor_y := maxf(pad(x, z, Rect2(-28, -4, 12, 20), 3.0), pad(x, z, Rect2(16, -4, 12, 20), 3.0))
	return lerpf(land, 0.42, floor_y) + _lake_hills(x, z, beyond)


func _lake_hills(x: float, z: float, beyond: float) -> float:
	var side := absf(x) - lerpf(34.0, 95.0, beyond) - _noise.get_noise_2d(x * 0.6, z * 0.6 + 90.0) * 7.0 * smoothstep(34.0, 44.0, absf(x))
	var d := maxf(maxf(side, z - 28.5), -(z + 190.0))
	var out := clampf((d - 20.0) / 130.0, 0.0, 1.0)
	return valley_end(d, 0.20) + _far(x * 0.55, z * 0.55) * out * out * (0.9 + 1.7 * (_noise.get_noise_2d(x * 0.13 + 300.0, z * 0.13) + 0.35))


func _arena_lake() -> void:
	var b := LevelBuilder.new("arena_lake")
	b.snowy = false
	b.ground = "terrain_grass"
	var r := b.root
	_dusk(r)
	r.sun_angles = Vector3(-30, 118, 0)
	r.sun_energy = 2.1
	r.beds = []
	r.track = "tension"
	r.snowfall = 0.0
	r.dust = 0.0
	r.wetness = 0.0
	r.leaves = 1.0
	r.grounds = Rect2(-44, -40, 88, 76)
	r.water_y = LAKE_Y
	r.sky_turn = 0.35
	r.ambient_scale = 0.92
	r.grass_material = Kit.material("tuft")
	r.ground_material = Kit.material("terrain_grass")
	var h := func(x: float, z: float) -> float: return _lake_ground(x, z)
	var path := func(x: float, z: float) -> float:
		# A worn track round the bay, and one to each door.
		var ring := absf(_shore(x, z) - 6.0)
		var lane := minf(ring, absf(z - 19.5 - sin(x * 0.2) * 1.5))
		return clampf(1.0 - lane / 2.6, 0.0, 1.0) * pad(x, z, Rect2(-31, -16, 62, 40), 5.0) * smoothstep(1.5, 4.0, _shore(x, z))
	b.terrain(Rect2(-64, -64, 128, 128), 2.0, h, path, true)
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, path, false, Rect2(-60, -60, 120, 120), 0.6)
	var y := func(x: float, z: float) -> Vector3: return Vector3(x, h.call(x, z), z)
	var sheets: Array[Mesh] = [b._save_res(b.water_mesh(Rect2(-60, -60, 120, 80), 1.0, LAKE_Y, h), "lake_near"), b._save_res(b.water_mesh(Rect2(-180, -330, 360, 330), 10.0, LAKE_Y, h, Rect2(-60, -60, 120, 80)), "lake_far")]
	b.place(LakeWater.new(), LevelBuilder.at(Vector3(0, LAKE_Y, 0)), {"meshes": sheets, "area": Rect2(-60, -60, 120, 90)}, "Lake")
	# The edge: fences on land, a line of floats on the water, and an unseen wall behind both.
	for i in 17:
		b.piece("fence", LevelBuilder.at(y.call(-32.0 + i * 4.0, 28.0) - Vector3.UP * 0.1))
	for i in 14:
		for s in [-1.0, 1.0]:
			if _shore(s * 34.0, -26.0 + i * 4.0) > 0.5:
				b.piece("fence", LevelBuilder.at(y.call(s * 34.0, -26.0 + i * 4.0) - Vector3.UP * 0.1, 90.0), "")
	for i in 16:
		b.piece("barrel", LevelBuilder.at(Vector3(-31.0 + i * 4.15, LAKE_Y - 0.62, -28.0 + sin(i * 1.7) * 0.25), i * 37.0), "")
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(0, 8, s * 28.2)), Vector3(72, 24, 0.5), "metal")
		b.solid(LevelBuilder.at(Vector3(s * 34.2, 8, 0)), Vector3(0.5, 24, 60), "metal")
	# A bridge over the bay, and a landing stage on each bank.
	for i in 7:
		b.piece("bridge", LevelBuilder.at(Vector3(-12.0 + i * 4.0, 0.62, -6.0)), "", false, "metal")
	b.solid(LevelBuilder.at(Vector3(0, 0.52, -6.0)), Vector3(28.0, 0.2, 2.4), "metal")
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(0, 1.12, -6.0 + s * 1.15)), Vector3(28.0, 1.0, 0.10), "metal")
		# Ramps on to it from the banks.
		var c := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = PackedVector3Array([Vector3(s * 14, 0.62, -7.2), Vector3(s * 14, 0.62, -4.8), Vector3(s * 17.4, 0.0, -7.2), Vector3(s * 17.4, 0.0, -4.8), Vector3(s * 14, -0.6, -7.2), Vector3(s * 14, -0.6, -4.8), Vector3(s * 17.4, -0.6, -7.2), Vector3(s * 17.4, -0.6, -4.8)])
		c.shape = cv
		b.body("metal").add_child(c)
		b.piece("dock", Transform3D(Basis(Vector3.BACK, atan2(-0.62 * s, 3.4)), Vector3(s * 15.75, 0.30, -6.0)), "", false, "metal")
		for i in 3:
			var end := LevelBuilder.at(Vector3(s * 23.0, 0.34, -15.0 - i * 4.0), 90.0)
			b.piece("dock", end, "", false, "metal")
			b.solid(end * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), Vector3(4.0, 0.2, 2.4), "metal")
	for s in [1.0, -1.0]:
		var yaw := 0.0 if s > 0 else 180.0
		var shift := Vector3(0, 0.36, 6.0)
		var put := func(model: String, x: float, z: float, turn := 0.0, lift := 0.0) -> void:
			b.piece(model, LevelBuilder.at(y.call(x * s, z) + Vector3.UP * (lift - 0.06), turn * s + yaw), "box", false, "metal")
		var links := {"2,0,E": "window", "2,2,E": "open", "2,3,E": "window", "2,4,E": "window", "0,0,N": "door", "1,0,N": "window", "0,4,S": "door", "1,4,S": "window", "1,1,W": "door", "1,3,W": "open", "0,2,W": "window"}
		var plan := ["AAA", "ABB", "ABB", "ABB", "AAA"]
		if s < 0:
			var flip := {}
			for k in links:
				var a: PackedStringArray = k.split(",")
				flip["%d,%d,%s" % [2 - int(a[0]), 4 - int(a[1]), {"N": "S", "S": "N", "E": "W", "W": "E"}[a[2]]]] = links[k]
			links = flip
			plan = ["AAA", "BBA", "BBA", "BBA", "AAA"]
		b.grid((Vector3(-28, 0.12, -10) if s > 0 else Vector3(16, 0.12, -10)) + shift, plan, {"A": {"walls": ["wall", "wall_plain"]}, "B": {"walls": ["wall_plain", "wall_panel"]}}, links)
		for t in [[-26.0, -8.0], [-18.0, 0.0], [-26.0, 8.0]]:
			b.tube(Vector3(t[0] * s, 3.55, t[1] * s) + shift, 90.0, {"color": Color(1.0, 0.8, 0.52) if s > 0 else Color(0.66, 0.86, 1.0), "energy": 3.6})
		_building_outside(b, s, shift)
		var world := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), shift)
		for w in [[2, 0, "E"], [2, 3, "E"], [2, 4, "E"], [1, 0, "N"], [1, 4, "S"], [0, 2, "W"]]:
			var way: Vector3 = LevelBuilder.DIRS[w[2]]
			r.windows.append([world * LevelBuilder.at(Vector3(-28, 0.12, -10) + Vector3((w[0] + 0.5) * 4.0, 2.1, (w[1] + 0.5) * 4.0) + way * 1.95, LevelBuilder.FACING[w[2]]), Vector2(3.2, 1.8)])
		for c in [["crate", -12.4, 12.6, 14.0], ["crate", -11.2, 13.4, -20.0], ["crate", -6.0, 20.0, 34.0], ["crate", -14.0, 23.5, 5.0], ["crate", -29.8, -7.5, 12.0], ["crate", -22.0, -10.4, -8.0], ["crate", -3.2, 11.2, 48.0],
				["barrier", -8.4, 16.6, 62.0], ["barrier", -7.7, 15.3, 60.0], ["barrier_tall", -2.0, 24.4, 88.0], ["barrier_tall", -13.4, 0.2, 80.0], ["covered_car", -17.8, 21.8, 72.0], ["transformer", -7.6, 25.0, 0.0],
				["wood_case", -20.6, -10.9, 24.0], ["wood_case", -10.0, 12.6, 80.0], ["ammo_case", -13.2, 24.6, -20.0], ["barrel", -29.4, -9.0, 0.0], ["barrel", -28.7, -9.5, 40.0], ["barrel", -5.0, 21.0, 0.0], ["tyre", -19.0, 19.7, 30.0],
				["generator", -14.4, 5.0, 100.0], ["compressor", -14.6, 10.8, 4.0], ["hand_truck", -13.2, 14.6, 200.0], ["cart", -30.4, 4.0, 88.0]]:
			put.call(c[0], c[1], c[2], c[3])
		put.call("crate", -11.9, 12.9, 3.0, 1.2)
		put.call("wood_case", -14.0, 23.5, 14.0, 1.17)
		for c in [["wood_case", -23.4, -21.0, 20.0], ["barrel", -22.3, -25.6, 0.0]]:
			b.piece(c[0], LevelBuilder.at(Vector3(c[1] * s, 0.34, c[2]), c[3]), "box", false, "metal")
		b.place(FlagPole.new(), LevelBuilder.at(y.call(-14.6 * s, -1.4)), {"color": Color(0.55, 0.09, 0.07) if s > 0 else Color(0.06, 0.20, 0.46)}, "Flag")
		b.solid(LevelBuilder.at(y.call(-14.6 * s, -1.4) + Vector3.UP * 2.0), Vector3(0.14, 4.0, 0.14), "metal")
		b.flood(y.call(-30.5 * s, 21.0), 125.0 if s > 0 else -125.0, {"energy": 22.0, "reach": 36.0})
		b.flood(y.call(-29.5 * s, -11.0), 60.0 if s > 0 else -60.0, {"energy": 20.0, "reach": 34.0, "color": Color(0.78, 0.88, 1.0)})
		for p in [[-31, 24], [-26, 23.5], [-31, 12], [-31, -2], [-26, -9.5], [-20, 24.8], [-14.5, 18.5], [-10, 25.6], [-22, 0.5], [-22, 12.0]]:
			var at: Vector3 = y.call(p[0] * s, p[1]) + Vector3.UP * 0.3
			r.spawns.append(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z - 4.0)), at))
	r.spawn = r.spawns[0]
	_lake_plants(b, h, path)
	r.probes = [AABB(Vector3(-28, 0.3, -4), Vector3(12, 4, 20)), AABB(Vector3(16, 0.3, -4), Vector3(12, 4, 20))]
	b.finish(get_tree(), AABB(Vector3(-34, -3, -28), Vector3(68, 9, 56)))


func _lake_plants(b: LevelBuilder, h: Callable, path: Callable) -> void:
	var houses := func(x: float, z: float, soft: float) -> float: return maxf(pad(x, z, Rect2(-28.5, -4.5, 13, 21), soft), pad(x, z, Rect2(15.5, -4.5, 13, 21), soft))
	var put := func(x: float, z: float, s: float, tilt := 0.05, sink := 0.12) -> Transform3D:
		return Transform3D(Basis.from_euler(Vector3(b.rng.randf_range(-tilt, tilt), b.rng.randf() * TAU, b.rng.randf_range(-tilt, tilt))).scaled(Vector3.ONE * s), Vector3(x, float(h.call(x, z)) - sink * s, z))
	var big := []
	var small := []
	var far := []
	var cards := [[], []]
	# A few trees inside the map give shade, cover and something for the light to fall through.
	for p in [[-10.0, 18.0, 1.0], [11.5, 21.5, 1.1], [-30.5, 17.5, 0.95], [30.8, 7.0, 1.0], [-15.5, -10.5, 0.85], [15.0, -11.5, 0.9], [0.5, 15.5, 1.05], [-31.5, -12.0, 1.0], [31.5, -10.5, 0.95], [22.5, 23.5, 0.9]]:
		big.append(put.call(p[0], p[1], p[2]))
		b.solid(LevelBuilder.at(Vector3(p[0], h.call(p[0], p[1]) + 1.6, p[1])), Vector3(0.42, 3.6, 0.42) * Vector3(p[2], 1, p[2]), "metal")
	for i in 1500:
		var x := b.rng.randf_range(-62.0, 62.0)
		var z := b.rng.randf_range(-58.0, 62.0)
		if (absf(x) < 36.5 and z < 31.0) or _shore(x, z) < 3.0 or _noise.get_noise_2d(x * 1.7 + 50, z * 1.7) < -0.05 or b.rng.randf() > 0.34:
			continue
		var near := absf(x) < 44.0 and z < 38.0
		if near:
			(big if b.rng.randf() < 0.55 else small).append(put.call(x, z, b.rng.randf_range(0.8, 1.35)))
		else:
			far.append(put.call(x, z, b.rng.randf_range(0.85, 1.5)))
	for i in 5200:
		var a := b.rng.randf() * TAU
		var d := b.rng.randf_range(62.0, 250.0)
		var x := cos(a) * d
		var z := sin(a) * d
		var up := float(h.call(x, z))
		if up < 1.2 or up > 62.0 or _noise.get_noise_2d(x * 0.8 + 50, z * 0.8) < 0.02 or b.rng.randf() < up / 80.0:
			continue
		# Beyond about ninety metres a picture of a tree looks the same as the tree, for 4 triangles in place of 1,000.
		(far if d < 80.0 else cards[i % 2]).append(put.call(x, z, b.rng.randf_range(0.9, 1.7)))
	# Each cell of trees turns into pictures of the same trees further away. How far depends on the preset.
	for t in [["tree_0", big, 72.0, 0], ["tree_1", small, 66.0, 1], ["tree_far", far, 90.0, 0]]:
		b.scatter(t[0], t[1], t[2], false, t[0] != "tree_far")
		b.scatter("tree_card_%d" % t[3], t[1], 600.0, false, false, "", t[2])
	for k in 2:
		b.scatter("tree_card_%d" % k, cards[k], 600.0, false, false)
	var stones := [[], [], []]
	for i in 420:
		var x := b.rng.randf_range(-44.0, 44.0)
		var z := b.rng.randf_range(-36.0, 40.0)
		var inside := absf(x) < 33.0 and z < 27.0 and z > -27.0
		var by := absf(_shore(x, z))
		if houses.call(x, z, 1.0) > 0.0 or path.call(x, z) > 0.2 or (by > 3.0 and b.rng.randf() < 0.75):
			continue
		var s := b.rng.randf_range(0.25, 0.6) if inside else b.rng.randf_range(0.6, 1.9)
		stones[i % 3].append(put.call(x, z, s, 0.5, 0.2))
	for p in [[-5.2, 8.8, 1.05], [6.4, 7.8, 1.0], [-13.0, -3.6, 0.9], [12.6, -13.0, 1.0], [3.0, 20.8, 1.05], [-26.0, -13.0, 1.0], [27.0, -13.2, 1.0]]:
		var xf: Transform3D = put.call(p[0], p[1], p[2], 0.2, 0.28)
		stones[0].append(xf)
		var a := Kit.aabb("moss_rock_0")
		b.solid(xf * Transform3D(Basis.IDENTITY, a.get_center()), a.size * 0.76)
	for k in 3:
		b.scatter("moss_rock_%d" % k, stones[k], 80.0)
	var ferns := []
	for i in 900:
		var x := b.rng.randf_range(-42.0, 42.0)
		var z := b.rng.randf_range(-30.0, 40.0)
		if _shore(x, z) < 1.6 or houses.call(x, z, 0.6) > 0.0 or path.call(x, z) > 0.1 or _noise.get_noise_2d(x * 3.0, z * 3.0 + 40.0) < 0.10:
			continue
		ferns.append(put.call(x, z, b.rng.randf_range(0.5, 1.0) * (0.7 if absf(x) < 33.0 and z < 27.0 else 1.2), 0.12, 0.04))
	b.scatter("fern", ferns, 34.0, false, false)
	var grass := []
	for i in 15000:
		var x := b.rng.randf_range(-42.0, 42.0)
		var z := b.rng.randf_range(-30.0, 38.0)
		if _shore(x, z) < 1.2 or houses.call(x, z, 0.4) > 0.0 or path.call(x, z) > b.rng.randf_range(0.08, 0.5):
			continue
		grass.append(put.call(x, z, b.rng.randf_range(0.7, 1.25), 0.10, 0.03))
	b.scatter("grass_patch", grass, 32.0, false, false, "grass")
