extends Node
## Player profile kept apart from the campaign, so a new game never erases it:
## best ranks, survival records, achievements, and the coins and clothes earned in matches.

const ACHIEVEMENTS := {
	"first_light": ["First light", "Restore the gate breaker"],
	"spinning_up": ["Spinning up", "Restart all three turbines"],
	"dry_feet": ["Dry feet", "Break the three relay nodes"],
	"by_hand": ["By hand", "Finish the campaign"],
	"unseen": ["Never here", "Finish a mission without being spotted"],
	"pacifist": ["Do not disturb", "Finish a mission without shutting down a machine"],
	"top_rank": ["Line engineer, first class", "Earn an S rank"],
	"all_ranked": ["Good record", "Earn an A rank or better in every mission"],
	"decoy": ["Look over there", "Distract a machine with a decoy"],
	"silence": ["Hush", "Shut down a Listener"],
	"collector": ["Paper trail", "Recover five schematics in one campaign"],
	"wave_5": ["Night shift", "Survive five waves of The Long Night"],
	"wave_10": ["Until morning", "Survive ten waves of The Long Night"],
	"photo": ["For the report", "Take a picture in photo mode"],
}
const RANKS := ["C", "B", "A", "S"]

signal unlocked(id: String)
const MOST_COINS := 999999

var path := "user://profile.cfg"
var records: Dictionary = {}
var achieved: Array = []
var tips: Array = []  # tips already seen or no longer needed
var survival := {"wave": 0, "score": 0}
var coins := 0
var career := Career.FRESH.duplicate()
var daily := {"day": 0, "row": 0}  # the last match of the day won, and how many days in a row
var guns := {}  # gun id -> takedowns with it, for mastery
var owned := {"outfit": ["field"], "finish": ["factory"]}
var worn := {"outfit": "field", "finish": "factory"}


func _ready() -> void:
	if Settings.args.has("tool"):
		path = "user://tool_profile.cfg"
	read()
	Events.machine_disabled.connect(func(id: String):
		if id.begins_with("listener"):
			unlock("silence"))
	Events.objective_done.connect(func(id: String):
		var a: String = {"breaker": "first_light", "turbines": "spinning_up", "relays": "dry_feet"}.get(id, "")
		if a:
			unlock(a))


func read() -> void:
	records = {}
	achieved = []
	tips = []
	survival = {"wave": 0, "score": 0}
	coins = 0
	career = Career.FRESH.duplicate()
	daily = {"day": 0, "row": 0}
	guns = {}
	owned = {"outfit": ["field"], "finish": ["factory"]}
	worn = {"outfit": "field", "finish": "factory"}
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return
	var r: Variant = c.get_value("profile", "records", {})
	if r is Dictionary:
		for id in r:
			if r[id] is Dictionary and r[id].get("rank") in RANKS:
				records[id] = {"rank": r[id].rank, "time": float(r[id].get("time", 0.0)), "score": int(r[id].get("score", 0))}
	var a: Variant = c.get_value("profile", "achieved", [])
	if a is Array:
		achieved = a.filter(func(x): return ACHIEVEMENTS.has(x))
	var t: Variant = c.get_value("profile", "tips", [])
	if t is Array:
		tips = t.filter(func(x): return x is String)
	for k in survival:
		var v: Variant = c.get_value("survival", k, 0)
		survival[k] = int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	for k in daily:
		var v: Variant = c.get_value("daily", k, 0)
		daily[k] = maxi(int(v), 0) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	var purse: Variant = c.get_value("locker", "coins", 0)
	coins = clampi(int(purse), 0, MOST_COINS) if typeof(purse) in [TYPE_INT, TYPE_FLOAT] else 0
	guns = Career.checked_guns(c.get_value("career", "guns", {}))
	career = Career.checked(c.get_value("career", "numbers", {}))
	for kind: String in Wardrobe.KINDS:
		var known: Array = Wardrobe.KINDS[kind].map(func(x): return x.id)
		var list: Variant = c.get_value("locker", kind + "_owned", [])
		if list is Array:
			for id in list:
				if id in known and id not in owned[kind]:
					owned[kind].append(id)
		var on: Variant = c.get_value("locker", kind, "")
		if on in owned[kind]:
			worn[kind] = on


