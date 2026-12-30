class_name Climate
extends RefCounted
## Time of day and weather as pure arithmetic: a plan and a match time go in, the whole look of the sky
## comes out. The host sends the plan once and its match clock with every snapshot, so all players see the
## same sun, clouds, rain and lightning without any extra messages.

const TIMES := {"morning": 7.6, "midday": 12.0, "golden": 16.9, "sunset": 17.85, "twilight": 18.6, "night": 22.5}
const TIME_NAMES := {"morning": "Morning", "midday": "Midday", "golden": "Golden hour", "sunset": "Sunset", "twilight": "Twilight", "night": "Night"}
## Minutes of play for a full day. Zero keeps the time still.
const DAYS := {0: "Stands still", 48: "Slow", 24: "Normal", 12: "Fast"}
## cover: share of sky under cloud. grey: how flat and dark the cloud is. rain, mist, wind and storm: 0 to 1.
const WEATHER := {
	"clear": {"cover": 0.18, "grey": 0.0, "rain": 0.0, "mist": 0.0, "wind": 0.25, "storm": 0.0},
	"cloudy": {"cover": 0.50, "grey": 0.15, "rain": 0.0, "mist": 0.03, "wind": 0.35, "storm": 0.0},
	"overcast": {"cover": 0.92, "grey": 0.60, "rain": 0.0, "mist": 0.10, "wind": 0.35, "storm": 0.0},
	"light_rain": {"cover": 0.95, "grey": 0.68, "rain": 0.38, "mist": 0.18, "wind": 0.40, "storm": 0.0},
	"heavy_rain": {"cover": 1.0, "grey": 0.85, "rain": 1.0, "mist": 0.34, "wind": 0.65, "storm": 0.0},
	"fog": {"cover": 0.80, "grey": 0.45, "rain": 0.0, "mist": 1.0, "wind": 0.10, "storm": 0.0},
	"wind": {"cover": 0.45, "grey": 0.15, "rain": 0.0, "mist": 0.0, "wind": 1.0, "storm": 0.0},
	"storm": {"cover": 1.0, "grey": 1.0, "rain": 0.9, "mist": 0.26, "wind": 0.9, "storm": 1.0},
}
const WEATHER_NAMES := {"changing": "Changing", "clear": "Clear", "cloudy": "Partly cloudy", "overcast": "Overcast", "light_rain": "Light rain", "heavy_rain": "Heavy rain", "fog": "Fog", "wind": "Windy", "storm": "Thunderstorm"}
## What may follow what, so weather never jumps from blue sky to a downpour.
const NEXT := {
	"clear": ["cloudy", "wind", "cloudy", "fog"], "cloudy": ["clear", "overcast", "light_rain", "wind"], "overcast": ["light_rain", "cloudy", "heavy_rain", "fog"],
	"light_rain": ["heavy_rain", "cloudy", "overcast", "storm"], "heavy_rain": ["storm", "light_rain", "overcast"], "fog": ["overcast", "clear", "cloudy"],
	"wind": ["cloudy", "clear", "light_rain"], "storm": ["heavy_rain", "light_rain"],
}
const FIRST := ["clear", "cloudy", "cloudy", "wind", "overcast"]
const SPELL := 95.0  # seconds from one kind of weather to the next
const TURN := 40.0  # seconds a change takes
const FLASH_SLOT := 9.0  # at most one lightning strike in each stretch of this many seconds
const SUN_TILT := 0.62  # how far the sun's path leans from the zenith

