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
	for l in ["menu", "last_light", "long_gallery", "undertow", "shadowline", "arena_hall", "arena_yard", "arena_lake", "arena_town", "arena_port"]:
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


## A mountain range: broad massifs with ridges running down them. Ridges cut deeper the higher they are, so
## valleys stay smooth. Bending the ground plan first keeps the ridges from running in straight lines.
func _range(x: float, z: float) -> float:
	x += _noise.get_noise_2d(x * 0.22, z * 0.22) * 55.0
	z += _noise.get_noise_2d(x * 0.22 + 500.0, z * 0.22) * 55.0
	var mass := smoothstep(0.10, 0.95, _ridge.get_noise_2d(x * 0.26, z * 0.26) * 0.5 + 0.5)
	var spine := _ridge.get_noise_2d(x * 0.75 + 900.0, z * 0.75) * 0.5 + 0.5
	return 118.0 * mass + 46.0 * spine * (0.25 + mass) + _noise.get_noise_2d(x * 0.9, z * 0.9) * 9.0 * mass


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
	b.swap = {"wall": {"concrete": "brick_red"}, "floor_tile": {"floor": "floor_check"}, "column": {"concrete": "paint_teal"}, "crate": {"paint_teal": "paint_grey"}}
	b.mix = {"crate": ["crate", "cargo", "cargo_tarp"]}
	b.dado = "paint_teal"
	var t := TownBuilder.new(b)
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
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 11.0, 4.2, 8.2), 0.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 7.0, 4.2, 8.2), 0.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 11.0, 4.2, 27.8), 180.0), "", false)
		b.piece("pipe_run", LevelBuilder.at(Vector3(24 + s * 7.0, 4.2, 27.8), 180.0), "", false)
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
	r.supplies = [Vector3(24, 4.0, 18), Vector3(7.5, 0, 8.5), Vector3(40.5, 0, 27.5), Vector3(24, 0, 5), Vector3(24, 0, 31)]
	b.sign("gallery", Vector3(24, 4.5, 8.2), 0.0, 2.2)
	b.sign("voltage", Vector3(24, 4.5, 27.8), 180.0, 2.2)
	r.probes = [AABB(Vector3(12, 0, 8), Vector3(24, 8, 20)), AABB(Vector3(0, 0, 0), Vector3(12, 4, 36)), AABB(Vector3(36, 0, 0), Vector3(12, 4, 36)), AABB(Vector3(12, 0, 0), Vector3(24, 4, 8)), AABB(Vector3(12, 0, 28), Vector3(24, 4, 8))]
	# High windows under the roof of the main hall. Weather and time of day are seen and heard through them.
	r.indoor = true
	r.sky_turn = 0.6
	for i in 6:
		for s in [-1.0, 1.0]:
			var side := LevelBuilder.at(Vector3(14.0 + i * 4.0, 6.2, 18.0 - s * 9.8), 0.0 if s > 0 else 180.0)
			r.windows.append([side, Vector2(2.7, 2.4)])
			# A stone sill, and brick piers between the windows carrying steel trusses.
			b.block("concrete", side * Transform3D(Basis.IDENTITY, Vector3(0, -1.32, -0.02)), Vector3(3.0, 0.16, 0.34))
			b.block("concrete", side * Transform3D(Basis.IDENTITY, Vector3(0, 1.34, -0.06)), Vector3(3.0, 0.22, 0.2))
			b.block("brick_red", side * Transform3D(Basis.IDENTITY, Vector3(2.0, -2.2, -0.05)), Vector3(0.6, 8.0, 0.36))
	for i in 5:
		var x := 16.0 + i * 4.0
		b.block("paint_teal", LevelBuilder.at(Vector3(x, 7.62, 18)), Vector3(0.22, 0.26, 19.4))
		b.block("paint_teal", LevelBuilder.at(Vector3(x, 6.86, 18)), Vector3(0.16, 0.16, 19.4))
		for k in 12:
			var z := 9.1 + k * 1.62
			b.block("paint_teal", Transform3D(Basis(Vector3.RIGHT, 0.76 if k % 2 else -0.76), Vector3(x, 7.23, z)), Vector3(0.08, 1.12, 0.08))
	for s in [-1.0, 1.0]:
		for z in [14.9, 21.1]:
			t.banner(Vector3(24 + s * 11.6, 7.4, z), Vector3(0, 0, -s), 1.3, 3.1, 5 if s < 0 else 4)
	b.finish(get_tree(), AABB(Vector3(-1, -0.6, -1), Vector3(50, 9, 38)))


# ------------------------------------------------------------------------------ arena: Switchyard

## Cladding, doors, roof line and fittings for one control building, and the furniture along its inner walls.
## Written for the west one; the east one is the same turned half way round the middle of the map.
func _building_outside(b: LevelBuilder, s: float, shift := Vector3.ZERO, tiles := "roof_slate+", gable := "timber_dark") -> void:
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
	# A pitched roof with deep eaves, open rafters and a brick chimney.
	var t := TownBuilder.new(b)
	t.tiles = tiles
	var plan := Rect2(-28.45, -10.45, 12.9, 20.9) if s > 0 else Rect2(15.55, -10.45, 12.9, 20.9)
	plan.position += Vector2(shift.x, shift.z)
	t.roof(plan, 4.55 + shift.y, 0.52, "z", gable, 0.9)
	var stack: Vector3 = world * Vector3(-24.6, 5.4, -4.0)
	b.block("stone_rough", Transform3D(Basis.IDENTITY, stack + Vector3.UP * 1.5), Vector3(1.1, 3.4, 1.0), "", "y")
	b.block("stone_dressed+" if b.snowy else "stone_dressed", Transform3D(Basis.IDENTITY, stack + Vector3.UP * 3.25), Vector3(1.3, 0.16, 1.2))
	b.occlude(Vector3(plan.position.x + 0.5, 4.5 + shift.y, plan.get_center().y), Vector3(plan.end.x - 0.5, 4.5 + shift.y, plan.get_center().y), Vector3(plan.get_center().x, 7.4 + shift.y, plan.get_center().y), Vector3(plan.get_center().x, 7.4 + shift.y, plan.get_center().y))
	for q: Array in [] if tiles else [["roof_vent", -25.5, -7.0, 0.0], ["roof_vent", -19.0, 1.5, 20.0], ["roof_vent", -25.0, 6.5, 0.0], ["roof_mast", -18.6, -7.2, 30.0]]:
		b.piece(q[0], world * LevelBuilder.at(Vector3(q[1], 4.37, q[2]), q[3]), "", true)
	for q: Array in [] if tiles else [[-21.6, -5.6, 90.0], [-20.4, -5.6, 90.0], [-22.0, 6.2, 0.0]]:
		b.piece("aircon", world * LevelBuilder.at(Vector3(q[0], 4.82, q[1]), q[2]), "", true)
	for z: float in [] if tiles else [-2.2, 1.4]:
		b.piece("duct", world * LevelBuilder.at(Vector3(-22.4, 4.8, z)), "", true)
	# Inside.
	for q in [["rack", 0, 0, "W", 0.9, 0.36], ["rack", 0, 0, "W", -0.1, 0.36], ["tool_chest", 0, 4, "W", -0.6, 0.3], ["rack", 0, 3, "W", 0.4, 0.36], ["locker", 0, 1, "W", -0.4, 0.3], ["desk", 2, 0, "N", 0.2, 0.5], ["cement_bag", 0, 4, "W", 0.6, 0.45], ["extinguisher", 2, 1, "E", -1.4, 0.3]]:
		b.on_wall(q[0], wall.call(q[1], q[2], q[3]), q[4], 0.0, false, q[5], "box")
	for z in [-7.0, -3.4, 0.2]:
		b.piece("duct", world * LevelBuilder.at(Vector3(-22.6, 3.46, z)), "")
	_lived_in(b, world)
	_hung_up(b, world, b.snowy)


## Books on a bookshelf, some of them leaning. `shelf` is where the bookshelf stands.
func _books(b: LevelBuilder, shelf: Transform3D) -> void:
	for h: float in [0.36, 0.70, 1.04, 1.38]:
		var x := -0.52
		while x < 0.42:
			var w := b.rng.randf_range(0.028, 0.055)
			var tall := b.rng.randf_range(0.17, 0.24)
			if b.rng.randf() < 0.8:
				var lean := deg_to_rad(9.0) if b.rng.randf() < 0.12 else 0.0
				b.block(["cloth_dark", "paint_red", "paint_teal", "timber_dark", "fabric_orange", "paper"][b.rng.randi() % 6], shelf * Transform3D(Basis(Vector3.BACK, lean), Vector3(x, h + tall * 0.5, 0.26)), Vector3(w, tall, 0.16))
			else:
				x += 0.12
			x += w + 0.004


## One of four framed photographs. `wall` has its back to the wall and looks out along +Z.
func _photo(b: LevelBuilder, wall: Transform3D, n: int) -> void:
	b.block("timber_dark", wall * LevelBuilder.at(Vector3(0, 0, 0.02)), Vector3(0.80, 0.62, 0.04))
	b.face("photos", wall * Vector3(-0.36, -0.27, 0.044), wall.basis * Vector3(0.72, 0, 0), Vector3.UP * 0.54, Rect2(0.5 * (n % 2), 0.5 * (n / 2), 0.5, 0.5))


## A blackboard with yesterday's lesson still on it.
func _blackboard(b: LevelBuilder, wall: Transform3D, n: int) -> void:
	b.block("wood_door", wall * LevelBuilder.at(Vector3(0, 0, 0.02)), Vector3(2.56, 1.36, 0.04))
	b.block("wood_door", wall * LevelBuilder.at(Vector3(0, -0.70, 0.07)), Vector3(2.56, 0.04, 0.14))
	b.face("blackboard", wall * Vector3(-1.2, -0.6, 0.044), wall.basis * Vector3(2.4, 0, 0), Vector3.UP * 1.2, Rect2(0, 0.5 * n, 1.0, 0.5))


## The big room of a building, as people left it: a stove with chairs round it, a table, shelves and firewood.
## Everything stands along the walls or in the corners, so the ways through stay as wide as before.
func _lived_in(b: LevelBuilder, world: Transform3D) -> void:
	var y := 0.12
	for q: Array in [["stove", -19.9, -5.2, 0.0], ["armchair", -21.3, -4.4, 130.0], ["armchair", -18.5, -4.3, -135.0], ["stool", -20.3, -3.9, 20.0],
			["bookshelf", -17.0, -5.66, 0.0], ["cabinet", -22.9, -5.66, 0.0], ["bookshelf", -20.6, 5.66, 180.0], ["cabinet", -22.4, 5.66, 180.0],
			["house_table", -18.0, 4.5, 90.0], ["bench", -18.0, 3.55, 0.0], ["bench", -18.0, 5.4, 180.0], ["basket", -21.6, 5.3, 30.0], ["bucket", -19.1, -5.45, 0.0]]:
		b.piece(q[0], world * LevelBuilder.at(Vector3(q[1], y, q[2]), q[3]), "" if q[0] in ["stool", "basket", "bucket"] else "box", false, "metal" if q[0] == "stove" else "wood")
	b.lamp(world * Vector3(-19.9, 0.75, -4.7), 0.0, {"model": "", "color": Color(1.0, 0.45, 0.16), "energy": 1.5, "reach": 4.5, "flicker": 0.25})
	for q: Array in [[-17.0, -5.66, 0.0], [-20.6, 5.66, 180.0]]:
		_books(b, world * LevelBuilder.at(Vector3(q[0], y, q[1]), q[2]))
	for q: Array in [[-22.9, 1.95, -5.69, 0.0], [-18.45, 1.9, -5.69, 0.0], [-22.4, 1.95, 5.69, 180.0], [-18.4, 1.9, 5.69, 180.0]]:
		_photo(b, world * LevelBuilder.at(Vector3(q[0], q[1], q[2]), q[3]), int(absf(q[0]) * 10.0) % 4)
	# The stove pipe, a stone hearth under it, a rug, and split logs stacked by the wall.
	b.block("metal_dark", world * LevelBuilder.at(Vector3(-19.9, 2.25, -5.35)), Vector3(0.15, 2.8, 0.15))
	b.block("stone_dressed", world * LevelBuilder.at(Vector3(-19.9, y + 0.02, -5.25)), Vector3(1.5, 0.05, 1.3))
	b.block("fabric_orange", world * LevelBuilder.at(Vector3(-19.9, y + 0.008, -3.2)), Vector3(2.6, 0.016, 1.7), "", "y")
	for row in 4:
		for i in 5 - row:
			b.block("bark", world * LevelBuilder.at(Vector3(-20.72 - (i + row * 0.5) * 0.15 + 0.3, y + 0.07 + row * 0.13, -5.43), 0.0), Vector3(0.13, 0.13, 0.42))


