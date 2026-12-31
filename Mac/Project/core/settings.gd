extends Node
## Player settings: storage, graphics presets, input bindings, launch options.

const PATH := "user://settings.cfg"
const PRESETS := {
	"mobile_low": {"scale": 0.6, "upscaler": 0, "msaa": 0, "taa": false, "shadow_size": 1024, "shadow_quality": 0, "sun_shadows": false, "sun_disc": false, "lamp_shadows": 0, "ssao": false, "ssil": false, "ssr": false, "ssr_out": false, "sdfgi": false, "volumetric": false, "glow": false, "lod": 7.0, "distance": 0.55, "particles": 0.3, "anisotropy": 1, "fxaa": false, "smaa": false, "sharpen": 0.0, "surface": 0, "sharp_textures": false, "hd_textures": false, "probes": false, "dof": false, "motion_blur": false, "grain": false, "fps_cap": 30, "adaptive": true, "clouds": 0, "water": 0, "shafts": false, "grass": 0.0, "rays": 0},
	"mobile_medium": {"scale": 0.7, "upscaler": 0, "msaa": 0, "taa": false, "shadow_size": 1024, "shadow_quality": 0, "sun_shadows": true, "sun_disc": false, "lamp_shadows": 0, "ssao": false, "ssil": false, "ssr": false, "ssr_out": false, "sdfgi": false, "volumetric": false, "glow": false, "lod": 4.0, "distance": 0.65, "particles": 0.45, "anisotropy": 2, "fxaa": false, "smaa": false, "sharpen": 0.2, "surface": 1, "sharp_textures": false, "hd_textures": false, "probes": true, "dof": false, "motion_blur": false, "grain": false, "fps_cap": 45, "adaptive": true, "clouds": 4, "water": 0, "shafts": true, "grass": 0.35, "rays": 0},
	"mobile_high": {"scale": 0.8, "upscaler": 0, "msaa": 1, "taa": false, "shadow_size": 2048, "shadow_quality": 1, "sun_shadows": true, "sun_disc": false, "lamp_shadows": 1, "ssao": false, "ssil": false, "ssr": false, "ssr_out": false, "sdfgi": false, "volumetric": false, "glow": true, "lod": 2.0, "distance": 0.8, "particles": 0.6, "anisotropy": 2, "fxaa": false, "smaa": false, "sharpen": 0.15, "surface": 1, "sharp_textures": false, "hd_textures": false, "probes": true, "dof": false, "motion_blur": false, "grain": false, "fps_cap": 60, "adaptive": true, "clouds": 6, "water": 0, "shafts": true, "grass": 0.6, "rays": 0},
	"desktop_low": {"scale": 0.75, "upscaler": 1, "msaa": 0, "taa": false, "shadow_size": 2048, "shadow_quality": 1, "sun_shadows": true, "sun_disc": false, "lamp_shadows": 1, "ssao": false, "ssil": false, "ssr": false, "ssr_out": false, "sdfgi": false, "volumetric": false, "glow": true, "lod": 2.0, "distance": 0.8, "particles": 0.5, "anisotropy": 2, "fxaa": true, "smaa": false, "sharpen": 0.25, "surface": 1, "sharp_textures": false, "hd_textures": false, "probes": true, "dof": false, "motion_blur": false, "grain": false, "fps_cap": 0, "adaptive": true, "clouds": 5, "water": 0, "shafts": true, "grass": 0.5, "rays": 0},
	"desktop_medium": {"scale": 0.77, "upscaler": 1, "msaa": 1, "taa": false, "shadow_size": 2048, "shadow_quality": 3, "sun_shadows": true, "sun_disc": false, "lamp_shadows": 2, "ssao": true, "ssil": false, "ssr": false, "ssr_out": false, "sdfgi": false, "volumetric": true, "glow": true, "lod": 1.0, "distance": 1.0, "particles": 1.0, "anisotropy": 2, "fxaa": false, "smaa": false, "sharpen": 0.25, "surface": 1, "sharp_textures": false, "hd_textures": false, "probes": true, "dof": true, "motion_blur": false, "grain": true, "fps_cap": 0, "adaptive": true, "clouds": 8, "water": 1, "shafts": true, "grass": 0.75, "rays": 8},
	"desktop_high": {"scale": 1.0, "upscaler": 0, "msaa": 0, "taa": false, "shadow_size": 4096, "shadow_quality": 3, "sun_shadows": true, "sun_disc": false, "lamp_shadows": 4, "ssao": true, "ssil": false, "ssr": true, "ssr_out": false, "sdfgi": false, "volumetric": true, "glow": true, "lod": 1.0, "distance": 1.25, "particles": 1.0, "anisotropy": 2, "fxaa": false, "smaa": true, "sharpen": 0.2, "surface": 2, "sharp_textures": true, "hd_textures": false, "probes": true, "dof": true, "motion_blur": false, "grain": true, "fps_cap": 0, "adaptive": true, "clouds": 12, "water": 1, "shafts": true, "grass": 1.0, "rays": 14},
	"desktop_ultra": {"scale": 1.0, "upscaler": 0, "msaa": 2, "taa": false, "shadow_size": 8192, "shadow_quality": 4, "sun_shadows": true, "sun_disc": true, "lamp_shadows": 10, "ssao": true, "ssil": true, "ssr": true, "ssr_out": true, "sdfgi": true, "volumetric": true, "glow": true, "lod": 0.5, "distance": 1.6, "particles": 1.5, "anisotropy": 4, "fxaa": false, "smaa": true, "sharpen": 0.2, "surface": 2, "sharp_textures": true, "hd_textures": true, "probes": true, "dof": true, "motion_blur": false, "grain": true, "fps_cap": 0, "adaptive": false, "clouds": 18, "water": 1, "shafts": true, "grass": 1.0, "rays": 22},
}
const UPSCALERS := [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL]
const UPSCALER_NAMES := ["Plain", "FSR 1", "FSR 2", "MetalFX", "MetalFX over time"]
## Colour looks: name, saturation, contrast, and how far cold shadows and warm lights part.
const LOOKS := [["Natural", 0.92, 0.97, 0.35], ["Cinematic", 1.0, 1.0, 1.0], ["Vivid", 1.14, 1.04, 0.8]]
const PRESET_NAMES := {"mobile_low": "Mobile Low", "mobile_medium": "Mobile Medium", "mobile_high": "Mobile High", "desktop_low": "Low", "desktop_medium": "Medium", "desktop_high": "High", "desktop_ultra": "Ultra"}
const DEFAULTS := {
	"graphics": {"preset": "auto", "scale": 0.0, "fps_cap": -1, "vsync": true, "fullscreen": true, "brightness": 1.0, "adaptive": -1, "look": 1, "view": 60.0, "show_fps": false,
		"fx_upscaler": -1, "fx_textures": -1, "fx_aa": -1, "fx_shadows": -1, "fx_ao": -1, "fx_reflections": -1, "fx_haze": -1, "fx_bloom": -1, "fx_motion_blur": -1, "fx_dof": -1, "fx_sharpen": -1, "fx_grain": -1, "fx_surface": -1, "fx_gi": -1, "fx_clouds": -1, "fx_water": -1, "fx_shafts": -1, "fx_grass": -1, "fx_weather": -1},
	"audio": {"master": 0.85, "music": 0.65, "effects": 0.9, "ambience": 0.8, "interface": 0.7, "subtitles": true},
	"controls": {"mouse_mode": "auto", "sensitivity": 0.5, "pad_sensitivity": 0.5, "touch_sensitivity": 0.5, "invert_y": false, "toggle_sprint": false, "toggle_crouch": true, "toggle_aim": false, "aim_sensitivity": 0.5, "aim_help": true, "vibration": true, "touch_scale": 1.0, "head_bob": true},
	"game": {"chat": true, "radar": true, "tips": true, "cross_style": 0, "cross_color": 0, "cross_size": 1.0, "cross_moves": true, "difficulty": 1, "name": "Player", "gun": 2, "address": "", "map": "arena_town", "mode": "teams", "arms": "all", "fighters": 8, "goal": 40, "waves": 8, "flags": 3, "rounds": 5, "minutes": 8, "skill": 1, "time": "golden", "day": 24, "weather": "changing"},
}
const ACTIONS := {
	"move_forward": [KEY_W], "move_back": [KEY_S], "move_left": [KEY_A], "move_right": [KEY_D],
	"look_up": [KEY_UP], "look_down": [KEY_DOWN], "look_left": [KEY_LEFT], "look_right": [KEY_RIGHT],
	"jump": [KEY_SPACE, "pad:%d" % JOY_BUTTON_A], "sprint": [KEY_SHIFT, "pad:%d" % JOY_BUTTON_LEFT_STICK],
	"crouch": [KEY_C, "pad:%d" % JOY_BUTTON_B], "interact": [KEY_E, "pad:%d" % JOY_BUTTON_X],
	"fire": ["mouse:1", KEY_F, "axis:%d" % JOY_AXIS_TRIGGER_RIGHT], "focus": ["mouse:2", KEY_Q, "axis:%d" % JOY_AXIS_TRIGGER_LEFT],
	"decoy": [KEY_G, "pad:%d" % JOY_BUTTON_LEFT_SHOULDER], "smoke": [KEY_H, "pad:%d" % JOY_BUTTON_DPAD_DOWN], "strike": [KEY_V, "pad:%d" % JOY_BUTTON_RIGHT_STICK], "reload": [KEY_R], "next_gun": ["mouse:5", KEY_X, "pad:%d" % JOY_BUTTON_RIGHT_SHOULDER], "prev_gun": ["mouse:4", KEY_Z, "pad:%d" % JOY_BUTTON_DPAD_LEFT],
	"mark": [KEY_B, "mouse:3", "pad:%d" % JOY_BUTTON_DPAD_UP], "chat": [KEY_ENTER], "scores": [KEY_TAB, "pad:%d" % JOY_BUTTON_BACK], "torch": [KEY_T, "pad:%d" % JOY_BUTTON_Y], "pause": [KEY_ESCAPE, "pad:%d" % JOY_BUTTON_START],
}
const ACTION_NAMES := {"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left", "move_right": "Move right", "look_up": "Look up", "look_down": "Look down", "look_left": "Look left", "look_right": "Look right", "jump": "Jump", "sprint": "Sprint", "crouch": "Crouch", "interact": "Reload (controller)", "fire": "Fire", "focus": "Aim", "decoy": "Throw grenade", "smoke": "Throw smoke", "strike": "Close strike", "reload": "Reload", "next_gun": "Next gun", "prev_gun": "Previous gun", "mark": "Point out to team", "chat": "Chat", "scores": "Scoreboard", "torch": "Torch", "pause": "Pause"}

