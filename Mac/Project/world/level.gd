class_name Level
extends Node3D
## Root of every playable scene. Owns the environment, applies graphics quality, spawns the player.

@export var spawn := Transform3D.IDENTITY
## Where fighters appear in a match.
@export var spawns: Array[Transform3D] = []
## Where medical kits lie in a match.
@export var supplies: Array[Vector3] = []
@export var sky := {}
@export var ambient_color := Color(0.3, 0.36, 0.48)
@export var ambient_energy := 0.5
@export var fog_color := Color(0.2, 0.25, 0.33)
@export var fog_density := 0.01
@export var fog_volumetric := 0.02
@export var sun_color := Color(0.6, 0.7, 1.0)
@export var sun_energy := 0.0
@export var sun_angles := Vector3(-30, 40, 0)
@export var sun_exposure := 0.2
@export var exposure := 1.0
@export var bounce := 1.0
@export var snowfall := 0.0
@export var dust := 0.0
@export var wetness := 0.0
## Rooms or areas that get their own reflection probe.
@export var probes: Array[AABB] = []
@export var beds: Array = []
@export var track := "calm"
@export_group("Living sky")
## A hall with no sky of its own: weather is heard, and seen through its windows.
@export var indoor := false
## 1 where it is always below freezing: what would be rain falls as snow.
@export var cold := 0.0
## Trees near enough to shed leaves, and birds to live in them.
@export var leaves := 0.0
## Gulls overhead by day, and the noise of a working port: 0 to 1 each.
@export var gulls := 0.0
@export var works := 0.0
## The part of the map where rain, wet floors and roofs are worked out.
@export var grounds := Rect2(-40, -40, 80, 80)
## Windows that let the sun in: [where it is with +Z into the room, width and height].
@export var windows: Array = []
@export var water_y := -100.0
## Which way sunrise faces, in radians.
@export var sky_turn := 0.0
@export var ambient_scale := 1.0
@export var fog_height := 0.0
@export var grass_material: ShaderMaterial
@export var ground_material: ShaderMaterial

var env: Environment
var lens: CameraAttributesPractical
var player: Player
var director: MissionDirector
var arena: ArenaMatch
var living: LivingSky
var own_soldier: FighterBody  # the player's own, on the main menu
var _sun: DirectionalLight3D
var _snow: GPUParticles3D
var _lights_wait := 0.0
var _baked: ImageTexture3D


func _ready() -> void:
	Kit.use_textures(Kit.level_for(Settings.active))
	_make_environment()
	_make_particles()
	Events.settings_changed.connect(apply_quality)
	apply_quality()
	RenderingServer.global_shader_parameter_set("world_wet", wetness)
	_load_baked_light()
	_keep_scenery()
	Audio.ambience(beds)
	Audio.music(track)


## Big pieces such as hillsides, tree lines and floors are never hidden by occlusion culling. The
## test can lag behind a sudden camera move (a respawn), and a missing hillside is far more
## noticeable than the little it saves.
func _keep_scenery() -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if g.get_aabb().get_longest_axis_size() > 14.0:
			g.ignore_occlusion_culling = true


func _load_baked_light() -> void:
	var p := scene_file_path.get_basename() + "/baked_light.res"
	var on := ResourceLoader.exists(p)
	if on:
		var b: BakedLight = load(p)
		_baked = b.texture()
		RenderingServer.global_shader_parameter_set("baked_light", _baked)
		RenderingServer.global_shader_parameter_set("baked_origin", b.origin)
		RenderingServer.global_shader_parameter_set("baked_extent", b.extent)
	RenderingServer.global_shader_parameter_set("baked_strength", (6.0 if Settings.hardware.get("method", "") == "gl_compatibility" else 9.0) * bounce if on else 0.0)


func start(mission: Dictionary, checkpoint: Dictionary) -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.place(spawn)
	player.armed = mission.id != "last_light"
	_add_cast(mission.get("cast", []))
	director = SurvivalDirector.new() if mission.get("survival", false) else MissionDirector.new()
	director.name = "Director"
	add_child(director)
	if checkpoint.is_empty():
		director.begin(mission)
		director.save_checkpoint(true)
	else:
		player.load_state(checkpoint.player)
		director.begin(mission, checkpoint)


## Runs a match here instead of a mission.
func start_match(config: Dictionary) -> void:
	player = ArenaPlayer.new()
	player.name = "Player"
	add_child(player)
	player.place(spawn)
	arena = ArenaMatch.new()
	arena.name = "Match"
	add_child(arena)
	arena.begin(self, config)
	if _snow and not indoor:
		_snow.queue_free()
		_snow = null
	living = LivingSky.new(self, arena.config)
	living.clock = arena.elapsed()
	add_child(living)


