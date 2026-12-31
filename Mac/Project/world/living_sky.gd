class_name LivingSky
extends Node3D
## Draws what world/climate.gd says: sun, moon, clouds, fog, rain, snow, wind, lightning, wet ground, water
## and the sounds that go with them. It follows the match clock, so everyone in a match sees the same.

const REPAINT := 0.75  # seconds between changes to the sky's colours, which also refresh its reflection
const ROWS := 0.5  # metres per cell of the roof map

var plan: Dictionary = Climate.plan({})
var state: Dictionary = {}
var clock := 0.0
## Where the host says the clock is. Set from every snapshot; the clock eases towards it.
var target := -1.0
var level: Level
var under := 0.0
var _sky: ShaderMaterial
var _painted := -100.0
var _drift := Vector2.ZERO
var _blown := 0.0
var _rain: MeshInstance3D
var _splash: MeshInstance3D
var _snow: MeshInstance3D
var _dust: MeshInstance3D
var _leaves: MeshInstance3D
var _birds: MeshInstance3D
var _shafts: ShaderMaterial
var _panes: ShaderMaterial
var _window_lights: Array[Light3D] = []
var _water: Array[ShaderMaterial] = []
var _rings := PackedVector4Array()
var _ring := 0
var _waders: Dictionary = {}
var _struck := -1
var _cover: ImageTexture
var _lamps_on := false
var _probe_wait := 40.0
var _smooth := false


func _init(l: Level, p: Dictionary) -> void:
	level = l
	plan = Climate.plan(p)
	name = "LivingSky"


func _ready() -> void:
	_rings.resize(8)
	if not level.indoor:
		_sky = ShaderMaterial.new()
		_sky.shader = load("res://assets/shaders/sky_live.gdshader")
		_sky.set_shader_parameter("noise_tex", load("res://assets/textures/macro_noise.png"))
		level.env.sky.sky_material = _sky
		# Shade takes its colour from the part of the sky it faces: blue from above, warm towards the sun.
		level.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		level.env.ambient_light_sky_contribution = 0.22
		_rain = _cards(4200, "air", {"kind": 0, "box": Vector3(26, 16, 26), "opacity": 0.55})
		_splash = _cards(700, "splash", {})
		_dust = _cards(700, "air", {"kind": 2, "box": Vector3(16, 9, 16), "opacity": 0.55})
		if level.cold > 0.0:
			_snow = _cards(3600, "air", {"kind": 1, "box": Vector3(30, 16, 30), "opacity": 0.85})
		if level.leaves > 0.0:
			_leaves = _cards(160, "air", {"kind": 3, "box": Vector3(30, 11, 30), "opacity": 1.0})
			_birds = _flock()
		_map_roofs.call_deferred()
	_make_windows()
	for w in get_tree().get_nodes_in_group("water"):
		if w.has_method("surface"):
			_water.append(w.surface())
	Events.settings_changed.connect(_quality)
	_quality()
	step(0.0)


## Many small cards in one mesh. Each has four random numbers that its shader turns into a path.
func _cards(n: int, shader: String, values: Dictionary) -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = n
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i in n:
		var q := [r.randf(), r.randf(), r.randf(), float(i) / n]
		for k in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3.ZERO)
			uv.append(k)
			c.append_array(PackedFloat32Array(q))
		idx.append_array(PackedInt32Array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3]))
	return _mesh(v, uv, c, idx, shader, values)


func _mesh(v: PackedVector3Array, uv: PackedVector2Array, c: PackedFloat32Array, idx: PackedInt32Array, shader: String, values: Dictionary) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k in values:
		m.set_shader_parameter(k, values[k])
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -600, Vector3.ONE * 1200)
	mi.ignore_occlusion_culling = true
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


func _flock() -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i in 26:
		var q := PackedFloat32Array([r.randf(), r.randf(), r.randf(), r.randf()])
		for k in [Vector3(0, 0, 0.22), Vector3(0, 0, -0.18), Vector3(0.55, 0, -0.10), Vector3(-0.55, 0, -0.10)]:
			v.append(k)
			uv.append(Vector2.ZERO)
			c.append_array(q)
		idx.append_array(PackedInt32Array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 3, i * 4 + 1]))
	return _mesh(v, uv, c, idx, "birds", {})


