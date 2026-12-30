class_name Career
extends RefCounted
## A player's level and lifetime numbers. Levels come from the same play that earns coins, change nothing
## in a match, and pay a few coins when reached.

const TITLES := [[1, "Recruit"], [3, "Runner"], [6, "Regular"], [10, "Marksman"], [15, "Veteran"], [22, "Captain"], [30, "Ace"], [45, "Legend"]]
const TOP := 99
const FRESH := {"xp": 0, "kills": 0, "heads": 0, "matches": 0, "wins": 0, "streak": 0}


## Experience needed to reach a level.
static func start(level: int) -> int:
	return 60 * level * (level - 1)


static func level(xp: int) -> int:
	var n := 1
	while n < TOP and xp >= start(n + 1):
		n += 1
	return n


## How far into the current level, 0 to 1.
static func progress(xp: int) -> float:
	var n := level(xp)
	return 1.0 if n >= TOP else float(xp - start(n)) / float(start(n + 1) - start(n))


static func title(n: int) -> String:
	var out := ""
	for t in TITLES:
		if n >= t[0]:
			out = t[1]
	return out


## Coins for reaching a level.
static func bonus(n: int) -> int:
	return 25 + 5 * mini(n, 35)


## Reads saved numbers. Anything missing or damaged starts again from nothing.
static func checked(saved: Variant) -> Dictionary:
	var out := FRESH.duplicate()
	if saved is Dictionary:
		for k: String in out:
			var v: Variant = saved.get(k)
			if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(v):
				out[k] = clampi(int(v), 0, 99999999)
	return out


## The level, its title and a bar to the next one.
static func badge(width := 420.0) -> Control:
	var n := level(Profile.career.xp)
	var v := UiKit.column(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(UiKit.text("Level %d     %s" % [n, title(n)], 21, UiKit.AMBER, 0.2))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(width, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		bar.draw_rect(Rect2(0, 0, width, 6), Color(1, 1, 1, 0.16))
		bar.draw_rect(Rect2(0, 0, width * progress(Profile.career.xp), 6), UiKit.AMBER))
	v.add_child(bar)
	return v
