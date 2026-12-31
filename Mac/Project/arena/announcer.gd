class_name Announcer
extends RefCounted
## Watches the score and the clock, and says when something important changed. Each device runs its own, so
## everybody hears it from their side.

const REST := 10.0  # seconds between two lead changes, so a close match does not chatter
const EARLY := 3  # points before anybody is called the leader

var _lead := 0  # 1: we lead, -1: they lead, 0: nobody has yet
var _rest := 0.0
var _said := {}


## What to announce now: [text, true when it is good or neutral], or an empty list.
func run(delta: float, m: ArenaMatch) -> Array:
	_rest -= delta
	if m.over or m.practice() or not m.roster.has(m.me):
		return []
	if m.hold:
		var up := m.roster.keys().filter(func(u): return not m.attacker(u) and m.units.has(u) and not m.units[u].dead)
		if up == [m.me] and m.hold.rest <= 0.0 and not _said.has(m.hold.number):
			_said[m.hold.number] = true
			return ["You are the last one standing", false]
		return []
	if m.rounds and not m.rounds.resting and not _said.has(m.rounds.number) and not m.units[m.me].dead:
		var ours: int = m.roster[m.me].team
		if m.rounds.up(ours) == 1 and m.rounds.up(1 - ours) > 0 and m.rounds.left < Rounds.LONG - 3.0 and m.roster.values().filter(func(r): return r.team == ours).size() > 1:
			_said[m.rounds.number] = true
			return ["You are the last one standing", false]
	var s := m.scores()
	var goal: int = m.config.goal
	var close := maxi(roundi(goal * 0.1), 1)
	for side in 2:
		var left: int = goal - s[side]
		if left > 0 and left <= close and not _said.has(side):
			_said[side] = true
			if m.config.mode == "guns":
				return ["You are on the last gun", true] if side == 0 else ["Someone is on the last gun", false]
			var who := ("Your team needs" if side == 0 else "They need") if m.teams() else ("You need" if side == 0 else "Someone needs")
			return ["%s %d more to win" % [who, left], side == 0]
	for t: int in [60, 10]:
		if m.time_left <= t and m.time_left > t - 5 and not _said.has("t%d" % t):
			_said["t%d" % t] = true
			return ["One minute left" if t == 60 else "Ten seconds left", true]
	var now := signi(s[0] - s[1])
	if now != 0 and now != _lead and maxi(s[0], s[1]) >= EARLY and _rest <= 0.0:
		var first := _lead == 0
		_lead = now
		_rest = REST
		var us := "Your team" if m.teams() else "You"
		if now > 0:
			return [("%s took the lead" % us), true]
		if m.teams():
			return ["They took the lead", false]
		if not first:
			return ["You lost the lead", false]
	return []