## Looks straight down on the map once and writes down the highest solid thing in each cell, so rain, snow
## and wet floors stop at a roof on every renderer.
func _map_roofs() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var g := level.grounds
	var nx := int(g.size.x / ROWS)
	var nz := int(g.size.y / ROWS)
	var data := PackedFloat32Array()
	data.resize(nx * nz)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	for z in nz:
		for x in nx:
			var p := Vector3(g.position.x + (x + 0.5) * ROWS, 9.5, g.position.y + (z + 0.5) * ROWS)
			q.from = p
			q.to = p + Vector3.DOWN * 30.0
			var h := space.intersect_ray(q)
			data[z * nx + x] = h.position.y if h else -1000.0
	_cover = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, data.to_byte_array()))
	RenderingServer.global_shader_parameter_set("cover_map", _cover.get_rid())
	RenderingServer.global_shader_parameter_set("cover_box", Vector4(g.position.x, g.position.y, 1.0 / g.size.x, 1.0 / g.size.y))


## Sheets of light behind every window. Indoor maps also get a pane that glows with the sky outside.
func _make_windows() -> void:
	if level.windows.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := Vector2(lerpf(-0.42, 0.42, i / 3.0), -0.5) if i < 4 else Vector2(-0.5, lerpf(-0.22, 0.26, i - 4.0))
		var b := Vector2(a.x, 0.5) if i < 4 else Vector2(0.5, a.y)
		for k in [[a, 0.0, 0.0], [b, 1.0, 0.0], [b, 1.0, 1.0], [a, 0.0, 0.0], [b, 1.0, 1.0], [a, 0.0, 1.0]]:
			st.set_color(Color(k[2], 0, 0))
			st.set_uv(Vector2(k[1], k[2]))
			st.set_normal(Vector3(1, 0, 0) if i < 4 else Vector3(0, 1, 0))
			st.add_vertex(Vector3(k[0].x, k[0].y, 0.0))
	var mesh := st.commit()
	_shafts = ShaderMaterial.new()
	_shafts.shader = load("res://assets/shaders/sun_shaft.gdshader")
	_shafts.set_shader_parameter("noise_tex", load("res://assets/textures/macro_noise.png"))
	if level.indoor:
		_panes = ShaderMaterial.new()
		_panes.shader = load("res://assets/shaders/outside.gdshader")
		_panes.set_shader_parameter("valley", load("res://assets/textures/outside_valley.webp"))
		_panes.set_shader_parameter("noise_tex", load("res://assets/textures/macro_noise.png"))
	for w: Array in level.windows:
		var xf: Transform3D = w[0]
		var size: Vector2 = w[1]
		var s := MeshInstance3D.new()
		s.mesh = mesh
		s.material_override = _shafts
		s.transform = xf * Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), Vector3.ZERO)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.custom_aabb = AABB(Vector3(-5, -6, -8), Vector3(10, 12, 16))
		s.visibility_range_end = 45.0
		s.add_to_group("shaft")
		add_child(s)
		if level.indoor:
			var pane := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = size
			pane.mesh = quad
			pane.material_override = _panes
			pane.transform = xf.translated_local(Vector3(0, 0, 0.02))
			add_child(pane)
			for bar in 4:
				var b := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.07, size.y + 0.1, 0.09) if bar < 3 else Vector3(size.x + 0.14, 0.07, 0.09)
				b.mesh = box
				b.material_override = Kit.material("metal_dark")
				b.transform = xf.translated_local(Vector3((bar - 1) * size.x * 0.5 if bar < 3 else 0.0, 0, 0.04))
				add_child(b)
			var l := OmniLight3D.new()
			l.omni_range = 9.0
			l.omni_attenuation = 1.1
			l.position = (xf * Vector3(0, -0.4, 1.3))
			l.light_specular = 0.3
			l.distance_fade_enabled = true
			l.distance_fade_begin = 40.0
			add_child(l)
			_window_lights.append(l)