## Colours by height of the sun, from deep night to noon.
const KEYS: Array[Dictionary] = [
	{"h": -0.32, "zenith": Color(0.026, 0.044, 0.105), "horizon": Color(0.070, 0.105, 0.185), "glow": Color(0.10, 0.14, 0.30), "glow_k": 0.0, "sun": Color(1.0, 0.35, 0.12), "power": 0.0, "ambient": Color(0.40, 0.52, 0.78), "lift": 0.62, "fog": Color(0.062, 0.090, 0.160), "expose": 1.50},
	{"h": -0.10, "zenith": Color(0.055, 0.105, 0.250), "horizon": Color(0.36, 0.25, 0.32), "glow": Color(0.95, 0.34, 0.20), "glow_k": 0.55, "sun": Color(1.0, 0.36, 0.14), "power": 0.0, "ambient": Color(0.40, 0.48, 0.76), "lift": 0.80, "fog": Color(0.175, 0.165, 0.250), "expose": 1.40},
	{"h": 0.02, "zenith": Color(0.090, 0.190, 0.430), "horizon": Color(0.66, 0.50, 0.42), "glow": Color(1.0, 0.50, 0.20), "glow_k": 0.95, "sun": Color(1.0, 0.56, 0.30), "power": 0.92, "ambient": Color(0.50, 0.57, 0.70), "lift": 1.00, "fog": Color(0.42, 0.36, 0.36), "expose": 1.36},
	{"h": 0.16, "zenith": Color(0.095, 0.255, 0.580), "horizon": Color(0.78, 0.66, 0.54), "glow": Color(1.0, 0.62, 0.28), "glow_k": 0.80, "sun": Color(1.0, 0.72, 0.42), "power": 2.30, "ambient": Color(0.55, 0.66, 0.76), "lift": 1.25, "fog": Color(0.60, 0.56, 0.47), "expose": 1.30},
	{"h": 0.42, "zenith": Color(0.080, 0.270, 0.670), "horizon": Color(0.60, 0.74, 0.90), "glow": Color(1.0, 0.86, 0.66), "glow_k": 0.30, "sun": Color(1.0, 0.90, 0.74), "power": 3.30, "ambient": Color(0.56, 0.70, 0.86), "lift": 1.12, "fog": Color(0.54, 0.65, 0.78), "expose": 1.10},
	{"h": 0.85, "zenith": Color(0.065, 0.250, 0.670), "horizon": Color(0.58, 0.75, 0.93), "glow": Color(1.0, 0.94, 0.84), "glow_k": 0.18, "sun": Color(1.0, 0.960, 0.88), "power": 3.50, "ambient": Color(0.57, 0.71, 0.88), "lift": 1.12, "fog": Color(0.54, 0.67, 0.81), "expose": 1.06},
]


## A plan from menu choices, or from another machine, forced into range.
static func plan(c: Dictionary) -> Dictionary:
	var out := {"time": "golden", "day": 24, "weather": "changing", "seed": 1}
	if str(c.get("time", "")) in TIMES:
		out.time = str(c.time)
	if c.get("day") is int or c.get("day") is float:
		out.day = clampi(int(c.day), 0, 240)
	if str(c.get("weather", "")) in WEATHER_NAMES:
		out.weather = str(c.weather)
	if c.get("seed") is int or c.get("seed") is float:
		out.seed = clampi(int(c.seed), 0, 0x7fffffff)
	return out


static func hour_at(p: Dictionary, t: float) -> float:
	var h: float = TIMES[p.time]
	return fposmod(h + (t / (p.day * 60.0) * 24.0 if p.day > 0 else 0.0), 24.0)


## Towards the sun. It rises at six on one side, passes behind at noon and sets at eighteen on the other.
static func sun_at(hour: float, turn: float) -> Vector3:
	var a := (hour - 6.0) / 12.0 * PI
	return Vector3(cos(a), sin(a) * cos(SUN_TILT), sin(a) * sin(SUN_TILT)).rotated(Vector3.UP, turn)


static func moon_at(hour: float, turn: float) -> Vector3:
	var a := (hour - 17.2) / 13.6 * PI
	return Vector3(cos(a), sin(a) * cos(0.75), sin(a) * sin(0.75)).rotated(Vector3.UP, turn - 0.35)


## The kinds of weather in order. Drawn from the seed, so every machine gets the same list.
static func spell(p: Dictionary, n: int) -> String:
	if p.weather != "changing":
		return p.weather
	var r := RandomNumberGenerator.new()
	r.seed = p.seed
	var now: String = FIRST[r.randi() % FIRST.size()]
	for i in clampi(n, 0, 400):
		now = NEXT[now][r.randi() % NEXT[now].size()]
	return now


static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = a[key].lerp(b[key], k) if a[key] is Color else lerpf(a[key], b[key], k)
	return out


static func weather_at(p: Dictionary, t: float) -> Dictionary:
	if p.weather != "changing":
		return WEATHER[p.weather]
	t = maxf(t, 0.0)
	var n := int(t / SPELL)
	var into := t - n * SPELL
	var now: Dictionary = WEATHER[spell(p, n)]
	if into < SPELL - TURN:
		return now
	return _mix(now, WEATHER[spell(p, n + 1)], smoothstep(0.0, 1.0, (into - SPELL + TURN) / TURN))


## How wet the ground is: it soaks quickly and dries over a minute or so.
static func wet_at(p: Dictionary, t: float) -> float:
	if p.weather != "changing":
		return clampf(WEATHER[p.weather].rain * 1.6 + (0.25 if p.weather == "fog" else 0.0), 0.0, 1.0)
	var wet := 0.0
	for i in 7:
		var ago := i * 12.0
		wet = maxf(wet, weather_at(p, t - ago).rain * 1.6 * (1.0 - ago / 80.0))
	return clampf(wet, 0.0, 1.0)


