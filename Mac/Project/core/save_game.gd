extends Node
## Campaign save: versioned JSON with a checksum, written atomically with one backup.

const VERSION := 1
var path := "user://campaign.save"
var state: Dictionary = {}


func _ready() -> void:
	read()


static func fresh() -> Dictionary:
	return {"version": VERSION, "mission": 0, "unlocked": 0, "completed": [], "points": 0, "upgrades": {}, "found": [], "checkpoint": {}, "stats": {"time": 0.0, "disabled": 0, "downs": 0}, "run": {}, "ending": "", "started": false}


func has_campaign() -> bool:
	return bool(state.get("started", false))


func begin() -> void:
	state = fresh()
	state.started = true
	write()


func write() -> bool:
	var body := JSON.stringify(state)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		Events.game_saved.emit(false)
		return false
	f.store_string(JSON.stringify({"sum": body.sha256_text(), "body": body}))
	f.close()
	if _parse(tmp).is_empty():
		Events.game_saved.emit(false)
		return false
	if FileAccess.file_exists(path) and not _parse(path).is_empty():
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	var ok := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK
	Events.game_saved.emit(ok)
	return ok


func read() -> bool:
	for p in [path, path + ".bak"]:
		var got := _parse(p)
		if not got.is_empty():
			state = migrate(got)
			return true
	state = fresh()
	return false


static func migrate(old: Dictionary) -> Dictionary:
	var out := fresh()
	for k in out:
		if old.has(k) and (typeof(old[k]) == typeof(out[k]) or (old[k] is float and out[k] is int)):
			out[k] = int(old[k]) if out[k] is int else old[k]
	for k in fresh().stats:
		if not out.stats.has(k):
			out.stats[k] = 0
	out.version = VERSION
	return out


func _parse(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary:
		return {}
	var body: Variant = json.data.get("body")
	if not body is String or body.sha256_text() != json.data.get("sum"):
		return {}
	if json.parse(body) != OK or not json.data is Dictionary:
		return {}
	return json.data if int(json.data.get("version", 0)) <= VERSION else {}


func erase() -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	state = fresh()


# --- progression ---------------------------------------------------------------------------

const UPGRADES := {
	"capacity": {"name": "Deep cells", "text": "+25 charge capacity per level", "cost": [1, 2, 3]},
	"range": {"name": "Focused coil", "text": "+3 m pulse range per level", "cost": [1, 2]},
	"soft": {"name": "Felted soles", "text": "Footsteps carry 25% less per level", "cost": [1, 2]},
	"frame": {"name": "Braced jacket", "text": "+20 resilience per level", "cost": [1, 2, 3]},
	"hold": {"name": "Long discharge", "text": "Machines stay stunned 3 s longer per level", "cost": [2, 2]},
}


func level(id: String) -> int:
	return int(state.upgrades.get(id, 0))


func next_cost(id: String) -> int:
	var costs: Array = UPGRADES[id].cost
	return costs[level(id)] if level(id) < costs.size() else -1


func buy(id: String) -> bool:
	var c := next_cost(id)
	if c < 0 or int(state.points) < c:
		return false
	state.points = int(state.points) - c
	state.upgrades[id] = level(id) + 1
	return write()


func collect(id: String) -> bool:
	if id in state.found:
		return false
	state.found.append(id)
	state.points = int(state.points) + 1
	return true