func _quality() -> void:
	var q: Dictionary = Settings.active
	if _sky:
		_sky.set_shader_parameter("steps", q.clouds)
	for m in _water:
		m.shader = load("res://assets/shaders/%s.gdshader" % ("water_fine" if q.water >= 1 else "water"))
	for s in get_tree().get_nodes_in_group("shaft"):
		s.visible = q.shafts
	for g in get_tree().get_nodes_in_group("grass"):
		g.visible = q.grass > 0.01
	if level.grass_material:
		level.grass_material.set_shader_parameter("share", q.grass)


func _process(delta: float) -> void:
	step(delta)


## The match clock from the host. Small errors are eased away; a big one, after joining, is jumped.
func follow(t: float) -> void:
	target = t


func step(delta: float) -> void:
	clock += delta
	if target >= 0.0:
		target += delta
		clock = target if absf(target - clock) > 1.5 else lerpf(clock, target, clampf(delta * 0.8, 0.0, 1.0))
	state = Climate.at(plan, clock, level.sky_turn)
	var s := state
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	# Wind turns slowly and comes in gusts. All of it follows the clock, never this device's frame rate.
	var bearing: float = 0.45 + 0.35 * sin(clock * 0.013 + plan.seed % 7)
	var blow := Vector2(cos(bearing), sin(bearing))
	_blown = clock * (0.55 + s.wind * 0.35)
	_drift = blow * clock * 0.00075
	RenderingServer.global_shader_parameter_set("wind", Vector4(blow.x, blow.y, s.wind, _blown))
	var strike := Climate.strike_at(plan, clock)
	var flash := Climate.flash(strike.ago) if strike else 0.0
	if strike and strike.slot != _struck:
		_struck = strike.slot
		if strike.ago < 1.0:
			_thunder(strike)
	if _shafts:
		_shafts.set_shader_parameter("clock", clock)
	var by_day: bool = s.sun_dir.y > -0.10
	var key: Vector3 = s.sun_dir if by_day else s.moon_dir
	var key_color: Color = s.sun if by_day else Color(0.66, 0.77, 1.0)
	var key_power: float = s.power if by_day else s.moon * 0.52
	key_power *= smoothstep(-0.02, 0.05, key.y)
	if _shafts:
		_shafts.set_shader_parameter("sun_dir", key)
		_shafts.set_shader_parameter("color", key_color)
		_shafts.set_shader_parameter("strength", key_power * ((0.09 if level.indoor else 0.17) if by_day else 0.30) * (1.0 + s.mist * 0.5 + s.dawn * 0.6))
	if level.indoor and level.env.volumetric_fog_emission_energy > 0.05:
		# Deeper shade between the lamps, and lamps that look warm against it.
		level.env.volumetric_fog_emission_energy = 0.05
		level.env.ambient_light_color = level.ambient_color.lerp(Color(0.50, 0.50, 0.54), 0.6)
		level.env.ambient_light_energy *= 0.72
		level.env.tonemap_agx_contrast = 1.25 if Settings.hardware.get("method", "") == "gl_compatibility" else 1.7
	if level.indoor:
		_indoors(s, flash)
		_sounds(s, delta)
		return
	_paint(s, key, key_color, key_power, flash, strike)
	_fall(s, eye, blow, delta)
	_waters(s, eye, delta)
	_sounds(s, delta)
	_lamps(s)
	_probe_wait -= delta
	if _probe_wait <= 0.0:
		# Rooms with a view are photographed again now and then, as the light outside changes.
		_probe_wait = 40.0
		for p: ReflectionProbe in get_tree().get_nodes_in_group("probe"):
			p.position.y += 0.002 if fmod(p.position.y, 0.004) < 0.002 else -0.002