## The strike for this moment, if there is one: how long ago it fell, which way, and how far off.
static func strike_at(p: Dictionary, t: float) -> Dictionary:
	var n := int(t / FLASH_SLOT)
	for slot in [n, n - 1]:
		if slot < 0:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash([p.seed, slot, "strike"])
		var at: float = (slot + r.randf_range(0.05, 0.75)) * FLASH_SLOT
		if at > t or weather_at(p, at).storm < r.randf_range(0.25, 1.30):
			continue
		return {"slot": slot, "ago": t - at, "bearing": r.randf() * TAU, "far": r.randf_range(300.0, 1500.0)}
	return {}


static func flash(ago: float) -> float:
	if ago > 0.55:
		return 0.0
	# A strike flickers two or three times, but never fast enough to be a strobe.
	return exp(-ago * 11.0) + 0.55 * exp(-absf(ago - 0.26) * 20.0)


## Everything the picture needs at match time t. turn: which way this map's sunrise faces, in radians.
static func at(p: Dictionary, t: float, turn := 0.0) -> Dictionary:
	var hour := hour_at(p, t)
	var sun := sun_at(hour, turn)
	var k := 0
	while k < KEYS.size() - 2 and sun.y > KEYS[k + 1].h:
		k += 1
	var s := _mix(KEYS[k], KEYS[k + 1], smoothstep(0.0, 1.0, clampf((sun.y - KEYS[k].h) / (KEYS[k + 1].h - KEYS[k].h), 0.0, 1.0)))
	var w := weather_at(p, t)
	s.merge(w, true)
	# Mornings are cooler and hazier than evenings with the sun at the same height.
	var dawn: float = smoothstep(4.5, 6.5, hour) * (1.0 - smoothstep(8.2, 10.5, hour))
	s.zenith = s.zenith.lerp(Color(0.24, 0.36, 0.56), dawn * 0.35)
	s.horizon = s.horizon.lerp(Color(0.74, 0.66, 0.68), dawn * 0.40)
	s.sun = s.sun.lerp(Color(1.0, 0.82, 0.70), dawn * 0.45)
	s.fog = s.fog.lerp(Color(0.62, 0.60, 0.65), dawn * 0.45)
	# Cloud takes the colour out of the sky and most of the sun with it.
	var bright: float = s.horizon.get_luminance()
	var dull := Color(0.92, 0.97, 1.06) * bright * lerpf(0.95, 0.52, w.grey)
	var veil: float = smoothstep(0.45, 1.0, w.cover) * (0.35 + 0.65 * smoothstep(0.1, 0.7, w.grey))
	s.zenith = s.zenith.lerp(dull * 0.72, veil * 0.9)
	s.horizon = s.horizon.lerp(dull, veil * 0.8)
	s.fog = s.fog.lerp(Color(0.92, 0.97, 1.05) * s.fog.get_luminance() * lerpf(1.0, 0.72, w.grey), veil * 0.75)
	s.ambient = s.ambient.lerp(Color(0.62, 0.67, 0.74), veil * 0.6)
	# An overcast sky is one large soft lamp: shadows go, but the ground stays readable.
	s.lift *= lerpf(1.0, 1.42, veil) * lerpf(1.0, 0.88, w.grey)
	s.glow_k *= 1.0 - veil * 0.85
	# Cloud takes the moon away too. The land keeps enough light to play in, whatever the weather.
	var gloom: float = veil * (1.0 - smoothstep(-0.05, 0.28, sun.y))
	s.lift *= 1.0 + gloom * 1.7
	s.fog = s.fog * (1.0 + gloom * 1.1)
	s.power *= 1.0 - veil * 0.93
	var moon := moon_at(hour, turn)
	var night: float = 1.0 - smoothstep(-0.20, -0.04, sun.y)
	s.moon_dir = moon
	s.moon = night * smoothstep(0.0, 0.18, moon.y) * (1.0 - veil * 0.85)
	s.stars = (1.0 - smoothstep(-0.24, -0.06, sun.y)) * (1.0 - veil)
	s.hour = hour
	s.sun_dir = sun
	s.night = night
	# Lamps come on at dusk, and in weather dark enough to need them.
	s.dark = maxf(1.0 - smoothstep(-0.02, 0.10, sun.y), w.grey * 0.75 * (1.0 - smoothstep(0.35, 0.8, sun.y)))
	s.wet = wet_at(p, t)
	s.dawn = dawn
	# Fog per metre. The same for every player at every quality level.
	s.haze = 0.0016 + dawn * 0.0026 + (0.0012 if sun.y < 0.12 else 0.0) + w.mist * 0.024 + w.rain * 0.0035
	s.erase("h")
	return s


## How far anyone can make out a person, in metres. Bots obey it too.
static func sight(s: Dictionary) -> float:
	return clampf(2.2 / s.haze, 45.0, 200.0) * lerpf(1.0, 0.72, s.night)