## The square behind the main menu: a clear morning and a squad waiting for a match.
func show_off() -> void:
	living = LivingSky.new(self, Climate.plan({"time": "midday", "weather": "clear", "day": 0, "seed": 3}))
	add_child(living)
	for who in [[Vector3(-7.5, 1.2, 12.9), 178.0, 2, FighterBody.BLUE, Profile.look()], [Vector3(-6.0, 1.2, 11.9), 128.0, 5, FighterBody.BLUE, [1, 0]], [Vector3(-4.7, 1.2, 11.0), 205.0, 7, FighterBody.BLUE, [0, 1]]]:
		var body := FighterBody.new(who[3], get_child_count() % 5, who[4])
		# A fighter's body moves up and down by itself, so it stands on a mark of its own.
		var mark := Node3D.new()
		mark.position = who[0]
		mark.rotation.y = deg_to_rad(who[1])
		mark.add_child(body)
		add_child(mark)
		body.carry(who[2])
		body.posing = true
		body._low = 1.0
		if own_soldier == null:
			own_soldier = body


## Machines and pickups that belong to the mission rather than the scenery. Named by position in the
## list, so checkpoints find them again.
func _add_cast(cast: Array) -> void:
	for i in cast.size():
		var c: Array = cast[i]
		var n: Node3D
		if c[0] in ["listener", "sentinel"]:
			var route := PackedVector3Array(c[1])
			n = Listener.new() if c[0] == "listener" else Sentinel.new()
			n.id = "%s_%d" % [c[0], i]
			n.route = route
			n.position = route[0] + Vector3.UP * 0.05
		else:
			n = Pickup.new()
			n.kind = c[0]
			n.position = c[1]
		n.name = "Cast_%d" % i
		add_child(n)


func _make_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var s := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/sky.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/macro_noise.png"))
	for k in sky:
		m.set_shader_parameter(k, sky[k])
	s.sky_material = m
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if sun_energy > 0.0 else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.25 if Settings.hardware.get("method", "") == "gl_compatibility" else 1.5
	env.fog_enabled = true
	env.fog_light_color = fog_color
	env.fog_density = fog_density
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.6 if sun_energy > 0.0 else 0.0
	env.volumetric_fog_density = fog_volumetric
	env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	env.volumetric_fog_emission = fog_color
	env.volumetric_fog_emission_energy = 0.12
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_sky_affect = 0.25
	env.volumetric_fog_ambient_inject = 0.3
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssao_light_affect = 0.12
	env.ssil_intensity = 0.9
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_energy = 0.9
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	lens = CameraAttributesPractical.new()
	we.camera_attributes = lens
	add_child(we)
	if sun_energy > 0.0:
		_sun = DirectionalLight3D.new()
		_sun.rotation_degrees = sun_angles
		_sun.light_color = sun_color
		_sun.light_energy = sun_energy
		_sun.shadow_blur = 1.4
		_sun.light_angular_distance = 0.8
		_sun.directional_shadow_max_distance = 90.0
		_sun.light_volumetric_fog_energy = 0.12
		_sun.shadow_normal_bias = 3.0
		_sun.shadow_bias = 0.12
		_sun.set_meta("exposure", sun_exposure)
		_sun.add_to_group("sky_light")
		add_child(_sun)


## Reflection probes capture the finished scene once, so polished and wet surfaces show the real room.
func _make_probes() -> void:
	for b in probes:
		var p := ReflectionProbe.new()
		p.position = b.get_center()
		p.size = b.size
		p.interior = sun_energy <= 0.0
		p.box_projection = p.interior
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.max_distance = 90.0
		p.intensity = 0.8
		p.add_to_group("probe")
		add_child(p)


