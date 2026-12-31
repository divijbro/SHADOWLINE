class_name Daily
extends RefCounted
## The match of the day: one mix of map, rules, guns and sky for each date, the same on every device without a
## server. Winning it pays extra once a day, and more for days in a row.

const PAY := 100
const MORE := 25  # for each day in a row before this one
const MOST := 250
const MODES := ["teams", "zones", "flags", "rounds", "guns", "solo", "waves"]
const ARMS := ["all", "all", "all", "rifles", "snipers", "shotguns", "pistols", "rockets"]
const SKIES := [["morning", "clear"], ["midday", "clear"], ["golden", "clear"], ["sunset", "cloudy"], ["night", "clear"], ["morning", "fog"], ["midday", "heavy_rain"], ["golden", "wind"], ["twilight", "storm"], ["midday", "cloudy"]]


## Days since 1970 by this device's own calendar.
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 12, "minute": 0, "second": 0})) / 86400


static func plan(day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("shadowline %d" % day)
	var maps := ArenaMatch.MAPS.keys()
	# Maps and rules take turns, so that no two days running share either.
	var c := {"map": maps[day * 2 % maps.size()], "mode": MODES[day % MODES.size()], "fighters": 8, "goal": 30, "waves": 6, "flags": 3, "rounds": 4, "minutes": 8, "skill": 1 + rng.randi() % 2, "day": 24}
	c.arms = ARMS[rng.randi() % ARMS.size()] if c.mode in ["teams", "solo", "zones", "rounds"] else "all"
	var sky: Array = SKIES[rng.randi() % SKIES.size()]
	c.time = sky[0]
	c.weather = sky[1]
	c = ArenaMatch.checked(c)
	c.seed = rng.randi() & 0x7fffffff
	c.daily = day
	return c


static func words(c: Dictionary) -> String:
	var out := "%s at %s" % [ArenaMatch.MODES[c.mode], ArenaMatch.MAPS[c.map].title]
	if c.arms != "all":
		out += ", %s" % str(ArenaMatch.ARMS[c.arms][0]).to_lower()
	return out + ". %s, %s." % [Climate.TIME_NAMES[c.time], str(Climate.WEATHER_NAMES[c.weather]).to_lower()]


## What winning pays on a day, given the last day won and how many in a row that made.
static func pay(day: int, last: int, row: int) -> int:
	return mini(PAY + MORE * (row if last == day - 1 else 0), MOST)