func _paint(s: Dictionary, key: Vector3, key_color: Color, key_power: float, flash: float, strike: Dictionary) -> void:
	var env := level.env
	var gl: bool = Settings.hardware.get("method", "") == "gl_compatibility"
	var bolt := Vector3(cos(strike.bearing), 0.25, sin(strike.bearing)).normalized() if strike else Vector3.UP
	RenderingServer.global_shader_parameter_set("sky_sun", Vector4(s.sun_dir.x, s.sun_dir.y, s.sun_dir.z, 0.0))
	RenderingServer.global_shader_parameter_set("sky_moon", Vector4(s.moon_dir.x, s.moon_dir.y, s.moon_dir.z, 0.0))
	RenderingServer.global_shader_parameter_set("sky_flash", Vector4(bolt.x, bolt.y, bolt.z, flash))
	RenderingServer.global_shader_parameter_set("sky_drift", Vector4(_drift.x, _drift.y, clock, 0.0))
	if absf(clock - _painted) > REPAINT:
		_painted = clock
		for k in [["zenith", s.zenith], ["horizon", s.horizon], ["glow", s.glow], ["glow_k", s.glow_k], ["sun_color", s.sun], ["sun_power", s.power], ["moon", s.moon], ["stars", s.stars], ["cover", s.cover], ["grey", s.grey], ["energy", 1.35], ["haze", smoothstep(0.004, 0.013, s.haze) * 0.97], ["haze_color", s.fog]]:
			_sky.set_shader_parameter(k[0], k[1])
	var sun := level._sun
	if key_power > 0.001:
		sun.basis = Basis.looking_at(-key, Vector3.UP if absf(key.y) < 0.98 else Vector3.RIGHT)
	sun.light_color = key_color
	sun.light_energy = key_power
	sun.visible = key_power > 0.004
	# Low sun and thin cloud both soften shadows.
	# A sun with a size makes shadows softer the further they fall, but it costs time and leaves speckles on rough
	# ground. Without it every edge is equally soft.
	var veil := smoothstep(0.3, 0.9, s.cover)
	sun.light_angular_distance = lerpf(0.6, 2.4, veil) if Settings.active.sun_disc else 0.0
	sun.shadow_blur = 1.4 if Settings.active.sun_disc else lerpf(1.2, 2.6, veil)
	sun.light_volumetric_fog_energy = 0.22 + s.dawn * 0.30 + s.mist * 0.2
	env.ambient_light_color = s.ambient.lerp(Color(0.78, 0.86, 1.0), flash * 0.7)
	env.ambient_light_energy = s.lift * level.ambient_scale * (1.0 + flash * 2.6) * (1.15 if Settings.hardware.get("method", "") != "forward_plus" else 1.0)
	env.fog_light_color = s.fog.lerp(Color(0.6, 0.68, 0.85), flash * 0.4)
	# Volumetric fog takes over part of the plain fog, never adds to it, so every device sees equally far.
	var deep: float = 0.6 if env.volumetric_fog_enabled else 0.0
	env.fog_density = s.haze * (1.0 - deep)
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.18 * (1.0 - s.grey)
	env.fog_aerial_perspective = 0.55 * (1.0 - smoothstep(0.003, 0.010, s.haze))
	env.fog_height = level.fog_height
	env.fog_height_density = 0.05 * s.dawn + 0.03 * s.mist
	env.volumetric_fog_density = s.haze * deep
	env.volumetric_fog_emission = s.fog
	env.volumetric_fog_emission_energy = 0.05
	# A sun on the horizon already colours everything, so the picture needs no more push then.
	var low: float = 1.0 - smoothstep(0.03, 0.14, absf(s.sun_dir.y - 0.02))
	env.adjustment_saturation = 1.24 - s.grey * 0.18 - maxf(s.night * 0.30, low * 0.26)
	env.tonemap_exposure = level.exposure * s.expose * Settings.data.graphics.brightness * (0.62 if gl else 1.0)
	if Settings.active.ssr and not Settings.active.ssr_dry and not level.indoor and Settings.hardware.get("method", "") == "forward_plus":
		var wet: float = s.wet * (1.0 - level.cold)
		if env.ssr_enabled != (wet > (0.03 if env.ssr_enabled else 0.08)):
			env.ssr_enabled = not env.ssr_enabled
	RenderingServer.global_shader_parameter_set("cloud_now", Vector4(_drift.x, _drift.y, 1.0 - s.cover, 0.42 * smoothstep(0.1, 0.4, s.cover) * (1.0 - smoothstep(0.8, 0.98, s.cover)) * clampf(key_power * 0.5, 0.0, 1.0) if Settings.active.surface >= 1 else 0.0))
	RenderingServer.global_shader_parameter_set("rain_now", Vector4(s.rain * (1.0 - level.cold), smoothstep(0.35, 1.0, s.wet) * (1.0 - level.cold), maxf(clock, 0.001), s.wet * (1.0 - level.cold * 0.75)))