var data: Dictionary = DEFAULTS.duplicate(true)
var bindings: Dictionary = {}
var pad_bindings: Dictionary = {}
var hardware: Dictionary = {}
var args: Dictionary = {}
var active: Dictionary = {}
var active_name := ""
var dynamic_scale := 1.0
var platform_profile: Dictionary = {}
var last_device := "keys"
var _frame_avg := 0.016
var _adapt_wait := INF  # endless while something is loading
var _retry := 10.0  # seconds of calm before trying a size that was too much
var _too_much := 9.0  # that size
var _calm := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	args = parse_args(OS.get_cmdline_user_args())
	hardware = Hardware.detect()
	load_file()
	_load_platform_profile()
	_setup_input()
	apply()
	get_tree().root.size_changed.connect(func(): get_viewport().scaling_3d_scale = maxf(render_scale() * dynamic_scale, 0.2))


static func parse_args(list: PackedStringArray) -> Dictionary:
	var out := {}
	for a in list:
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else "true"
	return out


func safe_mode() -> bool:
	return args.has("safe-mode")


func value(section: String, key: String) -> Variant:
	return data[section][key]


func put(section: String, key: String, v: Variant) -> void:
	data[section][key] = v
	save_file()
	apply()


func load_file(path := PATH) -> void:
	var cfg := ConfigFile.new()
	data = DEFAULTS.duplicate(true)
	if cfg.load(path) != OK:
		return
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			var v: Variant = cfg.get_value(section, key, DEFAULTS[section][key])
			var d: Variant = DEFAULTS[section][key]
			# A hand-edited or damaged file must never stop the game from starting.
			var numeric: bool = typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(d) in [TYPE_INT, TYPE_FLOAT]
			data[section][key] = v if typeof(v) == typeof(d) or numeric else d
	if not (data.graphics.preset == "auto" or PRESETS.has(data.graphics.preset)):
		data.graphics.preset = "auto"
	if cfg.has_section("bindings"):
		for a in cfg.get_section_keys("bindings"):
			if ACTIONS.has(a):
				bindings[a] = cfg.get_value("bindings", a)
	if cfg.has_section("pad_bindings"):
		for a in cfg.get_section_keys("pad_bindings"):
			var v: Variant = cfg.get_value("pad_bindings", a)
			if ACTIONS.has(a) and _is_pad(v):
				pad_bindings[a] = v


