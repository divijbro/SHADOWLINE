class_name Waves
extends RefCounted
## Hold out: everybody on one side against waves of bots that grow. The host runs it and tells the others.

const SQUAD := 4  # bots fill the squad up to this many
const LEAST := 4  # places always kept for attackers, however many people join
const REST := 9.0  # seconds between waves
const BACK := 10.0  # seconds down, while somebody else still stands
const PAY := 12  # coins for each wave held
const HEAVY_EVERY := 4  # waves
const HEAVY_PAY := 20  # more coins for whoever takes a heavy down

var number := 0  # the wave being fought, or the one just held during a rest
var held := 0
var left := 0  # attackers still to take down
var rest := REST
var heavy := 0  # the attacker who is one in this wave, or 0
var _coming := 0  # not on the map yet
var _next := 0.0
var _told := []
# What was last announced here. The host changes the numbers above before it hears its own message.
var _seen := 0
var _seen_held := 0
var _seen_heavy := 0
var _m: ArenaMatch


func _init(m: ArenaMatch) -> void:
	_m = m


static func size(n: int, people := 1) -> int:
	return 3 + 2 * n + (people - 1) * 2


## The bots on your side are never beginners, or an easy match would be hard.
static func squad_skill(base: int) -> int:
	return clampi(base + 1, 1, ArenaMatch.SKILLS.size() - 1)


static func at_once(n: int) -> int:
	return mini(3 + n / 2, 8)


## Attackers are weaker than people at first, and never stronger.
static func health(n: int) -> float:
	return minf(100.0 + 15.0 * n, Arsenal.HEALTH)


## One level below the chosen one at first, then a level more every three waves.
static func heavy_health(people: int) -> float:
	return 600.0 + 200.0 * (people - 1)


static func skill(base: int, n: int) -> int:
	return clampi(base - 1 + (n - 1) / 3, 0, ArenaMatch.SKILLS.size() - 1)


## A new host starts again after the last wave held. Nobody is paid for it twice.
func recall(n: int) -> void:
	number = n
	held = n
	_seen = n
	_seen_held = n


func attackers() -> Array:
	return _m.roster.keys().filter(func(u): return _m.roster[u].team == 1)


func up(team: int) -> int:
	return _m.health.keys().filter(func(u): return _m.roster.has(u) and _m.roster[u].team == team).size()


## Host only.
func run(delta: float) -> void:
	if up(0) == 0:
		_m._check_end()
		return
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			number += 1
			_coming = size(number, _m.humans())
			heavy = 0
	else:
		_next -= delta
		if _coming > 0 and _next <= 0.0 and up(1) < at_once(number):
			for u in attackers():
				if not _m.health.has(u):
					_coming -= 1
					# The heavy one comes last.
					if _coming == 0 and number % HEAVY_EVERY == 0:
						heavy = u
					_next = 0.6
					tell()  # so that everybody knows the wave before its first attacker arrives
					_m._spawn(u)
					break
		if _coming == 0 and up(1) == 0:
			held = number
			rest = REST
			for u in _m.roster:
				if _m.roster[u].team == 0 and not _m.health.has(u):
					_m._spawn(u)
				elif _m.health.has(u):
					_m._calm[u] = 6.0  # health starts coming back at once
			tell()
			_m._check_end()
	tell()


func state() -> Dictionary:
	return {"n": number, "held": held, "left": _coming + up(1), "rest": maxf(rest, 0.0), "heavy": heavy}


func tell() -> void:
	var now := [number, held, _coming + up(1), rest > 0.0, heavy]
	if now != _told:
		_told = now
		Net.event.rpc("wave", state())


## Every device, the host too.
func follow(d: Dictionary) -> void:
	var was := [_seen, _seen_held]
	_seen = int(d.n)
	_seen_held = int(d.held)
	number = _seen
	held = _seen_held
	left = int(d.left)
	rest = float(d.rest)
	heavy = int(d.heavy)
	if heavy and heavy != _seen_heavy:
		Events.streak.emit("Heavy attacker")
	_seen_heavy = heavy
	if _seen_held > was[1]:
		Profile.career.waves = maxi(Profile.career.waves, held)
		_m._earn(PAY)
		Events.streak.emit("Wave %d held" % held)
		Events.notice.emit("Next wave in %d seconds     +%d coins" % [roundi(REST), PAY] if held < _m.config.goal else "+%d coins" % PAY)
	elif _seen > was[0]:
		Events.streak.emit("Last wave" if number == _m.config.goal else "Wave %d" % number)

