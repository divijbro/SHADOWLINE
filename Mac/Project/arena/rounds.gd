class_name Rounds
extends RefCounted
## Showdown: two teams with one life each. The last side standing takes the round, and everybody starts the next.
## The host runs it and tells the others.

const LONG := 90.0  # seconds a round may take before it goes to the side with more people up
const REST := 5.0  # seconds between two rounds
const LATE := 8.0  # whoever joins after this many seconds waits for the next round
const PAY := 10  # coins for a round won
const HURRY := 30.0  # seconds left when bots stop looking round corners and go for the others

var number := 0
var left := LONG  # of the round, or of the rest between two
var resting := false
var _m: ArenaMatch


func _init(m: ArenaMatch) -> void:
	_m = m


func up(team: int) -> int:
	return _m.units.keys().filter(func(u): return _m.roster.has(u) and _m.roster[u].team == team and is_instance_valid(_m.units[u]) and not _m.units[u].dead).size()


func open() -> bool:
	return not resting and LONG - left < LATE


## Host only.
func begin() -> void:
	number += 1
	resting = false
	left = LONG
	# All of them go first, so that nobody picks a place by where somebody stood in the last round.
	for u in _m.units.values():
		u.dead = true
	_m.health.clear()
	for u in _m.roster:
		_m._spawn(u)
	_m.assault.again()
	_tell("begin", -1)


## Host only, once a step.
func run(delta: float) -> void:
	left -= delta
	if resting:
		if left <= 0.0:
			begin()
		return
	var now := [_standing(0), _standing(1)]
	if now[0] and now[1] and left > 0.0:
		return
	var side := verdict(now, [_strength(0), _strength(1)])
	resting = true
	left = REST
	if side >= 0:
		var sum: Array = _m.points.duplicate()
		sum[side] += 1
		_m.points = sum
	_tell("end", side)
	_m._check_end()


func _standing(team: int) -> int:
	return _m.health.keys().filter(func(u): return _m.roster.has(u) and _m.roster[u].team == team).size()


func _strength(team: int) -> float:
	var sum := 0.0
	for u in _m.health:
		if _m.roster.has(u) and _m.roster[u].team == team:
			sum += _m.health[u]
	return sum


## Who takes a round: more people up, then more health between them. -1 when nothing tells them apart.
static func verdict(standing: Array, strength: Array) -> int:
	for pair in [standing, strength]:
		if pair[0] != pair[1]:
			return 0 if pair[0] > pair[1] else 1
	return -1


## Each side starts at its own end of the map, and they change ends every round.
func end_of(team: int) -> Vector3:
	var ends := ArenaMatch.zone_places(_m._level.spawns)
	return ends[0] if (team + number) % 2 else ends[2]


func state(why := "", side := -1) -> Dictionary:
	return {"n": number, "left": left, "rest": resting, "why": why, "side": side, "points": _m.points}


func _tell(why: String, side: int) -> void:
	Net.event.rpc("round", state(why, side))


## Every device, the host too.
func follow(d: Dictionary) -> void:
	number = d.n
	left = d.left
	resting = d.rest
	_m.points = d.points
	if d.why == "" or not _m.roster.has(_m.me):
		return
	if d.why == "begin":
		Events.streak.emit("Round %d" % number)
		Audio.play("checkpoint", -8.0)
		return
	var ours: bool = d.side == _m.roster[_m.me].team
	Events.streak.emit("Nobody takes the round" if d.side < 0 else "Round won" if ours else "Round lost")
	Audio.play("objective", -8.0, 1.2 if ours else 0.8)
	if ours:
		_m._earn(PAY)
		Events.notice.emit("Round won     +%d coins" % PAY)