## What hangs on the wall between the corridor and the big room: a survey chart of the place on both sides,
## and beside it the things people here would want by the door. Skis in the snow, oars and a life ring by the lake.
func _hung_up(b: LevelBuilder, world: Transform3D, snow: bool) -> void:
	for side: Array in [[-23.69, 90.0, -1.0], [-24.31, -90.0, 1.0]]:
		var wall := world * LevelBuilder.at(Vector3(side[0], 0.12, 0.0), side[1])
		var at := wall * LevelBuilder.at(Vector3(side[2] * 1.05, 1.92 if snow else 2.06, 0))
		b.block("timber_dark", at * LevelBuilder.at(Vector3(0, 0, 0.02)), Vector3(1.22, 1.22, 0.04))
		b.face("chart", at * Vector3(-0.56, -0.56, 0.044), at.basis * Vector3(1.12, 0, 0), Vector3.UP * 1.12, Rect2(0.5 if snow else 0.0, 0, 0.5, 1.0))
		var gear := wall * LevelBuilder.at(Vector3(side[2] * -0.75, 1.95, 0))
		if snow:
			# Two pairs of skis standing on a rail, tips up, with their poles.
			for y: float in [-0.35, 0.45]:
				b.block("wood_door", gear * LevelBuilder.at(Vector3(0, y, 0.03)), Vector3(1.5, 0.07, 0.06))
			for i in 4:
				var x := -0.55 + i * 0.13 + (0.42 if i > 1 else 0.0)
				var paint: String = ["paint_red", "fabric_orange"][i / 2]
				b.block(paint, gear * LevelBuilder.at(Vector3(x, 0.02, 0.085)), Vector3(0.075, 1.72, 0.022))
				b.block(paint, gear * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x, 0.93, 0.118)), Vector3(0.07, 0.17, 0.018))
				b.block("metal_dark", gear * LevelBuilder.at(Vector3(x, -0.08, 0.11)), Vector3(0.065, 0.26, 0.04))
			for x: float in [-0.12, 0.66]:
				b.block("metal_bare", gear * LevelBuilder.at(Vector3(x, 0.0, 0.08)), Vector3(0.018, 1.25, 0.018))
				b.block("cloth_dark", gear * LevelBuilder.at(Vector3(x, 0.66, 0.08)), Vector3(0.035, 0.16, 0.035))
				b.block("cloth_dark", gear * LevelBuilder.at(Vector3(x, -0.54, 0.08)), Vector3(0.10, 0.012, 0.10))
		else:
			# Crossed oars behind a life ring.
			for q: float in [-1.0, 1.0]:
				var oar := gear * Transform3D(Basis(Vector3.BACK, q * 1.02), Vector3(0, 0, 0.05 + q * 0.018))
				b.block("planks_raw", oar, Vector3(0.042, 1.75, 0.036))
				b.block("paint_red", oar * LevelBuilder.at(Vector3(0, 0.72, 0)), Vector3(0.15, 0.46, 0.024))
				b.block("cloth_dark", oar * LevelBuilder.at(Vector3(0, -0.80, 0)), Vector3(0.05, 0.16, 0.044))
			for i in 24:
				var a := TAU * (i + 0.5) / 24.0
				b.block("fabric_orange" if i % 6 < 5 else "plaster_white", gear * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.29 + Vector3(0, 0, 0.12)), Vector3(0.115, 0.092, 0.085))


func _arena_yard() -> void:
	var b := LevelBuilder.new("arena_yard")
	b.mix = {"crate": ["cargo", "crate", "cargo_tarp"]}
	var r := b.root
	# A mountain lodge station: dark timber over stone, slate roofs under snow, bare boards inside.
	b.swap = {"facade": {"paint_grey": "timber_dark", "concrete": "stone_rough"}, "roof_edge": {"concrete": "timber_dark"}, "wall": {"concrete": "planks_raw"}, "column": {"concrete": "timber_dark"}, "ceiling": {"concrete": "planks_raw", "metal_dark": "timber_dark"}, "floor_tile": {"floor": "planks"}}
	var t := TownBuilder.new(b)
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
		b.grid(o, plan, {"A": {"roof_snow": true, "surface": "wood", "walls": ["wall", "wall_plain"]}, "B": {"roof_snow": true, "surface": "wood", "walls": ["wall_plain", "wall_panel"]}}, links)
		for tt in [[-26.0, -8.0], [-18.0, 0.0], [-26.0, 8.0]]:
			b.tube(Vector3(tt[0] * s, 3.55, tt[1] * s), 90.0, {"color": Color(1.0, 0.8, 0.52) if s > 0 else Color(0.66, 0.86, 1.0), "energy": 3.6})
		_building_outside(b, s)
		# Yard cover: transformers down the middle, crates in the lanes.
		put.call("transformer", -6.0, -5.0, 90.0)
		put.call("transformer", -3.0, 21.0, 0.0)
		for q in [[-6.2, 5.6, 82.0, 3.6, 4], [-10.6, 9.6, 12.0, 3.0, 3], [3.6, 10.4, 70.0, 3.2, 3], [-19.0, -16.4, 6.0, 3.6, 4], [-4.6, -17.6, 40.0, 3.0, 3]]:
			t.logs(y.call(q[0] * s, q[1] * s) - Vector3.UP * 0.06, q[2] + yaw, q[3], q[4])
		t.bulbs(Vector3(-15.0 * s, 4.7, -8.0 * s), Vector3(-1.5 * s, 5.4, -13.0 * s), 0.9)
		t.bulbs(Vector3(-15.0 * s, 4.7, 2.0 * s), Vector3(-1.5 * s, 5.6, 3.0 * s), 0.9)
		t.bulbs(Vector3(-15.0 * s, 4.7, 8.6 * s), Vector3(-13.0 * s, 6.0, 25.5 * s), 0.7)
		for z in [-13.0, 3.0]:
			b.block("bark", LevelBuilder.at(y.call(-1.5 * s, z * s) + Vector3.UP * 2.8), Vector3(0.22, 5.8, 0.22), "metal")
			b.block("timber_dark+", LevelBuilder.at(y.call(-1.5 * s, z * s) + Vector3.UP * 5.75), Vector3(0.34, 0.14, 0.34))
		t.banner(Vector3(-15.3 * s, 4.0, -1.9 * s), Vector3(0, 0, -s), 0.9, 2.6, 5 if s > 0 else 4)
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
	for p in [[0.0, -3.4], [-11.5, 16.6], [11.5, -16.6]]:
		r.supplies.append(y.call(p[0], p[1]))
	r.supplies.append_array([Vector3(-22, 0.12, 3), Vector3(22, 0.12, -3)])
	b.piece("pylon", LevelBuilder.at(y.call(0.0, -46.0) - Vector3.UP * 0.6, 4.0), "", true)
	b.piece("pylon", LevelBuilder.at(y.call(2.0, 47.0) - Vector3.UP * 0.6, -4.0), "", true)
	for row in [[15.2, 5.4], [18.6, 4.4], [22.0, 3.5]]:
		for s in [-1, 1]:
			var n := LevelBuilder.at(y.call(0.0, -46.0) - Vector3.UP * 0.6, 4.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			var m := LevelBuilder.at(y.call(2.0, 47.0) - Vector3.UP * 0.6, -4.0) * Vector3(s * row[1], row[0] - 1.4, 0)
			b.cable(n, m, 2.5)
	# The cable car: its line crosses the yard high up, with cabins on the way to the pass.
	var from := Vector3(-70, 24, 34)
	var to := Vector3(74, 40, -52)
	for side in [-0.9, 0.9]:
		b.cable(from + Vector3(0, 0, side), to + Vector3(0, 0, side), 2.5, 0.05)
	for k in [[0.30, "paint_red"], [0.53, "paint_yellow"], [0.72, "paint_red"]]:
		t.cabin(from.lerp(to, k[0]) - Vector3.UP * 10.0 * k[0] * (1.0 - k[0]) + Vector3(0, 0, 0.9), rad_to_deg(atan2(-(to - from).z, (to - from).x)), k[1])
	# Pines inside the fence give the open ground some shade and cover.
	var inside := []
	for q in [[-9.0, 23.0, 0.9], [9.0, -23.0, 0.95], [-31.0, 9.5, 0.8], [31.0, -9.5, 0.8], [-15.5, -20.5, 0.85], [15.5, 20.5, 0.85], [-13.6, 12.6, 0.7], [13.6, -11.0, 0.7], [-1.4, 7.6, 0.8], [1.6, -6.4, 0.75], [-24.5, 24.5, 1.0], [24.5, -24.5, 1.0]]:
		inside.append(LevelBuilder.at(y.call(q[0], q[1]) - Vector3.UP * 0.12, q[0] * 40.0, q[2]))
		b.solid(LevelBuilder.at(y.call(q[0], q[1]) + Vector3.UP * 1.6), Vector3(0.4, 3.6, 0.4), "metal")
	b.scatter("pine_0", inside, 150.0)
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
	return valley_end(d, 0.20) + _range(x * 0.8 + 700.0, z * 0.8) * out * out * (0.85 + 0.9 * (_noise.get_noise_2d(x * 0.13 + 300.0, z * 0.13) + 0.35))


func _arena_lake() -> void:
	var b := LevelBuilder.new("arena_lake")
	b.mix = {"crate": ["cargo_tarp", "cargo", "crate", "cargo"]}
	b.snowy = false
	b.ground = "terrain_grass"
	# Boathouses: painted boards over stone, tiled roofs, whitewashed rooms.
	b.swap = {"facade": {"paint_grey": "wood_blue", "concrete": "stone_rough"}, "roof_edge": {"concrete": "wood_door"}, "wall": {"concrete": "plaster_white"}, "column": {"concrete": "stone_dressed"}, "ceiling": {"concrete": "planks_raw", "metal_dark": "wood_door"}, "floor_tile": {"floor": "tiles_clay"}}
	b.dado = "wood_blue"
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
	for i in 46:
		var x := -33.0 + i * 1.47
		var z := -28.0 + sin(i * 0.62) * 0.22
		b.ball("paint_white" if i % 3 else "paint_orange", Vector3(x, LAKE_Y + 0.04, z), 0.13 if i % 3 else 0.24)
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(0, 8, s * 28.2)), Vector3(72, 24, 0.5), "metal")
		b.solid(LevelBuilder.at(Vector3(s * 34.2, 8, 0)), Vector3(0.5, 24, 60), "metal")
	# A bridge over the bay, and a landing stage on each bank.
	for i in 7:
		b.piece("bridge", LevelBuilder.at(Vector3(-12.0 + i * 4.0, 0.62, -6.0)), "", false, "wood")
	b.solid(LevelBuilder.at(Vector3(0, 0.52, -6.0)), Vector3(28.0, 0.2, 2.4), "wood")
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(0, 1.12, -6.0 + s * 1.15)), Vector3(28.0, 1.0, 0.10), "wood")
		# Ramps on to it from the banks.
		var c := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = PackedVector3Array([Vector3(s * 14, 0.62, -7.2), Vector3(s * 14, 0.62, -4.8), Vector3(s * 17.4, 0.0, -7.2), Vector3(s * 17.4, 0.0, -4.8), Vector3(s * 14, -0.6, -7.2), Vector3(s * 14, -0.6, -4.8), Vector3(s * 17.4, -0.6, -7.2), Vector3(s * 17.4, -0.6, -4.8)])
		c.shape = cv
		b.body("wood").add_child(c)
		b.piece("dock", Transform3D(Basis(Vector3.BACK, atan2(-0.62 * s, 3.4)), Vector3(s * 15.75, 0.30, -6.0)), "", false, "wood")
		for i in 3:
			var end := LevelBuilder.at(Vector3(s * 23.0, 0.34, -15.0 - i * 4.0), 90.0)
			b.piece("dock", end, "", false, "wood")
			b.solid(end * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), Vector3(4.0, 0.2, 2.4), "wood")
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
		_building_outside(b, s, shift, "roof_clay", "wood_blue")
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
	r.supplies = [Vector3(0, 0.62, -6), Vector3(-22, 0.48, 9), Vector3(22, 0.48, 9), y.call(0.0, 18.0)]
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


# ------------------------------------------------------------------------------- arena: Old Town

const LOW := 1.2
const HIGH := 4.2


