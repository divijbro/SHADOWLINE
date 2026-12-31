class_name Flags
extends RefCounted
## Capture the flag: each team keeps one. Take theirs, carry it to where yours stands, and that is a point.
## The host runs it and tells the others whenever something changes.

const REACH := 1.7  # metres, to take or return a flag
const HOME := 2.4  # metres from the stand, to score
const LIE := 20.0  # seconds a dropped flag waits before it goes home by itself
const TOUGH := 0.65  # share of the damage that reaches whoever carries a flag
const PAY := 40  # coins for a capture
const RETURN_PAY := 10
const DEFENDERS := 3  # one bot in this many stays near its own flag

var homes: Array[Vector3] = []
var holder := [0, 0]  # who carries each team's flag, or 0
var home := [true, true]
var at: Array[Vector3] = []  # where each flag is, or was last seen
var poles: Array[MatchFlag] = []
var seen := {}  # host only: how often each thing happened, for the tests
var _wait := [0.0, 0.0]
var _m: ArenaMatch


func _init(m: ArenaMatch, level: Level) -> void:
	_m = m
	var far := ArenaMatch.zone_places(level.spawns)
	homes = [far[0], far[2]]
	at = homes.duplicate()
	for t in 2:
		var pole := MatchFlag.new()
		pole.flags = self
		pole.arena = m
		pole.team = t
		level.add_child(pole)
		poles.append(pole)


## Host only.
func run(delta: float) -> void:
	for t in 2:
		if holder[t]:
			if _m.health.has(holder[t]) and _m.units.has(holder[t]):
				at[t] = _m.units[holder[t]].global_position
				if _flat(at[t], homes[1 - t]) < HOME and absf(at[t].y - homes[1 - t].y) < 2.0:
					var by: int = holder[t]
					var sum: Array = _m.points.duplicate()
					sum[1 - t] += 1
					_send_home(t)
					_tell("captured", t, by, sum)
					_m._check_end()
					if _m.over:
						return
			else:
				var by: int = holder[t]
				holder[t] = 0
				_wait[t] = LIE
				at[t] = _ground(at[t])
				# Nobody could reach it down there.
				if at[t].y < -5.0:
					_send_home(t)
				_tell("home" if home[t] else "dropped", t, by, _m.points)
			continue
		if not home[t]:
			_wait[t] -= delta
			if _wait[t] <= 0.0:
				_send_home(t)
				_tell("home", t, 0, _m.points)
				continue
		for uid in _m.health:
			if not _m.units.has(uid) or not _m.roster.has(uid):
				continue
			var p: Vector3 = _m.units[uid].global_position
			if _flat(p, at[t]) > REACH or absf(p.y - at[t].y) > 2.0:
				continue
			if _m.roster[uid].team != t:
				holder[t] = uid
				home[t] = false
				_tell("taken", t, uid, _m.points)
				break
			elif not home[t]:
				_send_home(t)
				_tell("returned", t, uid, _m.points)
				break


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _send_home(t: int) -> void:
	holder[t] = 0
	home[t] = true
	at[t] = homes[t]


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 30.0, 1)
	var hit := _m._level.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3(p.x, -99.0, p.z)


func state(why := "", of := 0, by := 0, points: Array = []) -> Dictionary:
	return {"holder": holder.duplicate(), "home": home.duplicate(), "at": at.duplicate(), "points": points if points else _m.points, "why": why, "of": of, "by": by}


func _tell(why: String, of: int, by: int, points: Array) -> void:
	seen[why] = seen.get(why, 0) + 1
	Net.event.rpc("flags", state(why, of, by, points))


## Every device, the host too.
func follow(d: Dictionary) -> void:
	holder = d.holder
	home = d.home
	at.assign(d.at)
	_m.points = d.points
	if d.why == "" or not _m.roster.has(_m.me):
		return
	var ours: bool = _m.roster[_m.me].team == d.of
	var who: String = "You" if d.by == _m.me else str(_m.roster[d.by].name) if _m.roster.has(d.by) else ""
	match d.why:
		"taken":
			Events.notice.emit("%s took %s flag" % [who, "your" if ours else "their"] + ("     Bring it home. You take less damage" if d.by == _m.me else ""))
			Audio.play("alert" if ours else "checkpoint", -10.0)
		"dropped":
			Events.notice.emit("%s flag was dropped" % ("Your" if ours else "Their"))
		"returned":
			Events.notice.emit("%s returned %s flag" % [who, "your" if ours else "their"] + ("     +%d coins" % RETURN_PAY if d.by == _m.me else ""))
			if d.by == _m.me:
				_m._earn(RETURN_PAY)
		"home":
			Events.notice.emit("%s flag is back" % ("Your" if ours else "Their"))
		"captured":
			Events.streak.emit("They scored" if ours else "Flag captured")
			Audio.play("objective", -8.0, 0.8 if ours else 1.2)
			if d.by == _m.me:
				_m.mine.flags += 1
				_m._earn(PAY)
				_m._goals()
				Events.notice.emit("You brought it home     +%d coins" % PAY)


## Where a flag is right now, on any device.
func place(t: int) -> Vector3:
	if holder[t] and _m.units.has(holder[t]):
		return _m.units[holder[t]].global_position
	return at[t]


func carrying(uid: int) -> bool:
	return uid != 0 and uid in holder


func guards(uid: int) -> bool:
	return (uid >> 1) % DEFENDERS == DEFENDERS - 1


## Where a bot with nobody in sight should go.
func errand(uid: int, rng: RandomNumberGenerator) -> Vector3:
	var t: int = _m.roster[uid].team
	var guard := guards(uid)
	if holder[1 - t] == uid:
		return homes[t]
	if not home[t] and (guard or holder[t] == 0 or rng.randf() < 0.5):
		return place(t)
	var near := Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
	if holder[1 - t]:
		return place(1 - t) + near
	if guard:
		return homes[t] + near * 1.7
	return at[1 - t]