func save_file(path := PATH) -> void:
	var cfg := ConfigFile.new()
	for section in data:
		for key in data[section]:
			cfg.set_value(section, key, data[section][key])
	for a in bindings:
		cfg.set_value("bindings", a, bindings[a])
	for a in pad_bindings:
		cfg.set_value("pad_bindings", a, pad_bindings[a])
	cfg.save(path)


func recommended() -> String:
	return Hardware.recommend(hardware)


func resolve_preset() -> String:
	if safe_mode():
		return "mobile_low"
	if args.has("preset") and PRESETS.has(args.preset):
		return args.preset
	return recommended() if data.graphics.preset == "auto" else str(data.graphics.preset)


## The ways to enlarge a picture that this device's graphics chip and renderer can really do.
func upscalers() -> Array:
	var out := [0]
	var device := RenderingServer.get_rendering_device()
	if device == null:
		return out
	var full: bool = hardware.get("method", "") == "forward_plus"
	out.append(1)
	if full:
		out.append(2)
	if device.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL):
		out.append(3)
	if full and device.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		out.append(4)
	return out


func render_scale() -> float:
	if args.has("render-scale"):
		return clampf(float(args["render-scale"]), 0.2, 1.0)
	if data.graphics.scale > 0.0:
		return clampf(data.graphics.scale, 0.2, 1.0)
	if safe_mode() or Hardware.is_virtual(hardware):
		return 0.4
	var w := DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1280, 720)
	return Hardware.fitting_scale(active_name, active.scale, w, str(hardware.get("gpu", "")))