## Positive on land. The town stands on a bay: open sea to the south, headlands left and right.
func _coast(x: float, z: float) -> float:
	return 29.0 + pow(maxf(absf(x) - 46.0, 0.0), 1.15) * 0.62 + _noise.get_noise_2d(x * 0.7, 9.0) * 9.0 * smoothstep(44.0, 70.0, absf(x)) - z


func _town_ground(x: float, z: float) -> float:
	var land := _coast(x, z)
	if land < 0.0:
		return maxf(-0.3 + land * 0.22, -9.0)
	var y := lerpf(-0.3, 0.75, smoothstep(0.0, 5.0, land))
	y = lerpf(y, HIGH - 0.4, smoothstep(1.0, -4.0, z)) if absf(x) < 45.0 else y + 3.0 * smoothstep(8.0, 40.0, land)
	var out := maxf(absf(x) - 45.0, -z - 38.0)
	y += valley_end(out, 0.16) * smoothstep(2.0, 30.0, land)
	var d := Vector2(x, z).length()
	var hills := _range(x, z) * smoothstep(100.0, 460.0, d) * smoothstep(10.0, 220.0, land) * 0.95
	return y + (_noise.get_noise_2d(x, z) * 2.4 * smoothstep(6.0, 60.0, land) + hills) * smoothstep(0.0, 20.0, out)


func _arena_town() -> void:
	var b := LevelBuilder.new("arena_town")
	b.mix = {"crate": ["cargo", "cargo", "cargo_tarp"]}
	b.snowy = false
	b.chunk = 16.0
	b.ground = "terrain_grass"
	var t := TownBuilder.new(b)
	var r := b.root
	_dusk(r)
	r.sun_angles = Vector3(-42, 28, 0)
	r.beds = []
	r.track = "tension"
	r.snowfall = 0.0
	r.dust = 0.0
	r.leaves = 0.5
	r.gulls = 0.6
	r.grounds = Rect2(-46, -40, 92, 76)
	r.water_y = LAKE_Y
	r.sky_turn = -0.5
	r.ambient_scale = 0.86
	r.grass_material = Kit.material("tuft")
	r.ground_material = Kit.material("terrain_grass")
	var h := func(x: float, z: float) -> float: return _town_ground(x, z)
	var bare := func(x: float, z: float) -> float: return pad(x, z, Rect2(-46, -40, 92, 70), 8.0)
	b.terrain(Rect2(-96, -96, 192, 160), 4.0, h, bare, true)
	b.terrain(Rect2(-480, -480, 960, 960), 10.0, h, bare, false, Rect2(-90, -90, 180, 150), 0.6)
	var sheets: Array[Mesh] = [b._save_res(b.water_mesh(Rect2(-90, 26, 180, 60), 1.5, LAKE_Y, h), "sea_near"), b._save_res(b.water_mesh(Rect2(-480, 26, 960, 480), 12.0, LAKE_Y, h, Rect2(-90, 26, 180, 60)), "sea_mid"), b._save_res(b.water_mesh(Rect2(-2400, 506, 4800, 1800), 150.0, LAKE_Y, h), "sea_far")]
	b.place(LakeWater.new(), LevelBuilder.at(Vector3(0, LAKE_Y, 0)), {"meshes": sheets, "area": Rect2(-90, 28, 180, 60)}, "Sea")
	_town_ground_floor(b, t)
	for s in [1.0, -1.0]:
		_town_tavern(b, t, s)
	_town_scholars(b, t)
	_town_garden(b, t)
	_town_tower(b, t)
	_town_edges(b, t, h)
	_town_square(b, t)
	_town_props(b, t)
	for s in [-1.0, 1.0]:
		for p in [[-30, 23.0, LOW], [-30, 9.5, LOW], [-30, 15.5, LOW], [-25.5, 5.2, LOW], [-22, 24.0, LOW], [-30, -6, HIGH], [-29, -14, HIGH], [-29, -22.5, HIGH], [-20, -24, HIGH], [-27.5, 1.0, HIGH]]:
			var at := Vector3(p[0] * s, p[2] + 0.1, p[1])
			r.spawns.append(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z)), at))
	r.spawn = r.spawns[0]
	r.supplies = [Vector3(0, LOW, 8.8), Vector3(0, HIGH, -13), Vector3(-19, LOW + 3.6, 16.5), Vector3(19, LOW + 3.6, 16.5), Vector3(22.4, HIGH, -13), Vector3(-17, HIGH, -15.5)]
	b.finish(get_tree(), AABB(Vector3(-33, 0, -28), Vector3(66, 12, 56)))


## Streets, the terrace that carries the upper town, its three flights of steps and the quay.
func _town_ground_floor(b: LevelBuilder, t: TownBuilder) -> void:
	b.face("cobble", Vector3(-46, LOW, 29), Vector3(92, 0, 0), Vector3(0, 0, -32))
	b.solid(LevelBuilder.at(Vector3(0, LOW - 0.6, 13)), Vector3(92, 1.2, 32))
	# The square: a fan of small stones with a dressed border.
	b.face("cobble_fan", Vector3(-12, LOW + 0.012, 23), Vector3(24, 0, 0), Vector3(0, 0, -17))
	for e in [[Vector3(0, 0, 23.2), Vector3(24.8, 0.04, 0.4)], [Vector3(0, 0, 5.8), Vector3(24.8, 0.04, 0.4)], [Vector3(-12.2, 0, 14.5), Vector3(0.4, 0.04, 17)], [Vector3(12.2, 0, 14.5), Vector3(0.4, 0.04, 17)]]:
		b.block("stone_dressed", LevelBuilder.at(e[0] + Vector3.UP * (LOW + 0.005)), e[1], "", "y")
	var decks := [Rect2(-46, -40, 92, 37), Rect2(-46, -3, 24, 6), Rect2(-18, -3, 14, 6), Rect2(4, -3, 14, 6), Rect2(22, -3, 24, 6)]
	for d: Rect2 in decks:
		b.face("cobble", Vector3(d.position.x, HIGH, d.end.y), Vector3(d.size.x, 0, 0), Vector3(0, 0, -d.size.y))
		b.solid(LevelBuilder.at(Vector3(d.get_center().x, HIGH - 1.6, d.get_center().y)), Vector3(d.size.x, 3.2, d.size.y))
	var rise := HIGH - LOW
	for s in [[-46.0, -22.0], [-18.0, -4.0], [4.0, 18.0], [22.0, 46.0]]:
		var a := Vector3(s[0], LOW, 3)
		var c := Vector3(s[1], LOW, 3)
		var arches := []
		var x := 1.2
		while x < s[1] - s[0] - 2.8:
			arches.append({"x": x, "y": 0.0, "w": 1.9, "h": 2.4, "arch": true})
			x += 4.0
		t.wall("stone_rough", a, c, rise, arches, "", 0.4, "", 0.5)
		for g in arches:
			b.face("wood_door", a + Vector3(g.x, 0, -0.48), Vector3(1.9, 0, 0), Vector3(0, 2.4, 0))
		t.trim("stone_dressed", a, Vector3.RIGHT, 0, rise - 0.18, s[1] - s[0], 0.2, 0.0, 0.10)
		t.balustrade(Vector3(maxf(s[0], -33), HIGH, 2.8), Vector3(minf(s[1], 33), HIGH, 2.8))
	for x in [[-22.0, 1.0], [-18.0, -1.0], [-4.0, 1.0], [4.0, -1.0], [18.0, 1.0], [22.0, -1.0]]:
		# Walls beside the steps: the terrace on one side, a rail on top.
		var a := Vector3(x[0], LOW, 3.0 if x[1] > 0 else -3.0)
		var c := Vector3(x[0], LOW, -3.0 if x[1] > 0 else 3.0)
		t.wall("stone_rough", a, c, rise)
		t.balustrade(Vector3(x[0] - x[1] * 0.2, HIGH, -2.9), Vector3(x[0] - x[1] * 0.2, HIGH, 2.6))
	t.stairs(Vector3(0, LOW, 3.0), Vector3.FORWARD, 8.0, 6.0, rise)
	for x in [-20.0, 20.0]:
		t.stairs(Vector3(x, LOW, 3.0), Vector3.FORWARD, 4.0, 6.0, rise)
	# A stone divider down the middle of the great steps, with lamps on its ends.
	for z in [3.0, -3.0]:
		var y := LOW if z > 0 else HIGH
		b.block("stone_dressed", LevelBuilder.at(Vector3(0, y + 0.55, z)), Vector3(0.7, 1.1, 0.7), "concrete")
		b.lamp(Vector3(0, y + 1.1, z), 90.0, {"model": "street_lamp", "energy": 3.0, "reach": 12.0, "light_offset": Vector3(0, 3.3, 0), "color": Color(1.0, 0.74, 0.42)})
	# The quay: a kerb, mooring posts, and the drop to the water.
	b.face("stone_rough", Vector3(-46, -3, 29), Vector3(92, 0, 0), Vector3(0, 4.2, 0))
	b.block("stone_dressed", LevelBuilder.at(Vector3(0, LOW + 0.05, 28.75)), Vector3(92, 0.2, 0.6))
	b.block("stone_dressed", LevelBuilder.at(Vector3(0, LOW + 0.3, 26.4)), Vector3(66, 0.6, 0.4), "concrete", "y")
	b.solid(LevelBuilder.at(Vector3(0, 9, 26.6)), Vector3(68, 18, 0.4), "metal")
	for i in 15:
		var x := -31.5 + i * 4.5
		b.block("stone_dressed", LevelBuilder.at(Vector3(x, LOW + 0.45, 26.4)), Vector3(0.55, 0.9, 0.55), "", "y")
		if i % 3 == 1:
			b.block("metal_dark", LevelBuilder.at(Vector3(x + 2.0, LOW + 0.35, 28.2)), Vector3(0.28, 0.6, 0.28))
			b.block("metal_dark", LevelBuilder.at(Vector3(x + 2.0, LOW + 0.65, 28.2)), Vector3(0.42, 0.14, 0.42))


