class_name Challenges
extends RefCounted
## Three small goals for each match, picked by its seed. They pay coins and only count this device's player.

# "free" goals need a free choice of guns.
const ALL := [
	{"id": "kills", "text": "Take down %d enemies", "need": 6, "pay": 30},
	{"id": "heads", "text": "Land %d headshot takedowns", "need": 2, "pay": 30},
	{"id": "streak", "text": "Take down %d in one life", "need": 3, "pay": 30},
	{"id": "doubles", "text": "Take down two enemies within four seconds", "need": 1, "pay": 35},
	{"id": "dealt", "text": "Deal %d damage", "need": 1500, "pay": 25},
	{"id": "far", "text": "Take down an enemy more than 25 metres away", "need": 1, "pay": 30},
	{"id": "frags", "text": "Take down an enemy with a grenade", "need": 1, "pay": 40, "not": "guns", "free": true},
	{"id": "kits", "text": "Pick up %d medical kits", "need": 2, "pay": 20},
	{"id": "kinds", "text": "Get takedowns with %d different guns", "need": 3, "pay": 35, "free": true},
	{"id": "slides", "text": "Take down an enemy during or just after a slide", "need": 1, "pay": 40},
	{"id": "barrels", "text": "Take down an enemy with a fuel barrel", "need": 1, "pay": 40},
	{"id": "zones", "text": "Capture %d zones", "need": 3, "pay": 30, "only": "zones"},
	{"id": "flags", "text": "Bring their flag home", "need": 1, "pay": 40, "only": "flags"},
]
const COUNT := 3


static func pick(mode: String, arms: String, seed_: int) -> Array[Dictionary]:
	if mode == "practice":
		return []
	var pool := ALL.filter(func(c: Dictionary) -> bool: return c.get("not", "") != mode and c.get("only", mode) == mode and (arms == "all" or not c.get("free", false)))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out: Array[Dictionary] = []
	while out.size() < COUNT and not pool.is_empty():
		var c: Dictionary = pool.pop_at(rng.randi() % pool.size()).duplicate()
		c.done = false
		out.append(c)
	return out


static func text(c: Dictionary) -> String:
	return c.text % c.need if "%d" in c.text else c.text


## What has been reached so far, never more than what is needed.
static func progress(c: Dictionary, did: Dictionary) -> int:
	var v: Variant = did.get(c.id, 0)
	return mini(v.size() if v is Dictionary else int(v), c.need)


## Marks what was just reached and returns it.
static func reached(goals: Array[Dictionary], did: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in goals:
		if not c.done and progress(c, did) >= c.need:
			c.done = true
			out.append(c)
	return out


## The list as rows of text, for the pause menu and the final screen.
static func rows(goals: Array[Dictionary], did: Dictionary) -> VBoxContainer:
	var v := UiKit.column(2)
	for c in goals:
		v.add_child(UiKit.text("%s     %s" % [text(c), "done, +%d coins" % c.pay if c.done else "%d of %d, %d coins" % [progress(c, did), c.need, c.pay]], 18, UiKit.AMBER if c.done else UiKit.INK))
	return v