func uses_absolute_mouse() -> bool:
	if args.has("mouse"):
		return args.mouse == "absolute"
	var m: String = data.controls.mouse_mode
	return m == "absolute" or (m == "auto" and Hardware.is_virtual(hardware))


func is_touch() -> bool:
	return args.has("touch") or (OS.has_feature("mobile") and last_device != "pad")


func apply() -> void:
	active_name = resolve_preset()
	active = PRESETS[active_name].duplicate()
	for k in platform_profile.get("graphics", {}).get("changes", {}).get(active_name, {}):
		if active.has(k):
			active[k] = type_convert(platform_profile.graphics.changes[active_name][k], typeof(active[k]))
	_apply_choices(active, data.graphics)
	# Developer option: --tweak=sdfgi:false,msaa:0
	for t in str(args.get("tweak", "")).split(",", false):
		if active.has(t.get_slice(":", 0)):
			active[t.get_slice(":", 0)] = str_to_var(t.get_slice(":", 1))
	var g: Dictionary = data.graphics
	dynamic_scale = 1.0
	var vp := get_viewport()
	var rd: bool = hardware.get("has_rd", false)
	vp.scaling_3d_mode = UPSCALERS[active.upscaler] if active.upscaler in upscalers() else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = render_scale()
	vp.msaa_3d = active.msaa
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if active.fxaa and rd else Viewport.SCREEN_SPACE_AA_SMAA if active.smaa and rd else Viewport.SCREEN_SPACE_AA_DISABLED
	# FSR 2 and temporal MetalFX smooth over time by themselves, and do not work together with TAA.
	vp.use_taa = active.taa and rd and vp.scaling_3d_mode not in [Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL]
	vp.use_debanding = true
	RenderingServer.global_shader_parameter_set("surface_detail", float(active.surface))
	vp.mesh_lod_threshold = active.lod
	vp.anisotropic_filtering_level = active.anisotropy
	vp.positional_shadow_atlas_size = mini(active.shadow_size, 4096)
	RenderingServer.directional_shadow_atlas_set_size(active.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(active.shadow_quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(active.shadow_quality)
	if rd:
		var ultra: bool = active_name == "desktop_ultra"
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if ultra else RenderingServer.ENV_SSAO_QUALITY_LOW, not ultra, 0.5, 2, 50, 300)
		RenderingServer.environment_set_volumetric_fog_volume_size(96 if ultra else 64, 96 if ultra else 48)
	var cap: int = active.fps_cap if g.fps_cap < 0 else g.fps_cap
	Engine.max_fps = int(args.get("fps", cap))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if g.vsync and not args.has("no-vsync") else DisplayServer.VSYNC_DISABLED)
		if not OS.has_feature("mobile") and not args.has("windowed"):
			var want: int = DisplayServer.WINDOW_MODE_FULLSCREEN if g.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
			var now := DisplayServer.window_get_mode()
			if now != want and not (g.fullscreen and now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN):
				DisplayServer.window_set_mode(want)
	for bus in ["master", "music", "effects", "ambience", "interface"]:
		var i := AudioServer.get_bus_index(bus.capitalize())
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(data.audio[bus], 0.0001)))
	Events.settings_changed.emit()