func apply_quality() -> void:
	var q: Dictionary = Settings.active
	Kit.use_textures(Kit.level_for(q))
	if q.probes and not probes.is_empty() and get_tree().get_nodes_in_group("probe").is_empty():
		_make_probes()
	for p in get_tree().get_nodes_in_group("probe"):
		p.visible = q.probes
	var rd: bool = Settings.hardware.get("method", "") == "forward_plus"
	env.ssao_enabled = q.ssao and rd
	env.ssil_enabled = q.ssil and rd
	# Measured outdoors on High: 1 to 2 ms a frame, and hard to see even on wet ground.
	env.ssr_enabled = q.ssr and rd and (q.ssr_out or living == null or indoor)
	env.sdfgi_enabled = q.sdfgi and rd
	env.volumetric_fog_enabled = q.volumetric and rd and fog_volumetric > 0.0
	env.glow_enabled = q.glow
	env.fog_density = fog_density * (0.45 if env.volumetric_fog_enabled else 1.0)
	# The Compatibility renderer has no volumetric haze, so outdoor scenes there need less exposure.
	var gl: bool = Settings.hardware.get("method", "") == "gl_compatibility"
	env.tonemap_exposure = exposure * Settings.data.graphics.brightness * (0.72 if gl and sun_energy > 0.0 else 1.0)
	env.ambient_light_energy = ambient_energy * (0.75 if q.sdfgi and rd else 1.0) * (2.3 if gl and sun_energy <= 0.0 else 1.15 if not rd else 1.0)
	if _sun:
		_sun.shadow_enabled = q.sun_shadows
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q.shadow_quality >= 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_max_distance = 90.0 if q.shadow_quality >= 2 else 45.0
		# Shadow maps of different sharpness melt into each other instead of meeting in a line.
		_sun.directional_shadow_blend_splits = q.shadow_quality >= 4
		_sun.directional_shadow_fade_start = 0.72
		# Finer maps need less of a gap, so shadows start right where things touch the ground. Both cases are set,
		# because the level can change during a match.
		var fine: bool = q.shadow_quality >= 3
		_sun.directional_shadow_split_1 = 0.07 if fine else 0.1
		_sun.directional_shadow_split_2 = 0.19 if fine else 0.2
		_sun.directional_shadow_split_3 = 0.46 if fine else 0.5
		_sun.shadow_bias = 0.06 if fine else 0.12
		_sun.shadow_normal_bias = 1.8 if fine else 3.0
	if _snow:
		_snow.amount_ratio = clampf(q.particles / 1.5, 0.1, 1.0)
	for g in get_tree().get_nodes_in_group("detail"):
		if g.has_meta("range"):
			g.visibility_range_end = g.get_meta("range") * (1.0 if g.has_meta("from") else q.distance)
			if g.has_meta("from"):
				g.visibility_range_begin = g.get_meta("from") * q.distance


func _make_particles() -> void:
	if snowfall <= 0.0 and dust <= 0.0:
		return
	var flakes := snowfall > 0.0
	_snow = GPUParticles3D.new()
	_snow.amount = int(3600 * snowfall) if flakes else int(500 * dust)
	_snow.lifetime = 5.0 if flakes else 9.0
	_snow.preprocess = _snow.lifetime
	_snow.visibility_aabb = AABB(Vector3(-22, -14, -22), Vector3(44, 28, 44))
	_snow.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(17, 5, 17) if flakes else Vector3(11, 4, 11)
	pm.direction = Vector3(-0.8, -1, 0.35) if flakes else Vector3(0.3, -0.1, 0.2)
	pm.spread = 14.0 if flakes else 180.0
	pm.initial_velocity_min = 2.4 if flakes else 0.02
	pm.initial_velocity_max = 4.4 if flakes else 0.16
	pm.gravity = Vector3(-0.9, -0.5, 0.3) if flakes else Vector3.ZERO
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	if flakes:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.9
		pm.turbulence_noise_scale = 3.0
	_snow.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.032, 0.032) if flakes else Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/soft_dot.png")
	m.albedo_color = Color(0.9, 0.95, 1.0, 0.9) if flakes else Color(1.0, 0.9, 0.75, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if flakes else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.emission_enabled = flakes
	m.emission = Color(0.5, 0.58, 0.7)
	m.emission_energy_multiplier = 0.22
	q.material = m
	_snow.draw_pass_1 = q
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)


func _process(delta: float) -> void:
	if living == null:
		var t := Time.get_ticks_msec() / 1000.0
		RenderingServer.global_shader_parameter_set("wind", Vector4(0.9, 0.43, 0.3, t * 0.65))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _snow:
		_snow.global_position = cam.global_position + Vector3(0, 6.0 if snowfall > 0.0 else 0.5, 0)
	# Depth of field belongs to the menu, the results and the moments after you are taken down, never to play.
	if lens and Settings.hardware.get("has_rd", false):
		var watching: bool = Settings.active.dof and Game.mode in [Game.Mode.MENU, Game.Mode.DOWN]
		lens.dof_blur_far_enabled = watching
		lens.dof_blur_far_distance = 24.0
		lens.dof_blur_far_transition = 40.0
		lens.dof_blur_amount = 0.06
	_lights_wait -= delta
	if _lights_wait <= 0.0:
		_lights_wait = 0.4
		_budget_shadows(cam)


## Only the nearest lamps in view cast shadows; the preset sets how many. Each one draws its surroundings
## again, up to six times, so by day outdoors, where nobody can see the difference, there are none.
func _budget_shadows(cam: Camera3D) -> void:
	var list: Array = []
	for l in get_tree().get_nodes_in_group("lamp"):
		if l.light and l.light.visible:
			var d: float = l.light.global_position.distance_to(cam.global_position)
			var ahead: float = (-cam.global_basis.z).dot((l.light.global_position - cam.global_position).normalized())
			list.append([d * (1.0 if ahead > -0.1 else 2.2) * (0.7 if l.spot else 1.0), l.light])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var most: int = Settings.active.lamp_shadows
	if living and not indoor and not living.lamps_on():
		most = 0
	for i in list.size():
		list[i][1].shadow_enabled = i < most and list[i][0] < maxf(list[i][1].get_param(Light3D.PARAM_RANGE) * 1.6, 12.0)