## The two big houses beside the square. Both floors are open to fight through: arcade or shops below,
## a stair inside, and a terrace looking over the square above. s mirrors the plan.
func _town_tavern(b: LevelBuilder, t: TownBuilder, s: float) -> void:
	var mat := "plaster_ochre" if s > 0 else "plaster_rose"
	var paint := "wood_green" if s > 0 else "wood_blue"
	var up := 3.6
	# Plans are written for the west house: x -28 to -16, z 8 to 20.
	var wall := func(x0: float, z0: float, x1: float, z1: float, y: float, hh: float, holes: Array, m: String, inner: String) -> void:
		var a := Vector3(x0 * s, y, z0)
		var c := Vector3(x1 * s, y, z1)
		if s < 0:
			var l := a.distance_to(c)
			var turned := holes.map(func(g): var q: Dictionary = g.duplicate(); q.x = l - g.x - g.w; return q)
			t.wall(m, c, a, hh, turned, inner, 0.36, "concrete")
			_town_frames(b, t, c, (a - c).normalized(), turned, paint)
		else:
			t.wall(m, a, c, hh, holes, inner, 0.36, "concrete")
			_town_frames(b, t, a, (c - a).normalized(), holes, paint)
	var win := func(x: float, y := 0.95) -> Dictionary: return {"x": x, "y": y, "w": 1.2, "h": 1.5, "kind": "window"}
	var way := func(x: float, w := 1.6, arch := false) -> Dictionary: return {"x": x, "y": 0.0, "w": w, "h": 2.5 if not arch else 2.7, "arch": arch, "kind": "door"}
	var inside := "plaster_white"
	# Ground floor: west, south, east, north.
	wall.call(-28, 8, -28, 20, LOW, up, [way.call(1.4), win.call(5.2), win.call(8.6)], mat, inside)
	wall.call(-28, 20, -16, 20, LOW, up, [win.call(1.6), way.call(4.4), win.call(8.6)], mat, inside)
	wall.call(-16, 20, -16, 8, LOW, up, [way.call(1.6, 2.0, true), win.call(5.4), way.call(8.4, 2.0, true)], mat, inside)
	wall.call(-16, 8, -28, 8, LOW, up, [win.call(1.6), way.call(5.2), win.call(9.0)], mat, inside)
	# Upper floor.
	var y1 := LOW + up
	wall.call(-28, 8, -28, 20, y1, up, [win.call(1.6), win.call(5.2), win.call(8.8)], mat, inside)
	wall.call(-28, 20, -16, 20, y1, up, [win.call(1.6), win.call(5.2), win.call(8.8)], mat, inside)
	wall.call(-16, 20, -16, 8, y1, up, [way.call(1.8), win.call(5.4), way.call(8.6)], mat, inside)
	wall.call(-16, 8, -28, 8, y1, up, [win.call(1.6), win.call(5.2), win.call(8.8)], mat, inside)
	# The wall between the two ground floor rooms, both faces plastered.
	wall.call(-22.2, 8.36, -22.2, 19.64, LOW, up - 0.3, [way.call(1.6, 1.7), way.call(8.0, 1.7)], "plaster_white", inside)
	b.face("tiles_clay", Vector3(minf(-28 * s, -16 * s), LOW + 0.015, 20), Vector3(12, 0, 0), Vector3(0, 0, -12))
	# Upper boards, with a gap over the stairs: x -27.6 to -26, z 11.4 to 18.
	for d: Rect2 in [Rect2(-25.9, 8.36, 9.54, 11.28), Rect2(-27.64, 8.36, 1.74, 3.4), Rect2(-27.64, 18.0, 1.74, 1.64)]:
		var x0 := d.position.x if s > 0 else -d.end.x
		var c := Vector3(x0 + d.size.x * 0.5, y1 - 0.12, d.get_center().y)
		b.face("planks", Vector3(x0, y1, d.end.y), Vector3(d.size.x, 0, 0), Vector3(0, 0, -d.size.y))
		b.face("wood_door", Vector3(x0, y1 - 0.24, d.position.y), Vector3(d.size.x, 0, 0), Vector3(0, 0, d.size.y))
		b.solid(LevelBuilder.at(c), Vector3(d.size.x, 0.24, d.size.y), "metal")
	b.block("wood_door", LevelBuilder.at(Vector3(-25.9 * s, y1 - 0.12, 14.9)), Vector3(0.05, 0.26, 6.3))
	for z in [9.6, 11.4, 13.2, 15.0, 16.8, 18.6]:
		b.block("wood_door", LevelBuilder.at(Vector3(-21.1 * s, y1 - 0.34, z)), Vector3(9.4, 0.22, 0.2))
	# The stair climbs north along the outer wall.
	t.stairs(Vector3(-26.78 * s, LOW, 17.7), Vector3.FORWARD, 1.62, 5.95, up, "planks")
	b.block("wood_door", LevelBuilder.at(Vector3(-25.93 * s, y1 + 0.5, 14.9)), Vector3(0.08, 0.10, 6.2))
	for i in 11:
		b.block("wood_door", LevelBuilder.at(Vector3(-25.93 * s, y1 + 0.25, 11.9 + i * 0.6)), Vector3(0.05, 0.5, 0.05))
	b.solid(LevelBuilder.at(Vector3(-25.93 * s, y1 + 0.45, 14.9)), Vector3(0.10, 0.9, 6.2), "metal")
	var plan := Rect2(-28, 8, 12, 12) if s > 0 else Rect2(16, 8, 12, 12)
	b.face("plaster_white", Vector3(plan.position.x, y1 + up, 8), Vector3(12, 0, 0), Vector3(0, 0, 12))
	b.solid(LevelBuilder.at(Vector3(-22 * s, y1 + up + 0.2, 14)), Vector3(12, 0.4, 12))
	for e in [["S", Vector3(plan.position.x, y1, 20), Vector3.RIGHT], ["N", Vector3(plan.end.x, y1, 8), Vector3.LEFT], ["E", Vector3(plan.end.x, y1, 20), Vector3.FORWARD], ["W", Vector3(plan.position.x, y1, 8), Vector3.BACK]]:
		t.trim("stone_dressed", e[1], e[2], -0.12, up - 0.2, 12.24, 0.26, 0.0, 0.18)
		t.trim("stone_dressed", e[1], e[2], 0.0, -0.1, 12.0, 0.14, 0.0, 0.07)
	t.roof(plan, y1 + up + 0.04, 0.40)
	t.chimney(Vector3(-24.5 * s, y1 + up + 0.8, 11), 1.8)
	# The terrace over the square, carried by an arcade.
	var front := -13.0 * s
	var a := Vector3(front, LOW, 20) if s > 0 else Vector3(front, LOW, 8)
	var c := Vector3(front, LOW, 8) if s > 0 else Vector3(front, LOW, 20)
	var arches := []
	for i in 4:
		arches.append({"x": 0.42 + i * 2.88, "y": 0.0, "w": 2.42, "h": 3.05, "arch": true})
	t.wall("stone_rough", a, c, up - 0.24, arches, "stone_rough", 0.46, "concrete")
	for z in [20.0, 8.0]:
		var o := Vector3(minf(-16.0 * s, front), LOW, z) if z > 14 else Vector3(maxf(-16.0 * s, front), LOW, z)
		t.wall("stone_rough", o, o + Vector3(3.0 if z > 14 else -3.0, 0, 0), up - 0.24, [{"x": 0.45, "y": 0.0, "w": 2.1, "h": 2.9, "arch": true}], "stone_rough", 0.4, "concrete")
	var mid := -14.5 * s
	b.block("stone_dressed", LevelBuilder.at(Vector3(mid, y1 - 0.12, 14)), Vector3(3.3, 0.24, 12.3), "concrete")
	b.face("tiles_clay", Vector3(mid - 1.5, y1 + 0.012, 20), Vector3(3.0, 0, 0), Vector3(0, 0, -12))
	t.balustrade(Vector3(front - 0.1 * s, y1, 8.1), Vector3(front - 0.1 * s, y1, 19.9))
	for z in [8.15, 19.85]:
		t.balustrade(Vector3(minf(front, -15.9 * s), y1, z), Vector3(maxf(front, -15.9 * s), y1, z))
	for z in [10.3, 14.1, 17.8]:
		b.lamp(Vector3(mid, y1 - 0.55, z), 0.0, {"model": "", "energy": 1.6, "reach": 6.0, "color": Color(1.0, 0.72, 0.40), "light_offset": Vector3.ZERO})
	for p in [[-25.0, 10.5, LOW], [-19.0, 14.0, LOW], [-22.0, 14.0, y1]]:
		b.lamp(Vector3(p[0] * s, p[2] + 2.6, p[1]), 0.0, {"model": "lamp_wall" if false else "", "energy": 2.6, "reach": 9.0, "color": Color(1.0, 0.78, 0.50), "light_offset": Vector3.ZERO})
		b.block("glow_lamp", LevelBuilder.at(Vector3(p[0] * s, p[2] + 2.72, p[1])), Vector3(0.22, 0.26, 0.22))
		b.block("metal_dark", LevelBuilder.at(Vector3(p[0] * s, p[2] + 3.05, p[1])), Vector3(0.05, 0.5, 0.05))
		b.block("metal_dark", LevelBuilder.at(Vector3(p[0] * s, p[2] + 2.88, p[1])), Vector3(0.34, 0.05, 0.34))
	var out := Vector3(-16.0 * s, y1, 20) if s > 0 else Vector3(-16.0 * s, y1, 8)
	var along := Vector3.FORWARD if s > 0 else Vector3.BACK
	t.climber(out, along, 0.2, -0.3, 1.5, 3.4)
	t.climber(out, along, 10.4, -0.3, 1.5, 3.6)
	t.climber(a, (c - a).normalized(), 4.6, 2.2, 2.8, 1.9)
	# What people left inside.
	var put := func(m: String, x: float, z: float, turn: float, y := LOW, how := "box") -> void: b.piece(m, LevelBuilder.at(Vector3(x * s, y + 0.01, z), turn), how, false, "metal")
	for q in [["house_table", -19.0, 12.2, 10.0], ["house_table", -18.4, 16.4, 96.0], ["wine_barrel", -21.4, 18.9, 0.0], ["wine_barrel", -20.6, 19.1, 70.0], ["wine_barrel", -24.9, 8.95, 20.0], ["long_crate", -21.5, 10.3, 4.0], ["long_crate", -24.6, 19.2, 88.0], ["basket", -23.2, 18.9, 0.0]]:
		put.call(q[0], q[1], q[2], q[3])
	for q in [["house_table", -21.0, 12.0, 30.0], ["long_crate", -17.2, 14.0, 0.0], ["wine_barrel", -24.6, 19.0, 0.0], ["wood_case", -19.8, 19.0, 90.0], ["long_crate", -22.6, 16.6, 60.0]]:
		put.call(q[0], q[1], q[2], q[3], y1)
	b.root.probes.append(AABB(Vector3(plan.position.x, LOW, 8), Vector3(12, 3.4, 12)))


## Frames and thrown-back shutters round openings people can walk or shoot through.
func _town_frames(b: LevelBuilder, t: TownBuilder, o: Vector3, u: Vector3, holes: Array, paint: String) -> void:
	for g in holes:
		if g.get("kind", "") == "window":
			t.trim("stone_dressed", o, u, g.x - 0.14, g.y - 0.12, g.w + 0.28, 0.12, 0.0, 0.12)
			for x in [g.x - g.w * 0.5 - 0.04, g.x + g.w + 0.04]:
				t.trim(paint, o, u, x, g.y, g.w * 0.5, g.h, 0.02, 0.07)
				t.trim(paint, o, u, x, g.y + 0.25, g.w * 0.5, 0.1, 0.07, 0.095)
				t.trim(paint, o, u, x, g.y + g.h - 0.35, g.w * 0.5, 0.1, 0.07, 0.095)
		elif not g.get("arch", false):
			for x in [g.x - 0.17, g.x + g.w]:
				t.trim("stone_dressed", o, u, x, 0.0, 0.17, g.h + 0.17, 0.0, 0.06)
			t.trim("stone_dressed", o, u, g.x, g.h, g.w, 0.17, 0.0, 0.06)


## Upper town, west: an old school. One open floor with two rooms, closed storeys above.
func _town_scholars(b: LevelBuilder, t: TownBuilder) -> void:
	var y := HIGH
	var m := "plaster_white"
	var win := func(x: float) -> Dictionary: return {"x": x, "y": 0.95, "w": 1.2, "h": 1.5, "kind": "window"}
	var way := func(x: float, arch := false) -> Dictionary: return {"x": x, "y": 0.0, "w": 1.8, "h": 2.7 if arch else 2.5, "arch": arch, "kind": "door"}
	var sides := [
		[Vector3(-26, y, -9), Vector3(-14, y, -9), [win.call(1.4), way.call(5.0, true), win.call(9.2)]],
		[Vector3(-14, y, -9), Vector3(-14, y, -21), [win.call(1.4), way.call(3.6), win.call(7.0), win.call(9.6)]],
		[Vector3(-14, y, -21), Vector3(-26, y, -21), [way.call(1.6), win.call(5.4), way.call(8.4)]],
		[Vector3(-26, y, -21), Vector3(-26, y, -9), [win.call(1.4), way.call(4.2), win.call(8.6)]]]
	for q in sides:
		t.wall(m, q[0], q[1], 3.5, q[2], "plaster_ochre", 0.38, "concrete")
		_town_frames(b, t, q[0], (q[1] - q[0]).normalized(), q[2], "wood_blue")
	t.wall("plaster_ochre", Vector3(-20, y, -20.62), Vector3(-20, y, -9.38), 3.5, [{"x": 2.0, "y": 0.0, "w": 2.2, "h": 2.7, "arch": true}, {"x": 7.4, "y": 0.0, "w": 2.2, "h": 2.7, "arch": true}], "plaster_ochre", 0.38, "concrete")
	b.face("tiles_clay", Vector3(-26, y + 0.015, -9), Vector3(12, 0, 0), Vector3(0, 0, -12))
	b.face("plaster_white", Vector3(-26, y + 3.5, -21), Vector3(12, 0, 0), Vector3(0, 0, 12))
	for x in range(1, 8):
		b.block("wood_door", LevelBuilder.at(Vector3(-26 + x * 1.5, y + 3.38, -15)), Vector3(0.2, 0.24, 11.2))
	t.house(Rect2(-26, -21, 12, 12), y + 3.5, 2, "NSEW", {"mat": m, "paint": "wood_blue"})
	for p in [[-23.0, -15.0], [-17.0, -15.0]]:
		b.lamp(Vector3(p[0], y + 2.6, p[1]), 0.0, {"model": "", "energy": 2.6, "reach": 9.0, "color": Color(1.0, 0.80, 0.54), "light_offset": Vector3.ZERO})
		b.block("glow_lamp", LevelBuilder.at(Vector3(p[0], y + 2.72, p[1])), Vector3(0.22, 0.26, 0.22))
		b.block("metal_dark", LevelBuilder.at(Vector3(p[0], y + 3.05, p[1])), Vector3(0.05, 0.6, 0.05))
	for q in [["house_table", -24.4, -12.0, 0.0], ["house_table", -24.4, -17.8, 4.0], ["house_table", -17.2, -12.6, 90.0], ["long_crate", -15.2, -19.6, 10.0], ["wood_case", -14.95, -15.2, 0.0], ["wine_barrel", -25.0, -20.1, 0.0],
			["bookshelf", -18.0, -9.42, 180.0], ["bookshelf", -22.15, -9.42, 180.0], ["bookshelf", -18.4, -20.58, 0.0], ["cabinet", -21.5, -20.58, 0.0], ["bookshelf", -25.58, -13.7, 90.0], ["bench", -22.2, -14.8, 90.0], ["bench", -23.5, -14.4, 90.0], ["stool", -20.8, -16.1, 30.0]]:
		b.piece(q[0], LevelBuilder.at(Vector3(q[1], y + 0.01, q[2]), q[3]), "" if q[0] == "stool" else "box", false, "wood")
		if q[0] == "bookshelf":
			_books(b, LevelBuilder.at(Vector3(q[1], y + 0.01, q[2]), q[3]))
	_blackboard(b, LevelBuilder.at(Vector3(-20.0, y + 1.65, -14.8), -90.0), 0)
	_blackboard(b, LevelBuilder.at(Vector3(-19.62, y + 1.65, -14.8), 90.0), 1)
	_photo(b, LevelBuilder.at(Vector3(-21.5, y + 1.9, -20.6), 0.0), 1)
	_photo(b, LevelBuilder.at(Vector3(-14.4, y + 1.8, -15.25), -90.0), 0)
	t.climber(Vector3(-26, y, -9), Vector3.RIGHT, 0.0, 0.2, 1.6, 5.5)
	t.climber(Vector3(-14, y, -9), Vector3.FORWARD, 10.2, 0.0, 1.8, 6.5, false)
	b.root.probes.append(AABB(Vector3(-26, y, -21), Vector3(12, 3.5, 12)))