## Single effects chosen by the player replace what the preset says. -1 means "from preset".
static func _apply_choices(a: Dictionary, g: Dictionary) -> void:
	if g.fx_aa >= 0:
		a.msaa = [0, 0, 1, 2, 0, 0][clampi(g.fx_aa, 0, 5)]
		a.fxaa = g.fx_aa == 1
		a.taa = g.fx_aa == 4
		a.smaa = g.fx_aa == 5
	if g.fx_textures >= 0:
		# 0: 1K, 1: up to 4K, 2: 2K. The middle one came last, so its number did too.
		a.hd_textures = g.fx_textures == 1
		a.sharp_textures = g.fx_textures >= 1
	if g.fx_upscaler >= 0:
		a.upscaler = clampi(g.fx_upscaler, 0, UPSCALERS.size() - 1)
	if g.fx_shadows >= 0:
		var s: Array = [[1024, 0, false, 0], [2048, 1, true, 1], [2048, 3, true, 2], [4096, 3, true, 4], [8192, 4, true, 8]][clampi(g.fx_shadows, 0, 4)]
		a.shadow_size = s[0]
		a.shadow_quality = s[1]
		a.sun_shadows = s[2]
		a.sun_disc = g.fx_shadows >= 4
		a.lamp_shadows = s[3]
	if g.fx_reflections >= 0:
		a.probes = g.fx_reflections >= 1
		a.ssr = g.fx_reflections >= 2
		a.ssr_out = a.ssr
	if g.fx_sharpen >= 0:
		a.sharpen = [0.0, 0.2, 0.45][clampi(g.fx_sharpen, 0, 2)]
	if g.fx_surface >= 0:
		a.surface = clampi(g.fx_surface, 0, 2)
	if g.fx_gi >= 0:
		a.ssil = g.fx_gi >= 1
		a.sdfgi = g.fx_gi >= 2
	if g.fx_clouds >= 0:
		a.clouds = [0, 5, 10, 18][clampi(g.fx_clouds, 0, 3)]
	if g.fx_water >= 0:
		a.water = clampi(g.fx_water, 0, 1)
	if g.fx_shafts >= 0:
		a.shafts = g.fx_shafts >= 1
		a.rays = [0, 8, 18][clampi(g.fx_shafts, 0, 2)]
	if g.fx_grass >= 0:
		a.grass = [0.0, 0.35, 0.7, 1.0][clampi(g.fx_grass, 0, 3)]
	if g.fx_weather >= 0:
		a.particles = [0.3, 0.6, 1.0][clampi(g.fx_weather, 0, 2)]
	for k in [["fx_ao", "ssao"], ["fx_haze", "volumetric"], ["fx_bloom", "glow"], ["fx_motion_blur", "motion_blur"], ["fx_dof", "dof"], ["fx_grain", "grain"]]:
		if g[k[0]] >= 0:
			a[k[1]] = g[k[0]] == 1