func write() -> void:
	var c := ConfigFile.new()
	c.set_value("profile", "records", records)
	c.set_value("profile", "achieved", achieved)
	c.set_value("profile", "tips", tips)
	for k in survival:
		c.set_value("survival", k, survival[k])
	for k in daily:
		c.set_value("daily", k, daily[k])
	c.set_value("locker", "coins", coins)
	c.set_value("career", "numbers", career)
	c.set_value("career", "guns", guns)
	for kind: String in owned:
		c.set_value("locker", kind + "_owned", owned[kind])
		c.set_value("locker", kind, worn[kind])
	c.save(path)


func learned(id: String) -> void:
	if id not in tips:
		tips.append(id)
		write()


func earn(n: int) -> void:
	coins = clampi(coins + n, 0, MOST_COINS)
	write()


## Coins from play also count towards the player's level. Returns the new level when one is reached, or 0.
func play(n: int) -> int:
	var was := Career.level(career.xp)
	career.xp += maxi(n, 0)
	var now := Career.level(career.xp)
	for i in range(was + 1, now + 1):
		n += Career.bonus(i)
	earn(n)
	return now if now > was else 0


## The match of the day was won. Returns what it pays, which is nothing the second time.
func win_daily(day: int) -> int:
	if day <= daily.day:
		return 0
	var n := Daily.pay(day, daily.day, daily.row)
	daily = {"day": day, "row": daily.row + 1 if daily.day == day - 1 else 1}
	write()
	return n


## Counts a takedown with a gun. Returns the mastery rank when a new one is reached, or 0. Saved with the coins.
func practised(id: String) -> int:
	var was := Career.mastery(guns.get(id, 0))
	guns[id] = guns.get(id, 0) + 1
	var now := Career.mastery(guns[id])
	return now if now > was else 0


## Buys a uniform or finish and puts it on. Returns false when there are not enough coins.
func buy(kind: String, id: String) -> bool:
	var item: Dictionary = Wardrobe.KINDS[kind][Wardrobe.index(kind, id)]
	if item.id != id:
		return false
	if id not in owned[kind]:
		if coins < item.price:
			return false
		coins -= item.price
		owned[kind].append(id)
	worn[kind] = id
	write()
	return true


## What the player wears, as the two numbers sent to other players.
func look() -> Array:
	return [Wardrobe.index("outfit", worn.outfit), Wardrobe.index("finish", worn.finish)]


func unlock(id: String) -> void:
	if id in achieved or not ACHIEVEMENTS.has(id):
		return
	achieved.append(id)
	write()
	unlocked.emit(id)


## 100 points, less what being spotted, going down and running late cost.
static func grade(run: Dictionary, par: float) -> Dictionary:
	var late := maxf(float(run.get("time", 0.0)) - par, 0.0) / maxf(par, 1.0)
	var score := 100 - int(run.get("spotted", 0)) * 8 - int(run.get("downs", 0)) * 12 - mini(int(late * 40.0), 40)
	score = maxi(score, 0)
	return {"score": score, "rank": "S" if score >= 92 else "A" if score >= 76 else "B" if score >= 52 else "C"}


## Stores the run if it beats the record. Returns its grade, with "best" set when it did.
func finish_mission(m: Dictionary, run: Dictionary) -> Dictionary:
	var g := grade(run, float(m.get("par", 600.0)))
	var old: Dictionary = records.get(m.id, {})
	g.best = old.is_empty() or g.score > int(old.score) or (g.score == int(old.score) and run.time < old.time)
	if g.best:
		records[m.id] = {"rank": g.rank, "time": float(run.time), "score": g.score}
	if int(run.get("spotted", 0)) == 0 and int(run.get("downs", 0)) == 0:
		unlock("unseen")
	if int(run.get("disabled", 0)) == 0:
		unlock("pacifist")
	if g.rank == "S":
		unlock("top_rank")
	if Campaign.MISSIONS.all(func(x): return records.get(x.id, {}).get("rank", "") in ["A", "S"]):
		unlock("all_ranked")
	write()
	return g


## Returns true when either survival record is beaten.
func finish_survival(wave: int, score: int) -> bool:
	var best: bool = wave > int(survival.wave) or score > int(survival.score)
	survival.wave = maxi(survival.wave, wave)
	survival.score = maxi(survival.score, score)
	write()
	return best