## Upper town, east: a walled garden with a well, a covered walk and orange trees.
func _town_garden(b: LevelBuilder, t: TownBuilder) -> void:
	var y := HIGH
	var arch := func(x: float) -> Dictionary: return {"x": x, "y": 0.0, "w": 2.0, "h": 2.4, "arch": true}
	var look := func(x: float) -> Dictionary: return {"x": x, "y": 1.1, "w": 1.3, "h": 1.0}
	for q in [[Vector3(14, y, -9), Vector3(26, y, -9), [look.call(1.6), arch.call(5.0), look.call(9.0)]], [Vector3(26, y, -9), Vector3(26, y, -21), [arch.call(1.6), look.call(5.6), arch.call(8.4)]],
			[Vector3(26, y, -21), Vector3(14, y, -21), [look.call(1.4), arch.call(5.0), look.call(9.2)]], [Vector3(14, y, -21), Vector3(14, y, -9), [arch.call(1.6), look.call(5.4), arch.call(8.4)]]]:
		t.wall("plaster_broken", q[0], q[1], 2.9, q[2], "plaster_broken", 0.42, "concrete")
		var u: Vector3 = (q[1] - q[0]).normalized()
		var o: Vector3 = q[0] - u.cross(Vector3.UP) * 0.21
		b.block("stone_dressed", Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), o + u * 6.0 + Vector3.UP * 2.96), Vector3(12.2, 0.14, 0.62))
	b.face("tiles_clay", Vector3(14, y + 0.015, -9), Vector3(12, 0, 0), Vector3(0, 0, -12))
	# The well.
	for i in 8:
		var a := i * TAU / 8.0
		var c := Vector3(20, y + 0.45, -15) + Vector3(cos(a), 0, sin(a)) * 0.95
		b.block("stone_rough", Transform3D(Basis(Vector3.UP, -a), c), Vector3(0.34, 0.9, 0.86))
		b.block("stone_dressed", Transform3D(Basis(Vector3.UP, -a), c + Vector3.UP * 0.5), Vector3(0.44, 0.12, 0.94))
	b.solid(LevelBuilder.at(Vector3(20, y + 0.5, -15)), Vector3(1.9, 1.0, 1.9))
	for s in [-1.05, 1.05]:
		b.block("wood_door", LevelBuilder.at(Vector3(20 + s, y + 1.3, -15)), Vector3(0.14, 2.6, 0.14))
	b.block("wood_door", LevelBuilder.at(Vector3(20, y + 2.3, -15)), Vector3(2.2, 0.12, 0.12))
	t.roof(Rect2(18.8, -15.6, 2.4, 1.2), y + 2.6, 0.7, "x", "wood_door", 0.15)
	b.piece("bucket", LevelBuilder.at(Vector3(20.3, y + 1.0, -14.2), 30.0), "")
	# A covered walk with vines along the north side.
	for i in 5:
		b.block("wood_door", LevelBuilder.at(Vector3(15.2 + i * 2.4, y + 1.25, -18.4)), Vector3(0.16, 2.5, 0.16), "metal")
		b.block("wood_door", LevelBuilder.at(Vector3(15.2 + i * 2.4, y + 2.5, -19.5)), Vector3(0.12, 0.14, 2.6))
	b.block("wood_door", LevelBuilder.at(Vector3(20, y + 2.62, -18.4)), Vector3(10.2, 0.14, 0.14))
	for i in 46:
		t.sprig(Vector3(b.rng.randf_range(15, 25), y + b.rng.randf_range(2.5, 2.85), b.rng.randf_range(-20.4, -18.2)), Vector3.RIGHT.rotated(Vector3.UP, b.rng.randf() * TAU), 1.3, 1.3, i % 3 != 0, b.rng.randf_range(0.7, 1.3))
	for p in [[16.4, -11.4, 0.42], [23.8, -11.6, 0.40], [23.7, -17.0, 0.36], [16.3, -16.8, 0.36]]:
		b.block("stone_rough", LevelBuilder.at(Vector3(p[0], y + 0.25, p[1])), Vector3(1.5, 0.5, 1.5), "concrete", "y")
		b.scatter("tree_1" if p[2] > 0.37 else "tree_0", [LevelBuilder.at(Vector3(p[0], y + 0.4, p[1]), p[0] * 50.0, p[2] * (1.0 if p[2] > 0.37 else 0.85))], 90.0, false)
		b.solid(LevelBuilder.at(Vector3(p[0], y + 1.4, p[1])), Vector3(0.25, 2.0, 0.25), "metal")
		for k in 5:
			t.sprig(Vector3(p[0] + b.rng.randf_range(-0.5, 0.5), y + 0.75, p[1] + b.rng.randf_range(-0.5, 0.5)), Vector3.RIGHT.rotated(Vector3.UP, k * 1.3), 0.8, 0.7, k % 2 == 0)
	t.climber(Vector3(14, y, -21), Vector3.BACK, 3.4, 0.4, 2.2, 2.7)
	t.climber(Vector3(14, y, -9), Vector3.RIGHT, 7.0, 0.6, 2.0, 2.5)
	t.climber(Vector3(26, y, -9), Vector3.FORWARD, 3.6, 0.4, 2.0, 2.6, false)
	for p in [[15.0, -13.0, 90.0], [25.0, -14.0, -90.0]]:
		b.piece("bench", LevelBuilder.at(Vector3(p[0], y + 0.01, p[1]), p[2]), "box", false, "metal")