func _fall(s: Dictionary, _eye: Vector3, blow: Vector2, delta: float) -> void:
	var lit: Color = (s.fog as Color).lerp(Color.WHITE, 0.30) * lerpf(1.0, 1.5, s.night)
	var share := clampf(Settings.active.particles, 0.0, 1.0)
	var rain: float = s.rain * (1.0 - level.cold)
	var fall := Vector3(blow.x * s.wind * 5.0, -13.0, blow.y * s.wind * 5.0)
	_rain.visible = rain > 0.01
	_splash.visible = rain > 0.01
	if _rain.visible:
		# Fewer drops on weak devices are drawn a little stronger, so rain hides the same for everyone.
		_give(_rain, {"amount": rain * share, "fall": fall, "travel": fall * clock, "color": lit, "clock": clock, "opacity": 0.55 * lerpf(1.5, 1.0, share)})
		_give(_splash, {"amount": rain * share, "color": lit, "clock": clock, "water_y": level.water_y})
	if _snow:
		var thick := clampf(level.snowfall * 0.35 + s.rain * 0.95, 0.0, 1.0)
		var way := Vector3(blow.x * (0.6 + s.wind * 5.0), -1.5 - s.rain * 0.8, blow.y * (0.6 + s.wind * 5.0))
		_give(_snow, {"amount": thick * share, "travel": way * clock, "color": lit * 1.25, "clock": clock})
	_dust.visible = rain < 0.05 and s.mist < 0.6 and share > 0.4
	_give(_dust, {"travel": Vector3(blow.x, 0.0, blow.y) * clock * (0.15 + s.wind * 0.8), "color": lit, "sun_color": s.sun * clampf(s.power, 0.0, 1.6), "sun_dir": s.sun_dir, "clock": clock, "amount": share})
	if _leaves:
		_give(_leaves, {"amount": level.leaves * (0.12 + s.wind * 0.88), "travel": Vector3(blow.x * (0.5 + s.wind * 4.5), -0.75, blow.y * (0.5 + s.wind * 4.5)) * clock, "color": Color.WHITE * clampf(s.lift * 0.5 + s.power * 0.3, 0.08, 1.1), "clock": clock})
		_give(_birds, {"clock": clock, "color": s.fog * 0.25, "awake": 1.0 if s.night < 0.5 and s.rain < 0.5 else 0.0})


static func _give(mi: MeshInstance3D, values: Dictionary) -> void:
	var m := mi.material_override as ShaderMaterial
	for k in values:
		m.set_shader_parameter(k, values[k])


