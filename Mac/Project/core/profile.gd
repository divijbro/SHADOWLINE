extends Node
## Player profile kept apart from the campaign, so a new game never erases it:
## best ranks, survival records and achievements.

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

var path := "user://profile.cfg"
var records: Dictionary = {}
var achieved: Array = []
var survival := {"wave": 0, "score": 0}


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
	survival = {"wave": 0, "score": 0}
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
	for k in survival:
		var v: Variant = c.get_value("survival", k, 0)
		survival[k] = int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


func write() -> void:
	var c := ConfigFile.new()
	c.set_value("profile", "records", records)
	c.set_value("profile", "achieved", achieved)
	for k in survival:
		c.set_value("survival", k, survival[k])
	c.save(path)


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