## The bell tower at the head of the great steps. Its foot is an open crossing with four arches.
func _town_tower(b: LevelBuilder, t: TownBuilder) -> void:
	var c := Vector3(0, HIGH, -13)
	var half := 3.2
	var corners := [Vector3(-half, 0, half), Vector3(half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]
	var levels := [[0.0, 5.2, "stone_rough"], [5.2, 6.4, "stone_rough"], [11.6, 4.0, "stone_dressed"], [15.6, 4.6, "stone_dressed"]]
	for l in levels:
		for i in 4:
			var a: Vector3 = c + corners[i] + Vector3.UP * l[0]
			var q: Vector3 = c + corners[(i + 1) % 4] + Vector3.UP * l[0]
			var holes := []
			if l[0] == 0.0:
				holes = [{"x": 1.5, "y": 0.0, "w": 3.4, "h": 4.1, "arch": true}]
			elif l[0] == 15.6:
				holes = [{"x": 1.0, "y": 0.6, "w": 1.7, "h": 3.1, "arch": true}, {"x": 3.7, "y": 0.6, "w": 1.7, "h": 3.1, "arch": true}]
			elif l[0] == 5.2:
				holes = [{"x": 2.7, "y": 2.0, "w": 1.0, "h": 2.4, "arch": true}]
			t.wall(l[2], a, q, l[1], holes, l[2] if l[0] in [0.0, 15.6] else "", 0.7, "concrete" if l[0] == 0.0 else "", 0.5)
			var u := (q - a).normalized()
			if l[0] == 5.2:
				b.face("glass_dark", a + u * 2.7 + Vector3.UP * 2.0 - u.cross(Vector3.UP) * 0.48, u, Vector3.UP * 2.4)
			t.trim("stone_dressed", a, u, -0.22, l[1] - 0.22, half * 2.0 + 0.44, 0.34, 0.0, 0.24)
			if l[0] < 15.0:
				for x in [0.0, half * 2.0 - 0.55]:
					t.trim("stone_dressed", a, u, x, 0.0, 0.55, l[1] - 0.2, 0.0, 0.07)
			if l[0] == 11.6:
				# The clock.
				var mid := a + u * half + Vector3.UP * 1.9 + u.cross(Vector3.UP) * 0.10
				for k in 24:
					var g := k * TAU / 24.0
					var g2 := (k + 1) * TAU / 24.0
					var v := Vector3.UP
					b._add_poly("paint_white", PackedVector3Array([mid, mid + u * cos(g2) * 1.25 + v * sin(g2) * 1.25, mid + u * cos(g) * 1.25 + v * sin(g) * 1.25]), u, v)
					b._add_poly("copper", PackedVector3Array([mid + (u * cos(g) + v * sin(g)) * 1.22 + u.cross(v) * 0.04, mid + (u * cos(g2) + v * sin(g2)) * 1.22 + u.cross(v) * 0.04, mid + (u * cos(g2) + v * sin(g2)) * 1.42 + u.cross(v) * 0.04, mid + (u * cos(g) + v * sin(g)) * 1.42 + u.cross(v) * 0.04]), u, v)
				for k in 12:
					var g := k * TAU / 12.0
					var dir := u * cos(g) + Vector3.UP * sin(g)
					b.block("metal_dark", Transform3D(Basis(dir.cross(u.cross(Vector3.UP)), dir, u.cross(Vector3.UP)), mid + dir * 1.03 + u.cross(Vector3.UP) * 0.02), Vector3(0.07, 0.2, 0.03))
				for hand in [[0.9, 0.06, 2.2], [0.62, 0.09, 0.35]]:
					var dir := u * cos(hand[2]) + Vector3.UP * sin(hand[2])
					b.block("metal_dark", Transform3D(Basis(dir.cross(u.cross(Vector3.UP)), dir, u.cross(Vector3.UP)), mid + dir * hand[0] * 0.42 + u.cross(Vector3.UP) * 0.04), Vector3(hand[1], hand[0], 0.03))
	b.face("stone_dressed", c + Vector3(-half, 5.0, -half), Vector3(half * 2, 0, 0), Vector3(0, 0, half * 2))
	b.solid(LevelBuilder.at(c + Vector3.UP * 13.0), Vector3(half * 2, 15.6, half * 2))
	b.face("stone_dressed", c + Vector3(-half, 15.7, half), Vector3(half * 2, 0, 0), Vector3(0, 0, -half * 2))
	t.roof(Rect2(-half, -13 - half, half * 2, half * 2), c.y + 20.3, 0.62, "", "stone_dressed", 0.5)
	b.block("copper", LevelBuilder.at(c + Vector3.UP * 23.4), Vector3(0.12, 2.4, 0.12))
	b.block("copper", LevelBuilder.at(c + Vector3.UP * 24.0), Vector3(0.9, 0.12, 0.12))
	# The bell.
	for i in 12:
		var g := i * TAU / 12.0
		var g2 := (i + 1) * TAU / 12.0
		var prof := [[0.22, 18.3], [0.5, 18.1], [0.62, 17.3], [0.95, 16.7]]
		for k in 3:
			var p := func(a: float, j: int) -> Vector3: return c + Vector3(cos(a) * prof[j][0], prof[j][1], sin(a) * prof[j][0])
			var pts := PackedVector3Array([p.call(g, k + 1), p.call(g, k), p.call(g2, k), p.call(g2, k + 1)])
			b._add_poly("copper", pts, Vector3(sin((g + g2) * 0.5), 0, -cos((g + g2) * 0.5)), Vector3.UP)
	b.block("wood_door", LevelBuilder.at(c + Vector3.UP * 18.5), Vector3(half * 2 - 0.6, 0.24, 0.24))
	b.lamp(c + Vector3.UP * 4.3, 0.0, {"model": "", "energy": 2.6, "reach": 9.0, "color": Color(1.0, 0.74, 0.42), "light_offset": Vector3.ZERO})
	b.block("glow_lamp", LevelBuilder.at(c + Vector3.UP * 4.4), Vector3(0.26, 0.34, 0.26))
	b.block("metal_dark", LevelBuilder.at(c + Vector3.UP * 4.75), Vector3(0.05, 0.6, 0.05))
	for i in 4:
		var a: Vector3 = c + corners[i] * 0.72 - Vector3.UP * 0.0
		b.occlude(c + corners[i] * 0.9 + Vector3.UP * 5.0, c + corners[(i + 1) % 4] * 0.9 + Vector3.UP * 5.0, c + corners[(i + 1) % 4] * 0.9 + Vector3.UP * 15.0, c + corners[i] * 0.9 + Vector3.UP * 15.0)


## The houses that close the map, the church, and the town climbing the hill behind.
func _town_edges(b: LevelBuilder, t: TownBuilder, h: Callable) -> void:
	for s in [-1.0, 1.0]:
		var rect := func(z0: float, z1: float, deep := 10.0) -> Rect2: return Rect2(-32.0 - deep, z0, deep, z1 - z0) if s < 0 else Rect2(32.0, z0, deep, z1 - z0)
		var side := "E" if s < 0 else "W"
		t.house(rect.call(19.0, 28.5), LOW, 3 if s < 0 else 2, side + "S", {"mat": "plaster_aqua" if s < 0 else "plaster_ochre", "shop": side})
		t.house(rect.call(11.5, 19.0), LOW, 2 if s < 0 else 4, side + "S", {"mat": "plaster_white" if s < 0 else "plaster_broken"})
		t.house(rect.call(3.0, 11.5), LOW, 4 if s < 0 else 3, side, {"mat": "plaster_rose" if s < 0 else "plaster_white"})
		t.house(rect.call(-6.0, 3.0), HIGH, 2 if s < 0 else 3, side + "S", {"mat": "plaster_ochre" if s < 0 else "plaster_aqua"})
		t.house(rect.call(-15.0, -6.0), HIGH, 3, side, {"mat": "plaster_broken" if s < 0 else "plaster_rose"})
		t.house(rect.call(-27.0, -15.0), HIGH, 3 if s < 0 else 2, side, {"mat": "plaster_white" if s < 0 else "plaster_ochre"})
		t.house(Rect2(-32, -37, 11, 10) if s < 0 else Rect2(21, -37, 11, 10), HIGH, 2, "S", {"mat": "plaster_rose" if s < 0 else "plaster_white"})
		t.house(Rect2(-21, -36, 10, 9) if s < 0 else Rect2(11, -36, 10, 9), HIGH, 3 if s < 0 else 4, "S" + ("E" if s < 0 else "W"), {"mat": "plaster_ochre" if s < 0 else "plaster_aqua", "shop": "S"})
		# A small house on either side of the tower breaks the long view across the upper town.
		t.house(Rect2(-10.5, -23, 4.5, 5.5) if s < 0 else Rect2(6.0, -23, 4.5, 5.5), HIGH, 2 if s < 0 else 1, "NSEW", {"mat": "plaster_aqua" if s < 0 else "plaster_rose"})
	# The church front.
	var a := Vector3(-11, HIGH, -27)
	var c := Vector3(11, HIGH, -27)
	t.wall("stone_dressed", a, c, 9.0, [{"x": 9.0, "y": 0.35, "w": 4.0, "h": 5.4, "arch": true}, {"x": 3.2, "y": 2.2, "w": 1.5, "h": 4.0, "arch": true}, {"x": 17.3, "y": 2.2, "w": 1.5, "h": 4.0, "arch": true}], "", 0.4, "", 0.9)
	b.face("wood_door", a + Vector3(9.0, 0.35, -0.85), Vector3(4, 0, 0), Vector3(0, 5.4, 0))
	for x in [9.9, 10.9, 11.9]:
		t.trim("wood_door", a, Vector3.RIGHT, x, 0.35, 0.12, 4.6, -0.85, -0.72)
	for x in [3.2, 17.3]:
		b.face("glass_dark", a + Vector3(x, 2.2, -0.8), Vector3(1.5, 0, 0), Vector3(0, 4, 0))
	b._add_poly("stone_dressed", PackedVector3Array([a + Vector3(0, 9, 0), a + Vector3(11, 14.5, 0), c + Vector3(0, 9, 0)]), Vector3.RIGHT, Vector3.UP)
	b.block("stone_dressed", Transform3D(Basis(Vector3.BACK, atan2(5.5, 11.0)), a + Vector3(5.5, 11.85, 0.1)), Vector3(12.6, 0.4, 0.9))
	b.block("stone_dressed", Transform3D(Basis(Vector3.BACK, -atan2(5.5, 11.0)), a + Vector3(16.5, 11.85, 0.1)), Vector3(12.6, 0.4, 0.9))
	for x in [0.0, 6.6, 14.4, 21.0]:
		t.trim("stone_dressed", a, Vector3.RIGHT, x, 0.0, 1.0, 8.6, 0.0, 0.35)
		t.trim("stone_dressed", a, Vector3.RIGHT, x - 0.12, 8.3, 1.24, 0.35, 0.0, 0.47)
		t.trim("stone_dressed", a, Vector3.RIGHT, x - 0.12, 0.0, 1.24, 0.6, 0.0, 0.47)
	t.trim("stone_dressed", a, Vector3.RIGHT, -0.1, 8.65, 22.2, 0.4, 0.0, 0.55)
	# A round window made of spokes.
	var rose := a + Vector3(11, 9.6, 0.06)
	for k in 28:
		var g := k * TAU / 28.0
		var g2 := (k + 1) * TAU / 28.0
		var p := Vector3(cos(g), sin(g), 0)
		var q := Vector3(cos(g2), sin(g2), 0)
		b._add_poly("glass_dark", PackedVector3Array([rose, rose + p * 1.5, rose + q * 1.5]), Vector3.RIGHT, Vector3.UP)
		b._add_poly("stone_dressed", PackedVector3Array([rose + p * 1.45 + Vector3.BACK * 0.08, rose + p * 1.85 + Vector3.BACK * 0.08, rose + q * 1.85 + Vector3.BACK * 0.08, rose + q * 1.45 + Vector3.BACK * 0.08]), Vector3.RIGHT, Vector3.UP)
		if k % 4 == 0:
			b.block("stone_dressed", Transform3D(Basis(Vector3.BACK, g), rose + p * 0.75 + Vector3.BACK * 0.05), Vector3(1.5, 0.09, 0.08))
	b.block("stone_dressed", LevelBuilder.at(Vector3(0, HIGH + 0.09, -26.3)), Vector3(7, 0.18, 1.8), "concrete", "y")
	b.block("stone_dressed", LevelBuilder.at(Vector3(0, HIGH + 0.26, -26.6)), Vector3(6, 0.18, 1.2), "concrete", "y")
	b.solid(LevelBuilder.at(Vector3(0, HIGH + 7, -32)), Vector3(24, 14, 10))
	t.roof(Rect2(-11, -46, 22, 19), HIGH + 9.0, 0.5, "z", "stone_dressed", 0.1)
	for s in [-1.0, 1.0]:
		b.solid(LevelBuilder.at(Vector3(s * 32.3, 14, 0)), Vector3(0.6, 24, 60))
	b.solid(LevelBuilder.at(Vector3(0, 14, -27.3)), Vector3(66, 24, 0.6))
	# Houses up the hill. Nobody gets near, so they are plain.
	var taken := []
	for i in 700:
		if taken.size() > 74:
			break
		var x := b.rng.randf_range(-150.0, 150.0)
		var z := b.rng.randf_range(-130.0, 24.0)
		if (absf(x) < 47.0 and z > -50.0) or _coast(x, z) < 14.0 or b.rng.randf() < Vector2(x, z + 30.0).length() / 190.0:
			continue
		if taken.any(func(q): return Vector2(x, z).distance_to(q) < 11.5):
			continue
		taken.append(Vector2(x, z))
		var w := b.rng.randf_range(7.0, 10.0)
		var d := b.rng.randf_range(6.5, 9.0)
		var y := minf(minf(h.call(x - w * 0.5, z + d * 0.5), h.call(x + w * 0.5, z + d * 0.5)), float(h.call(x, z)))
		var front := "S" + ("E" if x < -20.0 else "W" if x > 20.0 else "")
		b.block("stone_rough", LevelBuilder.at(Vector3(x, y - 1.2, z)), Vector3(w, 2.4, d), "", "yYz")
		t.house(Rect2(x - w * 0.5, z - d * 0.5, w, d), y, b.rng.randi_range(2, 3), front, {"plain": true, "collide": false, "mat": ["plaster_ochre", "plaster_rose", "plaster_white", "plaster_white"][b.rng.randi() % 4]})
	var cards := [[], []]
	var near := []
	for i in 3600:
		var x := b.rng.randf_range(-260.0, 260.0)
		var z := b.rng.randf_range(-260.0, 120.0)
		var up := float(h.call(x, z))
		if (absf(x) < 48.0 and z > -52.0) or _coast(x, z) < 9.0 or up > 70.0 or _noise.get_noise_2d(x * 1.3 + 50, z * 1.3) < 0.03 or taken.any(func(q): return Vector2(x, z).distance_to(q) < 7.5):
			continue
		var s := b.rng.randf_range(0.6, 1.1)
		var xf := Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, up - 0.15, z))
		cards[i % 2].append(xf)
	for k in 2:
		b.scatter("tree_card_%d" % k, cards[k], 700.0, false, false)
	for p in [[-46, -44, 9.0], [-38, -48, 11.0], [-14.5, -44, 12.0], [15.5, -46, 11.5], [36, -46, 10.0], [47, -40, 9.0], [-48, 24, 8.0], [48, 22, 9.0], [50, 4, 10.0], [-50, -2, 11.0], [-56, -28, 10.0], [58, -24, 12.0], [26, -52, 9.5], [-27, -50, 10.5]]:
		t.cypress(Vector3(p[0], h.call(p[0], p[1]) - 0.2, p[1]), p[2], 0.55)


## The market: fountain, stalls, cafe tables, lamps and flags.
func _town_square(b: LevelBuilder, t: TownBuilder) -> void:
	var c := Vector3(0, LOW, 14)
	var ring := func(rad: float, y0: float, y1: float, wide: float, mat: String) -> void:
		for i in 8:
			var a := (i + 0.5) * TAU / 8.0
			var side := 2.0 * (rad) * tan(PI / 8.0)
			b.block(mat, Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a), 0, sin(a)) * (rad - wide * 0.5) + Vector3.UP * (y0 + y1) * 0.5), Vector3(wide, y1 - y0, side), "", "y")
	ring.call(3.2, 0.0, 0.18, 0.7, "stone_dressed")
	ring.call(2.8, 0.18, 0.75, 0.32, "stone_dressed")
	ring.call(2.9, 0.75, 0.87, 0.5, "stone_dressed")
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		b.solid(Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a), 0, sin(a)) * 2.64 + Vector3.UP * 0.43), Vector3(0.5, 0.87, 2.4))
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.6
	disc.bottom_radius = 2.6
	disc.height = 0.02
	disc.radial_segments = 24
	disc.rings = 0
	pool.mesh = disc
	pool.material_override = load("res://assets/materials/water.tres")
	pool.position = c + Vector3.UP * 0.62
	b._add(pool, "Pool")
	b.block("stone_dressed", LevelBuilder.at(c + Vector3.UP * 0.7), Vector3(1.5, 1.4, 1.5), "concrete", "y")
	b.block("stone_dressed", LevelBuilder.at(c + Vector3.UP * 1.46), Vector3(1.8, 0.14, 1.8))
	b.block("stone_dressed", LevelBuilder.at(c + Vector3.UP * 1.9), Vector3(1.1, 0.9, 1.1), "concrete", "y")
	b.block("stone_dressed", LevelBuilder.at(c + Vector3.UP * 2.4), Vector3(1.36, 0.14, 1.36))
	b.piece("horse_statue", LevelBuilder.at(c + Vector3.UP * 2.45, 25.0, 9.0), "")
	b.solid(LevelBuilder.at(c + Vector3.UP * 3.4), Vector3(0.7, 1.8, 1.1), "metal")
	for s in [[-6.6, 9.4, 12.0, 0], [6.4, 9.0, -14.0, 1], [-7.0, 18.6, 168.0, 3], [6.8, 19.0, 190.0, 2], [0.4, 21.6, 180.0, 0]]:
		t.market_stall(Vector3(s[0], LOW, s[1]), s[2], s[3])
	for s in [[-10.4, 12.6, 20.0], [-10.6, 15.6, 70.0], [10.4, 14.6, -30.0], [10.6, 11.8, 60.0]]:
		b.piece("cafe_set", LevelBuilder.at(Vector3(s[0], LOW, s[1]), s[2]), "", false)
		b.solid(LevelBuilder.at(Vector3(s[0], LOW + 0.35, s[1]), s[2]), Vector3(0.7, 0.7, 0.7), "metal")
	for s in [-1.0, 1.0]:
		for z in [6.6, 22.4]:
			b.lamp(Vector3(11.4 * s, LOW, z), 0.0 if z < 10 else 180.0, {"model": "street_lamp", "energy": 3.0, "reach": 12.0, "light_offset": Vector3(0, 3.3, 0), "color": Color(1.0, 0.74, 0.42)})
			b.solid(LevelBuilder.at(Vector3(11.4 * s, LOW + 1.6, z)), Vector3(0.2, 3.2, 0.2), "metal")
	for q in [[Vector3(-13, 8.3, 9), Vector3(13, 8.3, 11)], [Vector3(-13, 8.3, 19), Vector3(13, 8.3, 17.5)], [Vector3(-13, 8.6, 13), Vector3(13, 8.6, 20)]]:
		t.bunting(q[0], q[1], 1.3)
	b.piece("coffee_cart", LevelBuilder.at(Vector3(-3.4, LOW, 7.2), 200.0), "box", false, "metal")


