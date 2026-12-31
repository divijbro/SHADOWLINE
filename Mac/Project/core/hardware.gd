class_name Hardware
extends RefCounted
## Reads the machine's capabilities and recommends a graphics preset.
## recommend() is pure, so tests can feed it any machine.

const PRESETS: Array[String] = ["mobile_low", "mobile_medium", "mobile_high", "desktop_low", "desktop_medium", "desktop_high", "desktop_ultra"]
const VIRTUAL_GPU: Array[String] = ["llvmpipe", "softpipe", "swiftshader", "software", "lavapipe", "basic render", "microsoft basic", "vmware", "svga3d", "virtualbox", "vbox", "virgl", "virtio", "parallels", "qxl", "paravirtual", "hyper-v", "hyperv", "gdi generic", "remote display", "citrix"]


static func detect() -> Dictionary:
	var rd := RenderingServer.get_rendering_device()
	return {
		"os": OS.get_name(),
		"mobile": OS.has_feature("mobile"),
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_type": RenderingServer.get_video_adapter_type(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"method": RenderingServer.get_current_rendering_method(),
		"has_rd": rd != null,
		"cpu": OS.get_processor_name(),
		"cores": OS.get_processor_count(),
		"memory_mb": int(OS.get_memory_info().get("physical", 0) / 1048576),
		"model": OS.get_model_name(),
	}


static func is_virtual(hw: Dictionary) -> bool:
	if int(hw.get("gpu_type", 0)) in [RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		return true
	var text := (str(hw.get("gpu", "")) + " " + str(hw.get("gpu_vendor", "")) + " " + str(hw.get("model", ""))).to_lower()
	for word in VIRTUAL_GPU:
		if text.contains(word):
			return true
	return false


## Scores GPU class first, then lets CPU, memory and graphics API pull the result down.
static func recommend(hw: Dictionary) -> String:
	if is_virtual(hw):
		return "mobile_low"
	var cores := int(hw.get("cores", 4))
	var mem := int(hw.get("memory_mb", 8192))
	var modern := str(hw.get("method", "forward_plus")) != "gl_compatibility"
	if bool(hw.get("mobile", false)):
		if not modern or cores < 6 or mem < 3500:
			return "mobile_low"
		return "mobile_high" if mem >= 5200 else "mobile_medium"
	var tier := gpu_tier(hw)
	if cores < 4:
		tier = mini(tier, 0)
	elif cores < 6:
		tier = mini(tier, 2)
	if mem > 0 and mem < 7000:
		tier = mini(tier, 0)
	elif mem < 12000:
		tier = mini(tier, 1)
	if not modern:
		tier = mini(tier, 0)
	return PRESETS[3 + clampi(tier, 0, 3)]


## Pixels each preset is meant to fill. A 4K or 5K screen would otherwise ask a small GPU for four to seven
## times the work of a 1080p one.
const PIXELS := {"mobile_low": 0.65e6, "mobile_medium": 1.1e6, "mobile_high": 2.1e6, "desktop_low": 1.3e6, "desktop_medium": 2.3e6, "desktop_high": 5.0e6, "desktop_ultra": 9.0e6}


static func fitting_scale(preset: String, scale: float, window: Vector2i, gpu := "") -> float:
	var full := maxf(float(window.x) * window.y, 1.0)
	var most: float = PIXELS[preset]
	# The screen of a MacBook has twice the pixels of the 1080p that High was measured with.
	if gpu.to_lower().contains("apple m") and not ["pro", "max", "ultra"].any(func(k): return gpu.to_lower().contains(k)):
		most = minf(most, 2.6e6)
	return clampf(minf(scale, sqrt(most / full)), 0.35, 1.0)


## 0 low, 1 medium, 2 high, 3 ultra.
static func gpu_tier(hw: Dictionary) -> int:
	var gpu := str(hw.get("gpu", "")).to_lower()
	if gpu.contains("apple m"):
		if gpu.contains("max") or gpu.contains("ultra"):
			return 3
		# High holds 60 frames a second on an M5 at 1080p for a whole match. Older plain ones were not measured.
		return 2 if gpu.contains("pro") or int(gpu.get_slice("apple m", 1)) >= 5 else 1
	var number := _model_number(gpu)
	if gpu.contains("rtx"):
		return 3 if number % 100 >= 70 or number >= 4060 else 2
	if gpu.contains("gtx"):
		return 1 if number >= 1060 else 0
	if gpu.contains("radeon rx") or gpu.contains(" rx "):
		return 3 if number >= 6800 else 2 if number >= 5600 and number < 10000 else 1
	if gpu.contains("arc") and not gpu.contains("graphics)"):
		return 2 if number >= 750 else 1
	if int(hw.get("gpu_type", 0)) == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return 1
	return 0


static func _model_number(text: String) -> int:
	var rx := RegEx.create_from_string("\\d{3,5}")
	var m := rx.search(text)
	return int(m.get_string()) if m else 0