func _waters(s: Dictionary, eye: Vector3, delta: float) -> void:
	if _water.is_empty():
		return
	var depth := 0.0
	for w in get_tree().get_nodes_in_group("water"):
		depth = maxf(depth, w.depth_at(eye))
	under = move_toward(under, 1.0 if depth > 0.02 else 0.0, delta * 6.0)
	if under > 0.5:
		var env := level.env
		env.fog_density = 0.14
		env.fog_light_color = Color(0.05, 0.16, 0.17) * clampf(s.lift + s.power * 0.3, 0.25, 1.4)
		env.fog_sky_affect = 1.0
	# People stirring the shallows.
	if level.arena:
		for uid in level.arena.units:
			var u: Node3D = level.arena.units[uid]
			if not is_instance_valid(u) or u.dead:
				continue
			var p := u.global_position
			var d := 0.0
			for w in get_tree().get_nodes_in_group("water"):
				d = maxf(d, w.depth_at(p))
			if d < 0.05 or d > 1.7:
				continue
			var was: Vector3 = _waders.get(uid, Vector3.INF)
			if was == Vector3.INF or Vector2(was.x - p.x, was.z - p.z).length() > 0.75:
				_waders[uid] = p
				ring(p, 0.55)
	var foam: Color = Color(0.9, 0.95, 1.0) * 0.8
	# The valley sides as the water shows them: lit like the land, and lost in the same haze.
	var land: Color = Color(0.235, 0.225, 0.165) * (s.ambient * s.lift * 0.8 + s.sun * s.power * 0.24 * clampf(s.sun_dir.y * 2.0, 0.0, 1.0))
	var hills: Color = land.lerp(s.fog, 1.0 - exp(-s.haze * 150.0))
	for m in _water:
		m.set_shader_parameter("rings", _rings)
		m.set_shader_parameter("foam_color", foam)
		m.set_shader_parameter("hills", hills)
	if level.ground_material:
		level.ground_material.set_shader_parameter("caustic_light", s.sun * clampf(s.power * 0.35 * smoothstep(0.05, 0.4, s.sun_dir.y), 0.0, 1.0))


## Rings spreading on the water from a footstep or a bullet.
func ring(at: Vector3, strength: float) -> void:
	_rings[_ring] = Vector4(at.x, at.z, clock, strength)
	_ring = (_ring + 1) % _rings.size()


func _indoors(s: Dictionary, flash: float) -> void:
	var day: Color = (s.horizon as Color).lerp(s.zenith, 0.5) + s.sun * s.power * 0.16
	day = day.lerp(Color(0.8, 0.88, 1.0), clampf(flash, 0.0, 1.0))
	if _panes:
		# The valley was photographed at midday. The light of the moment colours it.
		var sun: Color = s.sun * s.power * 0.20 * clampf(s.sun_dir.y * 2.5 + 0.15, 0.0, 1.0)
		var light: Color = s.ambient * s.lift * 0.55 + sun
		var seen := {"zenith": s.zenith, "horizon": s.horizon, "light": light, "haze_color": s.fog, "haze": clampf(1.0 - exp(-s.haze * 110.0), 0.0, 0.96), "cover": s.cover, "flash": flash, "drift": _drift}
		for k in seen:
			_panes.set_shader_parameter(k, seen[k])
	for l in _window_lights:
		l.light_color = day / maxf(maxf(day.r, day.g), maxf(day.b, 0.05))
		l.light_energy = clampf(day.get_luminance() * 2.4, 0.05, 2.0) + flash * 3.0


func lamps_on() -> bool:
	return _lamps_on


## Outdoor lamps come on when it is dark enough to need them.
func _lamps(s: Dictionary) -> void:
	var want: bool = s.dark > (0.32 if _lamps_on else 0.42)
	if want == _lamps_on and _smooth:
		return
	_smooth = true
	_lamps_on = want
	for l: Lamp in get_tree().get_nodes_in_group("lamp"):
		if l.spot or l.model == "street_lamp":
			l.lit = want
			l._show(1.0 if l.is_on() else 0.0)
			l._quality()


func _thunder(strike: Dictionary) -> void:
	var wait: float = strike.far / 340.0
	var loud: float = lerpf(0.0, -14.0, strike.far / 1500.0) - (5.0 if level.indoor else 0.0)
	var id := "thunder_%d" % (int(strike.slot) % 2)
	get_tree().create_timer(maxf(wait - strike.ago, 0.05)).timeout.connect(func(): Audio.play(id, loud, lerpf(1.05, 0.82, strike.far / 1500.0), "Ambience"))