## Cover and life in the streets.
func _town_props(b: LevelBuilder, t: TownBuilder) -> void:
	var put := func(m: String, x: float, z: float, turn := 0.0, lift := 0.0) -> void:
		var y := (HIGH if z < 3.0 else LOW) + lift
		b.piece(m, LevelBuilder.at(Vector3(x, y, z), turn), "box", false, "metal")
	for q in [["wine_barrel", -29.0, 12.0], ["wine_barrel", -28.8, 12.9], ["long_crate", -31.3, 17.8, 4.0], ["long_crate", -30.6, 6.6, 80.0], ["wood_case", -30.6, 6.6, 70.0, 0.47], ["planter_big", -28.6, 16.8, 90.0], ["bench", -31.4, 13.6, 90.0],
			["covered_car", 30.2, 17.6, 4.0], ["wine_barrel", 28.8, 12.2], ["long_crate", 31.2, 6.4, 20.0], ["long_crate", 29.0, 21.4, 60.0], ["planter_big", 28.7, 9.6, 90.0], ["cement_bag", 31.2, 11.2, 20.0],
			["planter_big", -8.6, 4.0, 0.0], ["planter_big", 8.6, 4.0, 0.0], ["bench", -13.0, 3.9, 0.0], ["bench", 13.0, 3.9, 0.0], ["planter_big", -14.4, 4.0, 0.0], ["planter_big", 14.4, 4.0, 0.0],
			["cannon", -8.0, 25.0, 0.0], ["cannon", 8.0, 25.0, 0.0], ["cannon", 21.0, 25.0, 0.0], ["cannon", -20.0, 25.0, 0.0], ["crate", -13.4, 24.6, 14.0], ["crate", -12.0, 25.0, -20.0], ["long_crate", -12.4, 23.6, 80.0], ["crate", 14.2, 24.4, 40.0], ["wine_barrel", 15.4, 25.0], ["wine_barrel", 15.6, 24.0], ["crate", 27.0, 24.4, 10.0], ["crate", -26.6, 23.6, 24.0], ["long_crate", 2.6, 25.3, 88.0],
			["planter_big", -6.4, -5.2, 0.0], ["planter_big", 6.4, -5.2, 0.0], ["bench", -7.6, -8.4, 90.0], ["bench", 7.6, -8.4, -90.0], ["crate", -11.4, -12.4, 20.0], ["crate", 10.8, -13.6, -8.0], ["long_crate", -11.2, -10.8, 80.0], ["wine_barrel", 11.6, -12.2], ["planter_big", -5.6, -14.0, 90.0], ["planter_big", 5.6, -14.0, 90.0],
			["wine_barrel", -30.8, -9.0], ["wine_barrel", -31.0, -8.0], ["crate", -28.2, -18.4, 12.0], ["long_crate", -30.6, -19.6, 70.0], ["coffee_cart", -29.8, -3.0, 80.0], ["crate", 28.6, -17.8, 30.0], ["long_crate", 30.8, -9.2, 10.0], ["planter_big", 30.9, -13.6, 90.0], ["wood_case", 28.4, -5.6, 40.0], ["crate", 29.6, -4.4, 60.0],
			["crate", -14.6, -24.4, 5.0], ["wine_barrel", -13.2, -24.8], ["crate", 14.4, -24.6, 50.0], ["bench", 4.6, -24.6, 180.0], ["bench", -4.6, -24.6, 180.0], ["long_crate", 17.4, -23.6, 85.0], ["planter_big", -9.0, -0.6, 90.0], ["planter_big", 9.0, -0.6, 90.0], ["crate", -13.4, -0.4, 12.0], ["crate", 13.6, 0.4, 33.0]]:
		put.call(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.0, q[4] if q.size() > 4 else 0.0)
		if q[0] == "planter_big":
			var y: float = HIGH if q[2] < 3.0 else LOW
			for k in 7:
				t.sprig(Vector3(q[1] + b.rng.randf_range(-0.2, 0.2), y + 1.15, q[2] + b.rng.randf_range(-0.2, 0.2)), Vector3.RIGHT.rotated(Vector3.UP, k * 0.9), 0.95, 0.9, k % 2 == 0)
	put.call("crate", -12.6, 24.8, 40.0, 1.2)
	for p in [[-28.5, LOW, 7.5], [-15.6, LOW, 7.4], [15.6, LOW, 7.4], [28.5, LOW, 20.6], [-15.4, LOW, 20.6], [-13.5, HIGH, -8.4], [-20.8, HIGH, -8.4], [-18.0, HIGH, -8.4], [13.4, HIGH, -8.5], [-4.5, HIGH, -3.6], [4.5, HIGH, -3.6], [-22.5, HIGH, -3.5], [22.5, HIGH, -3.5], [-3.4, HIGH, -25.0], [3.4, HIGH, -25.0]]:
		t.pot(Vector3(p[0], p[1], p[2]))
	for p in [[-24.0, HIGH, -3.8, 0.0], [24.0, HIGH, -3.8, 0.0], [-12.0, HIGH, -6.0, 0.0], [12.0, HIGH, -6.0, 0.0], [-12.0, HIGH, -25.8, 0.0], [12.0, HIGH, -25.8, 0.0], [-24.0, LOW, 24.8, 0.0], [24.0, LOW, 24.8, 0.0]]:
		b.lamp(Vector3(p[0], p[1], p[2]), p[3], {"model": "street_lamp", "energy": 3.0, "reach": 12.0, "light_offset": Vector3(0, 3.3, 0), "color": Color(1.0, 0.74, 0.42)})
		b.solid(LevelBuilder.at(Vector3(p[0], p[1] + 1.6, p[2])), Vector3(0.2, 3.2, 0.2), "metal")
	# Washing and flags over the side streets.
	for q in [[Vector3(-32, LOW + 5.4, 10.6), Vector3(-28, LOW + 5.2, 10.2)], [Vector3(32, LOW + 5.6, 13.4), Vector3(28, LOW + 5.4, 13.0)], [Vector3(-32, HIGH + 5.6, -12.0), Vector3(-26, HIGH + 5.4, -12.4)], [Vector3(-32, HIGH + 6.0, -18.0), Vector3(-26, HIGH + 5.6, -17.6)]]:
		t.washing(q[0], q[1])
	for q in [[Vector3(-32, LOW + 5.6, 18.4), Vector3(-28, LOW + 5.4, 18.0)], [Vector3(-14, HIGH + 6.0, -10), Vector3(-3.2, HIGH + 7.0, -12)], [Vector3(3.2, HIGH + 7.0, -12), Vector3(32, HIGH + 6.0, -7)], [Vector3(-10.5, HIGH + 5.0, -20), Vector3(-3.2, HIGH + 7.0, -15)]]:
		t.bunting(q[0], q[1], 0.7)
	t.boat(Transform3D(Basis(Vector3.UP, 1.45), Vector3(-9, LAKE_Y + 0.02, 31.2)), "wood_blue")
	t.boat(Transform3D(Basis(Vector3.UP, 1.70), Vector3(5, LAKE_Y + 0.02, 31.0)), "paint_red")
	t.boat(Transform3D(Basis(Vector3.UP, -1.3), Vector3(19, LAKE_Y + 0.02, 31.4)), "wood_green")
	t.boat(Transform3D(Basis(Vector3.UP, 0.6), Vector3(-26, LAKE_Y + 0.02, 37.0)), "paint_yellow")
	t.boat(Transform3D(Basis(Vector3.UP, 2.6), Vector3(12, LAKE_Y + 0.02, 44.0)), "wood_blue")


# ------------------------------------------------------------------------------- arena: Long Quay

const PORT_SEA := -1.9


## A paved quay on a flat shore: deep water to the north, low hills behind and to the sides.
func _port_ground(x: float, z: float) -> float:
	if z < -21.0 and absf(x) < 74.0:
		return -8.0
	var land := z + 24.0 + _noise.get_noise_2d(x * 0.7, 40.0) * 12.0 - pow(maxf(absf(x) - 74.0, 0.0), 1.1) * 0.12
	if land < 0.0:
		return maxf(PORT_SEA + land * 0.3, -8.0)
	var out := maxf(absf(x) - 72.0, z - 52.0)
	var y := lerpf(PORT_SEA, -0.35, smoothstep(0.0, 6.0, land))
	var d := Vector2(x, z).length()
	return y + (valley_end(out, 0.10) + _noise.get_noise_2d(x, z) * 2.0 * smoothstep(0.0, 25.0, out) + _range(x + 1400.0, z) * smoothstep(120.0, 480.0, d) * 0.8) * smoothstep(0.0, 40.0, land)


