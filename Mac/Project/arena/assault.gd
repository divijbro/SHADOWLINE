class_name Assault
extends RefCounted
## Bots of one side who go for the enemy together: some straight on, some from another direction, and all at once.
## The host runs it, for both sides alike.

const AGAIN := 9.0  # seconds between two plans of one side
const BEFORE := 17.0  # metres from the enemy where they wait for each other
const WAIT := 9.0  # seconds nobody waits longer than
const LEAST := 2

static var sides := [true, true]  # which sides plan, so that tests can measure what it is worth

var made := [0, 0]
var _m: ArenaMatch
var _plan: Array[Dictionary] = [{}, {}]
var _rest := [1.0, 1.0]


func _init(m: ArenaMatch) -> void:
	_m = m


## Everybody starts together, which is the best moment to plan.
func again() -> void:
	_plan = [{}, {}]
	_rest = [1.0, 1.0]


func run(delta: float) -> void:
	for t in 2:
		if not sides[t]:
			continue
		if _plan[t]:
			_follow(t, delta)
			continue
		_rest[t] -= delta
		if _rest[t] <= 0.0:
			_rest[t] = 1.5
			_begin(t)


func _free(t: int) -> Array:
	return _m.units.values().filter(func(u): return u is Fighter and u.driven and not u.dead and _m.roster.has(u.uid) and _m.roster[u.uid].team == t and u.idle())


func _begin(t: int) -> void:
	var who := _free(t)
	if who.size() < LEAST:
		return
	var middle := Vector3.ZERO
	for u in who:
		middle += u.global_position / who.size()
	var foe := 0
	for u in _m.units:
		if _m.roster.has(u) and _m.roster[u].team != t and not _m.units[u].dead and (foe == 0 or _m.units[u].global_position.distance_to(middle) < _m.units[foe].global_position.distance_to(middle)):
			foe = u
	if foe == 0:
		return
	var goal: Vector3 = _m.units[foe].global_position
	who.sort_custom(func(a, b): return a.global_position.distance_to(goal) < b.global_position.distance_to(goal))
	who = who.slice(0, 5)
	var straight: Vector3 = who[0].short_of(goal, BEFORE)
	var round_: Vector3 = who[-1].way_round(goal)
	var at := {}
	for i in who.size():
		var spot := round_ if i % 2 and round_ != Vector3.INF else straight
		at[who[i].uid] = spot
		who[i].order(spot + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), WAIT + 2.0)
	_plan[t] = {"foe": foe, "at": at, "left": WAIT}
	made[t] += 1


func _follow(t: int, delta: float) -> void:
	var p := _plan[t]
	p.left -= delta
	var there := 0
	var on := 0
	var met := false
	for uid in p.at:
		var u: Fighter = _m.units.get(uid)
		if not is_instance_valid(u) or u.dead:
			continue
		on += 1
		met = met or not u.idle()
		there += int(u.global_position.distance_to(p.at[uid]) < 4.5)
	if on and there < on and not met and p.left > 0.0:
		return
	# Now, all of them. Where the enemy has gone meanwhile, if somebody is still there.
	var foe: Node3D = _m.units.get(p.foe)
	if is_instance_valid(foe) and not foe.dead:
		for uid in p.at:
			var u: Fighter = _m.units.get(uid)
			if is_instance_valid(u) and not u.dead and u.idle():
				u.order(foe.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 8.0)
	_plan[t] = {}
	_rest[t] = AGAIN