## iOS and Android say when memory runs short. Give back what can be given back without changing play.
func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and not active.is_empty():
		push_warning("Memory is short: using smaller textures")
		active.hd_textures = false
		active.sharp_textures = false
		active.probes = false
		active.shadow_size = mini(active.shadow_size, 1024)
		RenderingServer.directional_shadow_atlas_set_size(active.shadow_size, true)
		get_viewport().positional_shadow_atlas_size = active.shadow_size
		Events.settings_changed.emit()


## Profiles offered on this platform, from its Configuration/graphics.json.
func offered() -> Array:
	var list: Array = platform_profile.get("graphics", {}).get("presets", Hardware.PRESETS).duplicate()
	for p in [recommended(), data.graphics.preset]:
		if PRESETS.has(p) and p not in list:
			list.push_front(p)
	return list


## Measuring tools draw at the size they were given. So does a player who picked a resolution scale.
func adaptive_on() -> bool:
	if args.has("tool"):
		return false
	return (bool(active.adaptive) and data.graphics.scale <= 0.0) if data.graphics.adaptive < 0 else data.graphics.adaptive == 1


## Holds the frame-rate target on hot or slow devices by trading resolution, one small step at a time.
func _process(delta: float) -> void:
	_adapt_wait -= delta
	# The first second after a start is still settling.
	if _adapt_wait > 2.0:
		return
	_frame_avg = lerpf(_frame_avg, minf(delta, 0.1), 0.04)
	if _adapt_wait > 0.0 or not adaptive_on() or get_tree().paused:
		return
	_adapt_wait = 1.2
	if adapt(_frame_avg, 1.0 / float(Engine.max_fps if Engine.max_fps > 0 else 60), 0.5 if active_name.begins_with("mobile") else 0.62):
		get_viewport().scaling_3d_scale = maxf(render_scale() * dynamic_scale, 0.2)


## Loading begins: leave the resolution alone until `settle`.
func hold() -> void:
	_adapt_wait = INF


## Play is starting. The slow frames of loading say nothing about how heavy the game is, so they are forgotten.
func settle() -> void:
	_frame_avg = 1.0 / float(Engine.max_fps if Engine.max_fps > 0 else 60)
	_adapt_wait = 3.0


## Asked every 1.2 seconds. True when the resolution should change; `dynamic_scale` then holds the new share.
func adapt(frame: float, target: float, floor_: float) -> bool:
	var next := next_dynamic_scale(dynamic_scale, frame, target, floor_)
	# Up again only after a calm spell, one small step at a time. The size that proved too much is remembered:
	# trying it again takes a much longer spell, twice as long each time, so the picture never see-saws.
	if next > dynamic_scale:
		_calm += 1.2
		if _calm < (_retry if next > _too_much - 0.05 else 4.0):
			return false
	elif next < dynamic_scale:
		_too_much = dynamic_scale
		_retry = minf(_retry * 2.0, 120.0)
	else:
		return false
	_calm = 0.0
	dynamic_scale = next
	return true


static func next_dynamic_scale(current: float, frame: float, target: float, floor_ := 0.5) -> float:
	if frame > target * 1.12:
		# Far too slow takes a bigger step, so a dip ends sooner.
		return maxf(current - (0.08 if frame < target * 1.3 else 0.14), floor_)
	if frame < target * 1.03:
		return minf(current + 0.03, 1.0)
	return current


