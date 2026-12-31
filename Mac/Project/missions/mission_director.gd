class_name MissionDirector
extends Node
## Runs one mission: tracks objectives, applies their consequences and writes checkpoints.

var mission: Dictionary
var index := 0
var done_events: Dictionary = {}
var hold_left := 0.0
var finished := false
var _radio: Array = []
var _radio_wait := 0.0
var _alert := 0.0
var _wave := 0.0


func _ready() -> void:
	add_to_group("director")
	Events.interacted.connect(_event)
	Events.area_entered.connect(_event)
	Events.spotted.connect(func(): _tally("spotted"))
	Events.player_down.connect(func(): _tally("downs"))
	Events.machine_disabled.connect(func(_id: String): _tally("disabled"))
	Events.machine_disabled.connect(_event)


func begin(m: Dictionary, checkpoint: Dictionary = {}) -> void:
	mission = m
	index = 0
	if not checkpoint.is_empty():
		index = int(checkpoint.objective)
		for e in checkpoint.events:
			done_events[e] = true
		_load_world(checkpoint.world)
	_start_objective(checkpoint.is_empty() or bool(checkpoint.get("fresh", false)))


## Counts what the mission's rank depends on. It travels with the checkpoint.
func _tally(key: String) -> void:
	SaveGame.state.run[key] = int(SaveGame.state.run.get(key, 0)) + 1


func current() -> Dictionary:
	return mission.objectives[index] if index < mission.objectives.size() else {}


func need(o: Dictionary) -> int:
	return int(o.get("need", o.get("targets", []).size()))


func count(o: Dictionary) -> int:
	var n := 0
	for t in o.get("targets", []):
		if done_events.has(t):
			n += 1
	return n


func remaining_targets() -> Array:
	return current().get("targets", []).filter(func(t): return not done_events.has(t))


func _start_objective(run_start: bool) -> void:
	if index >= mission.objectives.size():
		_finish()
		return
	var o := current()
	for n in get_tree().get_nodes_in_group("interactive"):
		if n.gated and n.id in o.get("targets", []):
			n.set_enabled(true) if n is Device else n.set("enabled", true)
	if o.type == "hold":
		hold_left = o.seconds
		_wave = 0.0
	if run_start:
		_apply(o.get("on_start", {}))
	_announce()
	if o.type != "hold" and count(o) >= need(o):
		_complete()


func _announce() -> void:
	var o := current()
	var detail := ""
	if o.type == "hold":
		detail = "%d s" % ceili(hold_left)
	elif need(o) > 1:
		detail = "%d / %d" % [count(o), need(o)]
	Events.objective_changed.emit(o.text, detail)


func _event(id: String) -> void:
	if id == "" or done_events.has(id) or finished:
		return
	done_events[id] = true
	var o := current()
	if o.is_empty() or not id in o.get("targets", []):
		return
	if o.get("choice", false):
		SaveGame.state.ending = id
	if count(o) >= need(o):
		_complete()
	else:
		Audio.play("objective")
		_announce()
		if o.get("each_checkpoint", false):
			save_checkpoint(false)


func _complete() -> void:
	var o := current()
	_apply(o.get("on_done", {}))
	Events.objective_done.emit(o.id)
	Audio.play("objective")
	index += 1
	_start_objective(true)
	if not finished and (o.get("checkpoint", false) or current().get("checkpoint", false)):
		save_checkpoint(false)


func _apply(e: Dictionary) -> void:
	for c in e.get("power", []):
		Events.circuit_changed.emit(c, true)
	for c in e.get("dark", []):
		Events.circuit_changed.emit(c, false)
	for n in get_tree().get_nodes_in_group("interactive"):
		if n is Door and n.id in e.get("unlock", []):
			n.unlock()
		if n is Door and n.id in e.get("open", []):
			n.unlock(true)
		if n.id in e.get("enable", []):
			n.set_enabled(true) if n is Device else n.set("enabled", true)
	if e.get("wake", false):
		for m in get_tree().get_nodes_in_group("machine"):
			if m is Sentinel and m.asleep:
				m.wake(_player().global_position)
	if e.get("calm", false):
		for m in get_tree().get_nodes_in_group("machine"):
			if m is Sentinel and not m.dead:
				m.shut_down(false)
	for r in e.get("radio", []):
		_radio.append(r)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	if finished or mission.is_empty():
		return
	SaveGame.state.run.time = float(SaveGame.state.run.get("time", 0.0)) + delta
	_radio_wait -= delta
	if _radio and _radio_wait <= 0.0:
		var r: Array = _radio.pop_front()
		_radio_wait = r[2] + 0.35
		Events.radio.emit(r[0], r[1], r[2])
	var o := current()
	if o.get("type", "") == "hold":
		var before := ceili(hold_left)
		hold_left -= delta
		_wave -= delta
		if _wave <= 0.0:
			_wave = 9.0
			for m in get_tree().get_nodes_in_group("machine"):
				if m is Sentinel and m.asleep:
					m.wake(_player().global_position)
				elif m is Sentinel:
					m.investigate(_player().global_position)
		if ceili(hold_left) != before:
			_announce()
		if hold_left <= 0.0:
			_complete()
			return
	var level := 0.0
	for m in get_tree().get_nodes_in_group("machine"):
		level = maxf(level, m.threat())
	if o.get("type", "") == "hold":
		level = 1.0
	_alert = move_toward(_alert, level, delta * (1.5 if level > _alert else 0.18))
	Events.alert_level.emit(_alert)


func save_checkpoint(fresh: bool) -> void:
	var p := _player()
	if p == null or p.state == Player.State.DOWN:
		return
	SaveGame.state.checkpoint = {"mission": mission.id, "objective": index, "events": done_events.keys(), "player": p.save_state(), "world": _save_world(), "fresh": fresh}
	if SaveGame.write():
		Events.checkpoint_reached.emit(current().get("id", ""))


func _key(n: Node) -> String:
	return str(get_parent().get_path_to(n))


func _save_world() -> Dictionary:
	var out := {}
	for n in get_tree().get_nodes_in_group("persist"):
		if get_parent().is_ancestor_of(n):
			out[_key(n)] = n.save_state()
	return out


func _load_world(d: Dictionary) -> void:
	for n in get_tree().get_nodes_in_group("persist"):
		if get_parent().is_ancestor_of(n) and d.has(_key(n)):
			n.load_state(d[_key(n)])


func _finish() -> void:
	if finished:
		return
	finished = true
	Events.alert_level.emit(0.0)
	Events.mission_completed.emit(mission.id)