func _arena_port() -> void:
	var b := LevelBuilder.new("arena_port")
	b.mix = {"crate": ["cargo", "cargo", "cargo_tarp"]}
	b.snowy = false
	b.chunk = 16.0
	b.ground = "terrain_grass"
	var t := TownBuilder.new(b)
	var q := PortBuilder.new(b, t)
	var r := b.root
	_dusk(r)
	r.sun_angles = Vector3(-38, 40, 0)
	r.beds = []
	r.track = "tension"
	r.snowfall = 0.0
	r.dust = 0.0
	r.gulls = 1.0
	r.works = 1.0
	r.grounds = Rect2(-40, -30, 80, 66)
	r.water_y = PORT_SEA
	r.sky_turn = 0.9
	r.ambient_scale = 0.9
	r.grass_material = Kit.material("tuft")
	r.ground_material = Kit.material("terrain_grass")
	var h := func(x: float, z: float) -> float: return _port_ground(x, z)
	var bare := func(x: float, z: float) -> float: return pad(x, z, Rect2(-74, -24, 148, 78), 10.0)
	b.terrain(Rect2(-112, -112, 224, 224), 8.0, h, bare, false)
	b.terrain(Rect2(-480, -480, 960, 960), 12.0, h, bare, false, Rect2(-108, -108, 216, 216), 0.6)
	var sheets: Array[Mesh] = [b._save_res(b.water_mesh(Rect2(-90, -80, 180, 60), 2.0, PORT_SEA, h), "sea_near"), b._save_res(b.water_mesh(Rect2(-480, -480, 960, 480), 12.0, PORT_SEA, h, Rect2(-90, -80, 180, 60)), "sea_mid"), b._save_res(b.water_mesh(Rect2(-2400, -2280, 4800, 1800), 150.0, PORT_SEA, h), "sea_far")]
	b.place(LakeWater.new(), LevelBuilder.at(Vector3(0, PORT_SEA, 0)), {"meshes": sheets, "area": Rect2(-90, -80, 180, 58)}, "Sea")
	# The paved ground, the drop to the water with its fenders, and the rails the crane runs on.
	b.face("concrete", Vector3(-72, 0, 52), Vector3(144, 0, 0), Vector3(0, 0, -74))
	b.solid(LevelBuilder.at(Vector3(0, -0.6, 15)), Vector3(144, 1.2, 74))
	b.face("concrete", Vector3(72, -8, -22), Vector3(-144, 0, 0), Vector3(0, 8, 0))
	b.block("paint_yellow", LevelBuilder.at(Vector3(0, 0.12, -21.7)), Vector3(72, 0.24, 0.3), "concrete", "y")
	for z: float in [-19.5, -8.5]:
		b.block("metal_dark", LevelBuilder.at(Vector3(0, 0.01, z)), Vector3(72, 0.02, 0.32), "", "y")
		b.block("metal_bare", LevelBuilder.at(Vector3(0, 0.022, z)), Vector3(72, 0.024, 0.08), "", "y")
	for i in 11:
		b.piece("tyre", Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3.ONE * 1.3), Vector3(-30 + i * 6.0, -0.9, -22.15)), "")
		q.bollard(Vector3(-30 + i * 6.0 + 2.0, 0, -21.1))
	q.crane(Vector3.ZERO, -19.5, -8.5)
	for x: float in [-7.0, 7.0]:
		b.lamp(Vector3(x, 4.6, -8.08), 0.0, {"model": "wall_light", "energy": 3.4, "reach": 13.0, "color": Color(1.0, 0.82, 0.55)})
		b.lamp(Vector3(x, 4.6, -19.08), 0.0, {"model": "wall_light", "energy": 3.4, "reach": 13.0, "color": Color(1.0, 0.82, 0.55)})
	q.ship(-24.6, PORT_SEA)
	# The way over the top: three containers joined by gangways, with steps at both ends. The middle one is a tunnel.
	var top := PortBuilder.H
	q.container(Vector3(0, 0, -3.5), 0.0, 0, true)
	for s: float in [-1.0, 1.0]:
		var turn := 0.0 if s > 0 else 180.0
		q.container(Vector3(9.5 * s, 0, -3.5), turn, 1 if s > 0 else 2)
		q.gangway(Vector3(3.03 * s, top, -3.5), Vector3(6.47 * s, top, -3.5), 2.2)
		q.steps(Vector3(16.7 * s, 0, -3.5), Vector3(-s, 0, 0), 4.15, top, 2.2)
		q.stack(Vector3(7.0 * s, 0, 4.6), 90.0 * s, 2, 3 if s > 0 else 4)
		q.stack(Vector3(15.5 * s, 0, 4.2), 90.0 * s, 2, 4 if s > 0 else 0, false, true)
		q.stack(Vector3(21.5 * s, 0, -8.6), 90.0 * s, 2, 0 if s > 0 else 5)
		q.container(Vector3(14.6 * s, 0, -11.4), turn, 5 if s > 0 else 3)
		q.container(Vector3(22.6 * s, 0, 3.4), turn, 2 if s > 0 else 1)
		q.stack(Vector3(20.5 * s, 0, 14.0), turn, 2, 1 if s > 0 else 5)
		q.stack(Vector3(27.6 * s, 0, 10.4), 90.0 * s, 3, 3 if s > 0 else 2)
		q.container(Vector3(27.6 * s, 0, -3.8), 90.0 * s, 4 if s > 0 else 0, true)
		var put := func(model: String, x: float, z: float, yaw := 0.0, up := 0.0) -> void:
			b.piece(model, LevelBuilder.at(Vector3(x * s, up, z), yaw * s + (0.0 if s > 0 else 180.0)), "box", false, "wood" if model in ["crate", "wood_case", "long_crate"] else "metal")
		for c: Array in [["crate", 3.6, 1.6, 12.0], ["crate", 11.4, 0.6, -20.0], ["crate", 12.0, -16.0, 8.0], ["crate", 19.0, 8.6, 30.0], ["crate", 30.4, 2.6, 5.0], ["crate", 4.6, -13.4, 40.0],
				["barrier", 17.4, -17.4, 80.0], ["barrier", 24.4, -15.6, 20.0], ["barrier_tall", 26.0, 6.0, 85.0], ["barrier", 1.6, -17.0, 5.0], ["wood_case", 13.6, -16.4, 60.0], ["wood_case", 24.6, 17.4, 15.0], ["ammo_case", 11.2, 2.0, 40.0],
				["generator", 18.6, -13.8, 90.0], ["compressor", 30.8, -13.6, 0.0], ["hand_truck", 10.6, 8.6, 200.0], ["barrel", 25.0, -11.4, 0.0], ["barrel", 25.6, -10.8, 40.0], ["tyre", 31.0, 6.4, 0.0], ["cart", 13.0, 18.4, 90.0],
				["cement_bag", 17.0, 10.6, 20.0], ["gas_tank", 11.6, 14.6, 0.0], ["cart", 8.6, -16.8, 10.0], ["covered_car", 29.8, 17.6, 8.0], ["tool_chest", 12.8, -6.2, 180.0]]:
			put.call(c[0], c[1], c[2], c[3])
		put.call("wood_case", 12.0, -16.0, 20.0, 1.17)
		b.solid(LevelBuilder.at(Vector3(32.9 * s, 9, 0)), Vector3(0.4, 18, 46), "metal")
		# Both sides are closed by more of the same.
		for i in 7:
			q.stack(Vector3(34.4 * s, 0, -18.4 + i * 6.3), 90.0 * s, [3, 2, 4, 3, 4, 2, 3][i], i + (0 if s > 0 else 3), true)
		for i in 5:
			q.stack(Vector3(37.6 * s, 0, -17.0 + i * 7.4), 90.0 * s, [4, 3, 5, 4, 3][i], i * 2 + 1, true)
		b.flood(Vector3(31.6 * s, 0, -19.6), 135.0 if s < 0 else -135.0, {"energy": 22.0, "reach": 38.0})
		b.flood(Vector3(31.6 * s, 0, 20.2), 50.0 if s < 0 else -50.0, {"energy": 20.0, "reach": 36.0, "color": Color(0.80, 0.89, 1.0)})
		for p: Array in [[31, -17.5], [28.5, -19.0], [31, -9.6], [31, -3.0], [24.6, -1.0], [31.2, 13.6], [26.4, 20.0], [18.0, 20.0], [24.0, 7.6], [22.6, -18.4]]:
			var at := Vector3(p[0] * s, 0.1, p[1])
			r.spawns.append(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z)), at))
	_port_store(b, t)
	# Woods on the hills behind, as pictures: nobody gets near them.
	var woods := [[], []]
	for i in 5200:
		var a := b.rng.randf() * TAU
		var d := b.rng.randf_range(84.0, 330.0)
		var x := cos(a) * d
		var z := sin(a) * d
		var up := float(h.call(x, z))
		if up < 1.0 or up > 70.0 or _noise.get_noise_2d(x * 0.8 + 50, z * 0.8) < -0.05 or b.rng.randf() < up / 95.0:
			continue
		woods[i % 2].append(LevelBuilder.at(Vector3(x, up - 0.2, z), b.rng.randf() * 360.0, b.rng.randf_range(0.9, 1.7)))
	for k in 2:
		b.scatter("tree_card_%d" % k, woods[k], 600.0, false, false)
	b.solid(LevelBuilder.at(Vector3(0, 9, -21.7)), Vector3(68, 18, 0.4), "metal")
	b.solid(LevelBuilder.at(Vector3(0, 9, 22.4)), Vector3(68, 18, 0.4), "metal")
	for i in 18:
		if absf(-34.0 + i * 4.0) > 12.5:
			b.piece("fence", LevelBuilder.at(Vector3(-34.0 + i * 4.0, 0, 22.2)), "")
	for z: float in [-15.2, 8.9]:
		for s: float in [-1.0, 1.0]:
			b.stripe(Vector3(16.0 * s, 0.0, z), Vector2(20.0, 0.12))
	r.spawn = r.spawns[0]
	r.supplies = [Vector3(0, 0, 5.5), Vector3(0, top, -3.5), Vector3(-20.0, 0, -15.6), Vector3(20.0, 0, -15.6), Vector3(0, 0, 16.4)]
	r.probes = [AABB(Vector3(-11.6, 0, 11), Vector3(23.2, 5, 10.6))]
	b.finish(get_tree(), AABB(Vector3(-33, -1, -22), Vector3(66, 8, 45)))


## The brick store at the back of the quay, open on three sides, and the sheds behind the fence.
func _port_store(b: LevelBuilder, t: TownBuilder) -> void:
	var tall := 5.2
	var gate := func(x: float) -> Dictionary: return {"x": x, "y": 0.0, "w": 3.6, "h": 3.4}
	var light := func(x: float) -> Dictionary: return {"x": x, "y": 1.9, "w": 1.8, "h": 1.6}
	t.wall("brick_red", Vector3(12, 0, 11), Vector3(-12, 0, 11), tall, [gate.call(4.0), light.call(9.2), light.call(13.0), gate.call(16.4)], "brick_red", 0.36, "concrete")
	for s: float in [-1.0, 1.0]:
		var a := Vector3(12.0 * s, 0, 11.0 if s < 0 else 21.6)
		var c := Vector3(12.0 * s, 0, 21.6 if s < 0 else 11.0)
		t.wall("brick_red", a, c, tall, [{"x": 4.0, "y": 0.0, "w": 2.6, "h": 2.7}], "brick_red", 0.36, "concrete")
	t.wall("brick_red", Vector3(-12, 0, 21.6), Vector3(12, 0, 21.6), tall, [], "brick_red", 0.36, "concrete")
	b.face("planks_raw", Vector3(-12, tall, 11), Vector3(24, 0, 0), Vector3(0, 0, 10.6))
	t.tiles = "roof_slate"
	t.roof(Rect2(-12.4, 10.6, 24.8, 11.4), tall, 0.30, "x", "brick_red", 0.6)
	for x: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		b.block("timber_dark", LevelBuilder.at(Vector3(x, tall - 0.18, 16.3)), Vector3(0.24, 0.36, 10.2), "", "Y")
	for x: float in [-4.0, 4.0]:
		b.block("metal_dark", LevelBuilder.at(Vector3(x, tall * 0.5 - 0.18, 16.3)), Vector3(0.22, tall - 0.36, 0.22), "metal", "yY")
	for x: float in [-6.0, 6.0]:
		b.tube(Vector3(x, tall - 0.55, 16.3), 90.0, {"color": Color(1.0, 0.84, 0.6), "energy": 3.6, "reach": 12.0})
		b.lamp(Vector3(x, 3.95, 10.98), 180.0, {"model": "wall_light", "energy": 2.6, "reach": 9.0, "color": Color(1.0, 0.8, 0.5)})
	for q: Array in [["crate", -1.4, 13.6, 10.0], ["crate", 1.2, 19.4, -6.0], ["wood_case", -8.6, 19.8, 8.0], ["wood_case", 8.4, 20.0, 90.0], ["rack", -10.9, 13.2, 90.0], ["rack", 10.9, 13.0, -90.0], ["tool_chest", -6.0, 20.8, 180.0], ["rack", -3.6, 20.9, 180.0], ["rack", 5.6, 20.9, 180.0], ["long_crate", 7.0, 15.0, 70.0], ["long_crate", -7.4, 16.0, 100.0], ["wine_barrel", 10.6, 20.4, 0.0], ["extinguisher", -11.4, 15.0, 90.0]]:
		b.piece(q[0], LevelBuilder.at(Vector3(q[1], 0, q[2]), q[3]), "box", false, "wood")
	# Behind the fence: two more stores, and stacks waiting for the next ship.
	for s: float in [-1.0, 1.0]:
		var x := 27.0 * s
		var holes := []
		for i in 5:
			holes.append({"x": 2.0 + i * 5.2, "y": 2.2, "w": 2.2, "h": 1.9})
		t.wall("brick_red", Vector3(x + 14, 0, 31), Vector3(x - 14, 0, 31), 6.4, holes)
		for g: Dictionary in holes:
			b.face("glass_dark", Vector3(x + 14 - g.x, 2.2, 31.22), Vector3(-2.2, 0, 0), Vector3(0, 1.9, 0))
		t.wall("brick_red", Vector3(x - 14, 0, 31), Vector3(x - 14, 0, 45), 6.4)
		t.wall("brick_red", Vector3(x + 14, 0, 45), Vector3(x + 14, 0, 31), 6.4)
		t.roof(Rect2(x - 14.4, 30.6, 28.8, 14.8), 6.4, 0.34, "x", "brick_red", 0.6)