func _load_platform_profile() -> void:
	var key: String = {"macOS": "mac", "iOS": "ipad", "Windows": "windows", "Android": "android"}.get(OS.get_name(), "mac")
	key = args.get("platform", key)
	var text := FileAccess.get_file_as_string("res://platform/%s.json" % key)
	var parsed: Variant = JSON.parse_string(text) if text else null
	platform_profile = parsed if parsed is Dictionary else {}


# --- input ---------------------------------------------------------------------------------

func _setup_input() -> void:
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.4)
		InputMap.action_erase_events(a)
		var list: Array = ACTIONS[a].duplicate()
		if bindings.has(a):
			list = list.filter(_is_pad)
			list.push_front(bindings[a])
		if pad_bindings.has(a):
			list = list.filter(func(b): return not _is_pad(b))
			list.append(pad_bindings[a])
		for b in list:
			InputMap.action_add_event(a, make_event(b))
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


static func _is_pad(b: Variant) -> bool:
	return b is String and (b.begins_with("pad:") or b.begins_with("axis:"))


## Actions a controller can be remapped for: those with a pad binding by default.
static func pad_actions() -> Array:
	return ACTIONS.keys().filter(func(a): return ACTIONS[a].any(_is_pad))


func pad_binding(action: String) -> String:
	if pad_bindings.has(action):
		return pad_bindings[action]
	for b in ACTIONS[action]:
		if _is_pad(b):
			return b
	return ""


## Gives a controller button to an action. If another action had it, the two swap, so nothing is lost.
func rebind_pad(action: String, event: InputEvent) -> bool:
	var to := ""
	if event is InputEventJoypadButton:
		to = "pad:%d" % event.button_index
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.5:
		to = "axis:%d" % event.axis
	if to == "" or not action in pad_actions():
		return false
	var from := pad_binding(action)
	for a in pad_actions():
		if a != action and pad_binding(a) == to:
			pad_bindings[a] = from
	pad_bindings[action] = to
	_setup_input()
	save_file()
	return true


static func pad_text(b: String) -> String:
	var n := int(b.get_slice(":", 1))
	if b.begins_with("axis"):
		return "RT" if n == JOY_AXIS_TRIGGER_RIGHT else "LT"
	return {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}.get(n, "Button %d" % n)


static func make_event(b: Variant) -> InputEvent:
	if b is String:
		var n := int(b.get_slice(":", 1))
		if b.begins_with("mouse"):
			var m := InputEventMouseButton.new()
			m.button_index = n as MouseButton
			return m
		if b.begins_with("axis"):
			var x := InputEventJoypadMotion.new()
			x.axis = n as JoyAxis
			x.axis_value = 1.0
			return x
		var p := InputEventJoypadButton.new()
		p.button_index = n as JoyButton
		return p
	var k := InputEventKey.new()
	k.physical_keycode = int(b) as Key
	return k


func rebind(action: String, event: InputEvent) -> bool:
	if event is InputEventKey:
		bindings[action] = int(event.physical_keycode)
	elif event is InputEventMouseButton:
		bindings[action] = "mouse:%d" % event.button_index
	else:
		return false
	_setup_input()
	save_file()
	return true


func reset_bindings() -> void:
	bindings.clear()
	pad_bindings.clear()
	_setup_input()
	save_file()


func binding_text(action: String) -> String:
	var want_pad := last_device == "pad"
	for e in InputMap.action_get_events(action):
		if want_pad and e is InputEventJoypadButton:
			return pad_text("pad:%d" % e.button_index)
		if want_pad and e is InputEventJoypadMotion:
			return "RT" if e.axis == JOY_AXIS_TRIGGER_RIGHT else "LT"
		if not want_pad and e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
		if not want_pad and e is InputEventMouseButton:
			return {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse", 4: "Wheel up", 5: "Wheel down"}.get(e.button_index, "Mouse %d" % e.button_index)
	return "?"


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		last_device = "pad"
	elif event is InputEventKey or event is InputEventMouseButton:
		last_device = "keys"
	elif event is InputEventScreenTouch:
		last_device = "touch"