func _sounds(s: Dictionary, _delta: float) -> void:
	var inside := 1.0 if level.indoor else 0.0
	if not level.indoor and _cover and get_viewport().get_camera_3d():
		var e := get_viewport().get_camera_3d().global_position
		inside = 1.0 if roof_over(e) else 0.0
	var rain: float = s.rain * (1.0 - level.cold)
	Audio.bed("amb_rain", rain, -3.0 - inside * 7.0)
	Audio.bed("amb_wind", clampf(0.15 + s.wind * 0.85 + s.rain * level.cold * 0.3, 0.0, 1.0) if not level.indoor else s.wind * 0.5, -4.0 - inside * 8.0)
	Audio.bed("amb_birds", level.leaves * (1.0 - s.night) * (1.0 - clampf(s.rain * 2.5, 0.0, 1.0)) * (1.0 - s.wind * 0.6), -9.0 - inside * 6.0)
	Audio.bed("amb_gulls", level.gulls * (1.0 - s.night) * (1.0 - clampf(s.rain * 1.6, 0.0, 1.0)) * (1.0 - s.storm), -13.0 - inside * 7.0)
	Audio.bed("amb_port", level.works, -12.0 - inside * 6.0)
	Audio.bed("amb_crickets", level.leaves * s.night * (1.0 - clampf(s.rain * 3.0, 0.0, 1.0)), -12.0 - inside * 6.0)
	Audio.bed("amb_shore", 0.0 if _water.is_empty() else clampf(1.0 - absf(get_viewport().get_camera_3d().global_position.y - level.water_y) / 9.0, 0.0, 1.0) if get_viewport().get_camera_3d() else 0.0, -10.0)
	Audio.bed("amb_under", under, -2.0)
	Audio.muffle(under)


func roof_over(p: Vector3) -> bool:
	if _cover == null:
		return false
	var g := level.grounds
	var x := int((p.x - g.position.x) / ROWS)
	var z := int((p.z - g.position.y) / ROWS)
	if x < 0 or z < 0 or x >= _cover.get_width() or z >= _cover.get_height():
		return false
	if _roof_image == null:
		_roof_image = _cover.get_image()
	return _roof_image.get_pixel(x, z).r > p.y + 0.3


var _roof_image: Image


## What the screen pass needs: where the sun is in view, and how strongly it should cast shafts.
func rays(cam: Camera3D) -> Dictionary:
	if level.indoor or state.is_empty():
		return {}
	var by_day: bool = state.sun_dir.y > -0.03
	var dir: Vector3 = state.sun_dir if by_day else state.moon_dir
	var ahead := -cam.global_basis.z.dot(dir)
	if ahead < 0.15 or (not by_day and state.moon < 0.1):
		return {}
	var at := cam.unproject_position(cam.global_position + dir * 500.0) / get_viewport().get_visible_rect().size
	var k: float = smoothstep(0.15, 0.55, ahead) * (1.0 - smoothstep(0.55, 0.95, state.cover) * 0.8) * (1.0 - state.grey)
	var low: float = 1.0 - smoothstep(0.35, 0.85, state.sun_dir.y) * 0.65
	var color: Color = state.sun * clampf(state.power * 0.8, 0.0, 1.0) * k * low * (0.75 + state.dawn * 0.35) if by_day else Color(0.45, 0.55, 0.9) * k * 0.25 * state.moon
	# The brightest any point of the picture can get, by the same falloff as in post.gdshader. Too faint to see is
	# not worth its time, about a millisecond on a laptop.
	var near := 1.0 - smoothstep(0.1, 1.1, ((at - at.clamp(Vector2.ZERO, Vector2.ONE)) * Vector2(1.6, 1.0)).length())
	var most := maxf(color.r, maxf(color.g, color.b)) * near * near
	if most < 0.02:
		return {}
	return {"at": at, "color": color * smoothstep(0.02, 0.05, most)}


func _exit_tree() -> void:
	for k in ["rain_now", "cloud_now", "cover_box"]:
		RenderingServer.global_shader_parameter_set(k, Vector4.ZERO)
	for id in ["amb_rain", "amb_wind", "amb_birds", "amb_gulls", "amb_port", "amb_crickets", "amb_shore", "amb_under"]:
		Audio.bed(id, 0.0, 0.0)
	Audio.muffle(0.0)
